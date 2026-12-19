//! Merge small ranges of one still-open, read-only archive on demand.
//! No worker starts another command, touches another destination, or publishes
//! status. Tickets only retain the immutable bytes, never a file or title pointer.
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering::Relaxed};
use std::sync::{Arc, OnceLock, Weak};

pub(super) const LOOK: usize = 48;
const MAX_SPAN: u64 = 256 << 10;
const MAX_BURST_SPAN: u64 = 512 << 10;
const MAX_GAP: u64 = 4096;
const MAX_BUFFERED: usize = 16 << 20;
static LIVE: AtomicUsize = AtomicUsize::new(0);

#[derive(Clone, Copy, PartialEq, Debug)]
pub(super) struct Range {
    pub(super) start: u64,
    end: u64,
}

impl Range {
    pub(super) fn new(start: u64, bytes: u32) -> Option<Self> {
        if bytes == 0 || u64::from(bytes) > MAX_SPAN {
            return None;
        }
        Some(Self {
            start,
            end: start.checked_add(u64::from(bytes))?,
        })
    }

    fn len(self) -> usize {
        (self.end - self.start) as usize
    }

    // Only extend the contiguous region already covered. Bound the total gap
    // cost even on a run of very small requests, and never cross a large hole.
    fn extend(self, other: Self, gaps: u64, burst: bool) -> Option<(Self, u64)> {
        let span = Self {
            start: self.start.min(other.start),
            end: self.end.max(other.end),
        };
        let gap = self
            .start
            .saturating_sub(other.end)
            .max(other.start.saturating_sub(self.end));
        let extra = gaps + gap;
        let size = span.end - span.start;
        // Only widen fully contiguous groups. No speculative gap reads above 256 KiB.
        let limit = if burst && extra == 0 { MAX_BURST_SPAN } else { MAX_SPAN };
        (size <= limit && gap <= MAX_GAP && extra <= size / 8).then_some((span, extra))
    }
}

// Bit i identifies lookahead command i. A missing range is never considered.
// The caller only supplies ranges from the exact same file object and lane.
pub(super) fn plan(
    first: Range,
    next: impl Iterator<Item = Option<Range>>,
) -> Option<(Range, u64)> {
    plan_for(first, next, false)
}

// The two reserve threads use the oldest request age, not CPU utilization
// or a game-specific pause flag. Each decision applies to a single job.
pub(super) fn ready(rank: u8, pending: usize, oldest_us: u64) -> bool {
    match rank {
        1 => pending >= 64 && oldest_us >= 50_000,
        2 => pending >= 256 && oldest_us >= 150_000,
        _ => false,
    }
}

pub(super) fn plan_for(
    first: Range,
    next: impl Iterator<Item = Option<Range>>,
    burst: bool,
) -> Option<(Range, u64)> {
    let (mut span, mut mask, mut gaps) = (first, 0, 0);
    for (i, candidate) in next.take(LOOK).enumerate() {
        if let Some((new_span, new_gaps)) = candidate.and_then(|r| span.extend(r, gaps, burst)) {
            span = new_span;
            gaps = new_gaps;
            mask |= 1u64 << i;
        }
    }
    (mask != 0).then_some((span, mask))
}

struct Buffer(Vec<u8>);
impl Buffer {
    fn allocate(size: usize) -> Option<Self> {
        LIVE.fetch_update(Relaxed, Relaxed, |n| {
            n.checked_add(size).filter(|v| *v <= MAX_BUFFERED)
        })
        .ok()?;
        let mut data = Vec::new();
        if data.try_reserve_exact(size).is_err() {
            LIVE.fetch_sub(size, Relaxed);
            return None;
        }
        data.resize(size, 0);
        Some(Self(data))
    }
}
impl Drop for Buffer {
    fn drop(&mut self) {
        LIVE.fetch_sub(self.0.len(), Relaxed);
    }
}

pub(super) struct Block {
    region: Range,
    data: OnceLock<Option<Buffer>>,
    reading: AtomicBool,
    next: Option<Weak<Block>>,
    advanced: AtomicBool,
}

impl Block {
    pub(super) fn new(region: Range) -> Self {
        Self {
            region,
            data: OnceLock::new(),
            reading: AtomicBool::new(false),
            next: None,
            advanced: AtomicBool::new(false),
        }
    }

    pub(super) fn link(&mut self, next: &Arc<Block>) {
        self.next = Some(Arc::downgrade(next));
    }

    // Only the worker about to wait on an in-flight grouped read may help.
    // The following group has no link of its own. Never call copy recursively,
    // start a queued job, or hold the lane mutex during I/O. Relaxed atomics
    // are hints; OnceLock is the sole publisher and serializes racing demand.
    pub(super) fn advance(
        &self,
        length: u64,
        read: impl FnOnce(u64, &mut [u8]) -> bool,
    ) -> Option<bool> {
        let weak = self.next.as_ref()?;
        if !self.reading.load(Relaxed) || self.data.get().is_some() {
            return None;
        }
        let next = weak.upgrade()?;
        if next.region.end > length || next.data.get().is_some() || next.reading.swap(true, Relaxed)
        {
            return None;
        }
        let mut outcome = None;
        next.data.get_or_init(|| {
            outcome = Some(false);
            let mut temp = Buffer::allocate(next.region.len())?;
            if !read(next.region.start, &mut temp.0) {
                return None;
            }
            next.advanced.store(true, Relaxed);
            outcome = Some(true);
            Some(temp)
        });
        outcome
    }

    pub(super) fn claim_advance(&self) -> bool {
        self.advanced.swap(false, Relaxed)
    }

    // Some(true) = first successful consumer, Some(false) = reuse.
    // None always means repeat the normal, individually checked exact read.
    pub(super) fn copy(
        &self,
        offset: u64,
        out: &mut [u8],
        length: u64,
        read: impl FnOnce(u64, &mut [u8]) -> bool,
    ) -> Option<bool> {
        let start = usize::try_from(offset.checked_sub(self.region.start)?).ok()?;
        let end = start.checked_add(out.len())?;
        if end > self.region.len() || self.region.end > length {
            return None;
        }
        let mut first = false;
        let bytes = self
            .data
            .get_or_init(|| {
                let mut buffer = Buffer::allocate(self.region.len())?;
                self.reading.store(true, Relaxed);
                let ok = read(self.region.start, &mut buffer.0);
                self.reading.store(false, Relaxed);
                if !ok {
                    return None;
                }
                first = true;
                Some(buffer)
            })
            .as_ref()?;
        out.copy_from_slice(bytes.0.get(start..end)?);
        Some(first)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn reserve_requires_both_age_and_backlog() {
        for (rank, depth, age) in [(1, 64, 50_000), (2, 256, 150_000)] {
            assert!(ready(rank, depth, age));
            assert!(!ready(rank, depth - 1, age));
            assert!(!ready(rank, depth, age - 1));
        }
        assert!(!ready(0, usize::MAX, u64::MAX));
        assert!(!ready(3, usize::MAX, u64::MAX));
    }

    #[test]
    fn only_busy_contiguous_groups_grow_and_stay_bounded() {
        let head = Range::new(0, 65536).unwrap();
        let other = || (1..=12).map(|i| Range::new(i * 65536, 65536));
        let (normal, mask) = plan(head, other()).unwrap();
        assert_eq!((normal.len(), mask), (256 << 10, 7));
        let (burst, mask) = plan_for(head, other(), true).unwrap();
        assert_eq!((burst.len(), mask), (512 << 10, 127));
        let gapped = (1..=12).map(|i| Range::new(16 + i * 65536, 65536));
        assert!(plan_for(head, gapped, true).unwrap().0.len() <= 256 << 10);
        assert!(Range::new(u64::MAX - 2, 3).is_none());
    }

    #[test]
    fn sibling_helps_only_once_while_leader_is_reading() {
        let mut a = Block::new(Range::new(0, 8).unwrap());
        let b = Arc::new(Block::new(Range::new(4096, 8).unwrap()));
        a.link(&b);
        assert!(a.advance(4104, |_, _| panic!()).is_none());
        let rendezvous = std::sync::Barrier::new(2);
        std::thread::scope(|s| {
            let loader = s.spawn(|| {
                a.copy(0, &mut [0; 4], 4104, |_, _| {
                    rendezvous.wait();
                    rendezvous.wait();
                    true
                })
            });
            rendezvous.wait();
            let bad = a.advance(4103, |_, _| false);
            let ok = a.advance(4104, |pos, v| {
                v.copy_from_slice(b"abcdefgh");
                pos == 4096
            });
            let again = a.advance(4104, |_, _| false);
            rendezvous.wait();
            assert_eq!((bad, ok, again), (None, Some(true), None));
            assert_eq!(loader.join().unwrap(), Some(true));
        });
        let mut out = [0; 4];
        assert_eq!(b.copy(4098, &mut out, 4104, |_, _| panic!()), Some(false));
        assert_eq!(&out, b"cdef");
        assert!(b.claim_advance() && !b.claim_advance());
    }
    #[test]
    fn no_partial_advance_or_retention_of_cancelled_group() {
        let mut a = Block::new(Range::new(0, 8).unwrap());
        let b = Arc::new(Block::new(Range::new(32, 8).unwrap()));
        a.link(&b);
        a.reading.store(true, Relaxed);
        assert_eq!(
            a.advance(40, |_, bytes| {
                bytes[0] = 4;
                false
            }),
            Some(false)
        );
        let mut out = [3; 4];
        assert_eq!(b.copy(32, &mut out, 40, |_, _| panic!()), None);
        assert_eq!(out, [3; 4]);
        assert!(!b.claim_advance());
        drop(b);
        assert!(a.next.as_ref().unwrap().upgrade().is_none());
        assert_eq!(a.advance(40, |_, _| panic!()), None);
    }
    #[test]
    fn demand_and_advance_racing_publish_once() {
        for _ in 0..64 {
            let mut a = Block::new(Range::new(0, 8).unwrap());
            let b = Arc::new(Block::new(Range::new(32, 8).unwrap()));
            a.link(&b);
            a.reading.store(true, Relaxed);
            let n = AtomicUsize::new(0);
            let read = |_: u64, dst: &mut [u8]| {
                n.fetch_add(1, Relaxed);
                dst.fill(42);
                true
            };
            std::thread::scope(|scope| {
                scope.spawn(|| a.advance(40, read));
                let mut out = [0; 4];
                assert!(b.copy(34, &mut out, 40, read).is_some());
                assert_eq!(out, [42; 4]);
            });
            assert_eq!(n.load(Relaxed), 1);
        }
    }

    #[test]
    fn only_nearby_valid_ranges_are_selected() {
        let head = Range::new(65536, 65536).unwrap();
        let other = [
            None,
            Range::new(0, 65536),
            Range::new(2 << 20, 512),
            Range::new(131072 + 512, 65536),
            Range::new(196608 + 512, 65536),
            Range::new(65536, 65536),
        ];
        let (region, mask) = plan(head, other.into_iter()).unwrap();
        assert_eq!((region.start, region.end, mask), (0, 197120, 0b101010));
        assert_eq!(Range::new(1, 0), None);
        assert_eq!(Range::new(u64::MAX, 1), None);
        assert_eq!(Range::new(0, 262145), None);
        assert!(plan(head, [Range::new(131072 + 4097, 65536)].into_iter()).is_none());
        assert!(
            plan(
                Range::new(0, 64).unwrap(),
                [Range::new(512, 64)].into_iter()
            )
            .is_none()
        );
        assert!(plan(head, std::iter::repeat_n(None, LOOK).chain([Some(head)])).is_none());
    }
    #[test]
    fn partial_failure_does_not_publish_any_bytes() {
        let block = Block::new(Range::new(20, 10).unwrap());
        let mut dst = [1; 4];
        assert_eq!(block.copy(19, &mut dst, 30, |_, _| panic!()), None);
        assert_eq!(block.copy(27, &mut dst, 30, |_, _| panic!()), None);
        assert_eq!(block.copy(20, &mut dst, 29, |_, _| panic!()), None);
        assert_eq!(
            block.copy(23, &mut dst, 30, |_, v| {
                v[3] = 9;
                false
            }),
            None
        );
        assert_eq!(block.copy(20, &mut dst, 30, |_, _| panic!()), None);
        assert_eq!(dst, [1; 4]);
        assert!(Buffer::allocate(MAX_BUFFERED + 1).is_none());
    }
    #[test]
    fn one_reader_for_concurrent_requests_even_if_original_was_cancelled() {
        let block = Block::new(Range::new(3, 256).unwrap());
        let reads = AtomicUsize::new(0);
        let first = AtomicUsize::new(0);
        std::thread::scope(|s| {
            for i in 1..16 {
                let (block, reads, first) = (&block, &reads, &first);
                s.spawn(move || {
                    let mut dst = [0; 16];
                    let loaded = block
                        .copy(3 + i * 16, &mut dst, 259, |off, v| {
                            reads.fetch_add(1, Relaxed);
                            for (i, x) in v.iter_mut().enumerate() {
                                *x = (off as usize + i) as u8;
                            }
                            true
                        })
                        .unwrap();
                    if loaded {
                        first.fetch_add(1, Relaxed);
                    }
                    assert_eq!(dst, std::array::from_fn(|j| (3 + i * 16 + j as u64) as u8));
                });
            }
        });
        assert_eq!((reads.load(Relaxed), first.load(Relaxed)), (1, 1));
    }
    #[test]
    fn synthetic_scattered_and_clustered_workload_matches_exact_slices() {
        let disk: Vec<u8> = (0..(2 << 20)).map(|i| (i * 31 + i / 512) as u8).collect();
        let mut seed = 7219u64;
        let mut groups = 0;
        for _ in 0..400 {
            let mut generate = || {
                seed = seed.wrapping_mul(6364136223846793005).wrapping_add(1);
                seed >> 32
            };
            let pos = generate() % 1_000_000;
            let head = Range::new(pos, 32768).unwrap();
            let next: Vec<_> = (0..LOOK)
                .map(|k| {
                    Range::new(
                        if k % 3 == 0 {
                            pos + generate() % 100000
                        } else {
                            generate() % 1_900_000
                        },
                        (generate() % 65536 + 1) as u32,
                    )
                })
                .collect();
            let Some((span, mask)) = plan(head, next.iter().copied()) else {
                continue;
            };
            groups += 1;
            let block = Block::new(span);
            for (i, r) in std::iter::once(head)
                .chain(
                    next.iter()
                        .enumerate()
                        .filter_map(|(j, r)| if (mask >> j) & 1 == 1 { *r } else { None }),
                )
                .enumerate()
            {
                let mut out = vec![0; r.len()];
                assert_eq!(
                    block.copy(r.start, &mut out, disk.len() as u64, |p, b| {
                        b.copy_from_slice(&disk[p as usize..p as usize + b.len()]);
                        true
                    }),
                    Some(i == 0)
                );
                assert_eq!(&out[..], &disk[r.start as usize..r.end as usize]);
            }
        }
        assert!(groups > 380);
    }
}
