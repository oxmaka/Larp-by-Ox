//! Optional, bounded graphics warmup for machines where reloading even a small
//! cached PSO can take seconds. Never stores bytecode or changes a cache key.
use std::sync::atomic::{AtomicUsize, Ordering};

const MAX_PIXELS: usize = 16;
const MAX_EXTRA: usize = 96;
const FREE_FLOOR: u64 = 4 << 30;

pub(crate) struct PixelWarmup {
    pixels: Vec<String>,
    reserved: AtomicUsize,
}

impl PixelWarmup {
    pub(crate) fn new(raw: &str) -> Self {
        let mut pixels = Vec::new();
        for entry in raw.split(',').map(str::trim) {
            if entry.len() != 16 || !entry.bytes().all(|b| b.is_ascii_hexdigit()) {
                continue;
            }
            let key = entry.to_ascii_lowercase();
            if !pixels.contains(&key) {
                pixels.push(key);
            }
            if pixels.len() == MAX_PIXELS {
                break;
            }
        }
        Self {
            pixels,
            reserved: AtomicUsize::new(0),
        }
    }

    pub(crate) fn len(&self) -> usize {
        self.pixels.len()
    }

    pub(crate) fn reservations(&self) -> usize {
        self.reserved.load(Ordering::Relaxed)
    }

    pub(crate) fn reserve(
        &self,
        pixel: &str,
        room: impl FnOnce() -> (Option<u64>, Option<u64>),
    ) -> bool {
        if !self.pixels.iter().any(|hash| hash == pixel)
            || self.reserved.load(Ordering::Relaxed) >= MAX_EXTRA
        {
            return false;
        }
        let (phys, commit) = room();
        if phys.is_none_or(|n| n < FREE_FLOOR) || commit.is_none_or(|n| n < FREE_FLOOR) {
            return false;
        }
        self.reserved
            .fetch_update(Ordering::Relaxed, Ordering::Relaxed, |n| {
                (n < MAX_EXTRA).then_some(n + 1)
            })
            .is_ok()
    }
}

/// Zero, malformed or absent: keep the original driver-cache policy.
pub(crate) fn trim_floor(raw: Option<&str>) -> Option<u64> {
    let mb = raw?.trim().parse::<u64>().ok()?;
    (512..=16384).contains(&mb).then(|| mb << 20)
}

/// Keep the normal trim if memory telemetry is unavailable. The threshold
/// applies only to routine trims, never emergency reclamation by the workers.
pub(crate) fn keep_cache(floor: Option<u64>, available: Option<u64>) -> bool {
    matches!((floor, available), (Some(target), Some(free)) if free >= target)
}

#[cfg(test)]
mod tests {
    use super::*;
    const PIXEL: &str = "9727fc3c51b2f11c";

    #[test]
    fn only_listed_pixels_sample_memory() {
        let list =
            PixelWarmup::new("garbage, 9727FC3C51B2F11C,9727fc3c51b2f11c, ,000000000000000g");
        assert_eq!(list.len(), 1);
        assert!(!list.reserve("945d4e0d52b0ec13", || panic!("non-match queried RAM")));
        assert!(!PixelWarmup::new("").reserve(PIXEL, || panic!("unset")));
        assert!(list.reserve(PIXEL, || (Some(FREE_FLOOR), Some(FREE_FLOOR))));
    }

    #[test]
    fn no_speculative_retention_with_low_or_unknown_headroom() {
        let list = PixelWarmup::new(PIXEL);
        for bad in [None, Some(0), Some(FREE_FLOOR - 1)] {
            assert!(!list.reserve(PIXEL, || (bad, Some(FREE_FLOOR))));
            assert!(!list.reserve(PIXEL, || (Some(FREE_FLOOR), bad)));
        }
        assert_eq!(list.reservations(), 0);
    }

    #[test]
    fn simultaneous_workers_cannot_exceed_budget() {
        let list = PixelWarmup::new(PIXEL);
        let successes = AtomicUsize::new(0);
        std::thread::scope(|s| {
            for _ in 0..8 {
                s.spawn(|| {
                    for _ in 0..100 {
                        if list.reserve(PIXEL, || (Some(FREE_FLOOR), Some(FREE_FLOOR))) {
                            successes.fetch_add(1, Ordering::Relaxed);
                        }
                    }
                });
            }
        });
        assert_eq!(successes.load(Ordering::Relaxed), MAX_EXTRA);
        assert_eq!(list.reservations(), MAX_EXTRA);
        assert!(!list.reserve(PIXEL, || panic!("exhausted")));
    }

    #[test]
    fn bounded_pixel_list() {
        let input = (0..100)
            .map(|i| format!("{i:016x}"))
            .collect::<Vec<_>>()
            .join(",");
        assert_eq!(PixelWarmup::new(&input).len(), MAX_PIXELS);
    }

    #[test]
    fn cache_threshold_is_opt_in_and_checked_at_the_boundary() {
        for raw in [
            None,
            Some("0"),
            Some("511"),
            Some("16385"),
            Some("abc"),
            Some("18446744073709551615"),
        ] {
            assert_eq!(trim_floor(raw), None);
        }
        let floor = trim_floor(Some(" 4096 "));
        assert_eq!(floor, Some(4 << 30));
        assert!(!keep_cache(None, Some(u64::MAX)));
        assert!(!keep_cache(floor, None));
        assert!(!keep_cache(floor, Some((4 << 30) - 1)));
        assert!(keep_cache(floor, Some(4 << 30)));
        assert!(keep_cache(floor, Some(6 << 30)));
    }
}
