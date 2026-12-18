//! Optional V6 streaming policy and counters. No storage lock is taken here.
//! The observer samples once per second. Events right at a boundary can
//! contribute to adjacent windows. A missing pause/menu signal fails closed.
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};
use std::time::{Duration, Instant};

static ENABLED: AtomicBool = AtomicBool::new(false);
static HOLD_UNTIL: AtomicU64 = AtomicU64::new(0);
const HOLD_US: u64 = 250_000;
const WAIT_US: u64 = 8_000;
const GRACE: Duration = Duration::from_millis(125);

pub(super) fn enable(active: bool) {
    ENABLED.store(active, Relaxed);
}
#[inline]
pub fn enabled() -> bool {
    ENABLED.load(Relaxed)
}

#[repr(usize)]
#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum Metric {
    Known,
    Stream,
    Menu,
    Other,
    Ambiguous,
    Jobs,
    QueueUs,
    WorkUs,
    StatusUs,
    FileReads,
    Bytes,
    IoUs,
    DecodeUs,
    Promoted,
    Budget,
    Arena,
    Saved,
    Depth,
    Errors,
    Serial,
    Staging,
}
const N: usize = Metric::Staging as usize + 1;
struct Stats([AtomicU64; N]);
impl Stats {
    const fn new() -> Self {
        Self([const { AtomicU64::new(0) }; N])
    }
    #[inline]
    fn add(&self, m: Metric, n: u64) {
        self.0[m as usize].fetch_add(n, Relaxed);
    }
    #[inline]
    fn max(&self, m: Metric, n: u64) {
        self.0[m as usize].fetch_max(n, Relaxed);
    }
    fn take(&self) -> [u64; N] {
        self.0.each_ref().map(|n| n.swap(0, Relaxed))
    }
}
static DATA: Stats = Stats::new();
pub(super) fn report() -> String {
    use std::fmt::Write;
    let mut line = String::with_capacity(150);
    for value in DATA.take() {
        let _ = write!(line, " {value}");
    }
    line
}

// Menu has precedence. Only a sole streaming reason and a known absent
// menu are sufficient to change interpolation. Never clear a title pause.
fn classify(reasons: Option<u8>, stream_bit: u8, ui: Option<bool>) -> Metric {
    match (reasons, ui) {
        (_, Some(true)) => Metric::Menu,
        (Some(r), Some(false)) if r == stream_bit && stream_bit != 0 => Metric::Stream,
        (Some(r), Some(false)) if r & stream_bit != 0 => Metric::Ambiguous,
        (Some(0), Some(false)) => Metric::Known,
        (Some(_), Some(false)) => Metric::Other,
        _ => Metric::Ambiguous,
    }
}
// Counts of new blocks, reused slices and fallbacks, then summed worker
// microseconds for physical read calls, inflate, full jobs, and shared copies
// (including a sibling's wait, excluding the initial load). Independent sums,
// not wall time. Window boundaries need not match for long-running work.
static IO: [AtomicU64; 7] = [const { AtomicU64::new(0) }; 7];
// A single optional worker for a backlog following a slow shared read.
// Expire quickly, even if the observer stops sampling. Never spin or raise
// the reserve above normal priority. All requests still take Lanes::start.
pub const RELIEF_MIN_PENDING: usize = 64;
const RELIEF_US: u64 = 250_000;
static RELIEF_UNTIL: AtomicU64 = AtomicU64::new(0);
static RELIEF_JOBS: AtomicU64 = AtomicU64::new(0);
fn extend_relief(deadline: &AtomicU64, now: u64, copy_us: u64) {
    if copy_us >= 4_000 {
        deadline.fetch_max(now.saturating_add(RELIEF_US), Relaxed);
    }
}
fn backlogged(now: u64, until: u64, pending: usize, oldest: u64) -> bool {
    now < until && pending >= RELIEF_MIN_PENDING && oldest >= 50_000
}
pub fn relief(pending: usize, oldest: u64) -> bool {
    super::EPOCH.get().is_some_and(|s| backlogged(
        super::micros(*s), RELIEF_UNTIL.load(Relaxed), pending, oldest,
    ))
}
pub fn relief_job() {
    RELIEF_JOBS.fetch_add(1, Relaxed);
}

// Keep Streamline's own counter separate from the application's DXGI
// calls. A sample is not an output FPS or proof of receipt by a client.
#[derive(Default)]
struct Streamline {
    single: AtomicU64,
    double: AtomicU64,
    triple: AtomicU64,
    higher: AtomicU64,
    empty: AtomicU64,
    failed: AtomicU64,
    warning: AtomicU64,
}
impl Streamline {
    fn sample(&self, valid: bool, frames: u32, warning: bool) {
        let n = match (valid, frames) {
            (false, _) | (true, 7..) => &self.failed,
            (true, 0) => &self.empty,
            (true, 1) => &self.single,
            (true, 2) => &self.double,
            (true, 3) => &self.triple,
            (true, _) => &self.higher,
        };
        n.fetch_add(1, Relaxed);
        if warning { self.warning.fetch_add(1, Relaxed); }
    }
    fn take(&self) -> [u64; 7] {
        [&self.single, &self.double, &self.higher, &self.empty, &self.failed, &self.warning, &self.triple]
            .map(|n| n.swap(0, Relaxed))
    }
}
static SL: std::sync::LazyLock<Streamline> = std::sync::LazyLock::new(Streamline::default);
pub fn streamline(valid: bool, frames: u32, warning: bool) {
    if super::watching() { SL.sample(valid, frames, warning); }
}

pub fn batch(result: Option<bool>, elapsed: Duration) {
    let i = match result {
        Some(true) => 0,
        Some(false) => {
            let us = elapsed.as_micros() as u64;
            IO[6].fetch_add(us, Relaxed);
            if us >= 4_000 && let Some(s) = super::EPOCH.get() {
                extend_relief(&RELIEF_UNTIL, super::micros(*s), us);
            }
            1
        }
        None => 2,
    };
    IO[i].fetch_add(1, Relaxed);
}

// Only the simulation tick observes the title flag. Attribute the interval to
// its left edge. Ignore large observation gaps, and split runs across them.
#[derive(Default)]
struct Pauses {
    last: AtomicU64,
    run: AtomicU64,
    total: AtomicU64,
    longest: AtomicU64,
    seconds: AtomicU64,
}
impl Pauses {
    fn observe(&self, now: u64, waiting: bool) {
        let last = self.last.swap(if waiting { now } else { 0 }, Relaxed);
        let dt = now.saturating_sub(last);
        if last == 0 || dt > 500_000 {
            self.run.store(0, Relaxed);
            return;
        }
        let old = self.run.load(Relaxed);
        let run = old.saturating_add(dt);
        self.run.store(if waiting { run } else { 0 }, Relaxed);
        self.total.fetch_add(dt, Relaxed);
        self.longest.fetch_max(run, Relaxed);
        if old < 1_000_000 && run >= 1_000_000 {
            self.seconds.fetch_add(1, Relaxed);
        }
    }
}
static PAUSES: std::sync::LazyLock<Pauses> = std::sync::LazyLock::new(Pauses::default);
// A block read ahead is useful only if a later request actually took
// bytes from it. Production and first use can land in different intervals.
static AHEAD: [AtomicU64; 3] = [const { AtomicU64::new(0) }; 3];
pub fn ahead_load(ok: bool) {
    AHEAD[usize::from(!ok)].fetch_add(1, Relaxed);
}
pub fn ahead_used() {
    AHEAD[2].fetch_add(1, Relaxed);
}
pub(super) fn detail(ms: u64) {
    let [one, two, higher, zero, failed, warning, three] = SL.take();
    let more = higher + three;
    let helped = RELIEF_JOBS.swap(0, Relaxed);
    let [loaded, missed, used] = AHEAD.each_ref().map(|n| n.swap(0, Relaxed));
    tracing::info!("Shadow V11 extra {} {} {} {} {}", ms, three, loaded, missed, used);
    tracing::info!("Shadow V11 sl {} {} {} {} {} {} {} {}", ms, one, two, more, zero, failed, warning, helped);
    let [new, hit, retry, read, decode, work, copy] = IO.each_ref().map(|n| n.swap(0, Relaxed));
    tracing::info!("Shadow V11 io {} {} {} {} {} {} {} {} {} {} {}", ms, new, hit, retry, read, decode, work, copy,
        PAUSES.total.swap(0, Relaxed), PAUSES.longest.swap(0, Relaxed), PAUSES.seconds.swap(0, Relaxed));
}

pub fn tick(reasons: Option<u8>, stream_bit: u8, ui: Option<bool>) {
    let Some(&start) = super::EPOCH.get() else {
        return;
    };
    let m = classify(reasons, stream_bit, ui);
    DATA.add(m, 1);
    let now = super::micros(start);
    PAUSES.observe(now, m == Metric::Stream);
    let deadline = if enabled() && m == Metric::Stream {
        now.saturating_add(HOLD_US)
    } else {
        0
    };
    HOLD_UNTIL.store(deadline, Relaxed);
}
#[inline]
pub fn holding() -> bool {
    let deadline = HOLD_UNTIL.load(Relaxed);
    deadline != 0
        && super::EPOCH
            .get()
            .is_some_and(|s| super::micros(*s) < deadline)
}

// A short grace period prevents priority oscillations within a batch.
// Run no higher than NORMAL. Never demote work promoted by the base scheduler.
#[derive(Default)]
pub struct Worker {
    until: Option<Instant>,
}
impl Worker {
    fn choose(&mut self, now: Instant, normal: bool, wait: u64, hold: bool) -> bool {
        if hold || wait >= WAIT_US {
            self.until = now.checked_add(GRACE);
        }
        normal || self.until.is_some_and(|until| now < until)
    }
    pub fn foreground(&mut self, now: Instant, normal: bool, wait: u64) -> bool {
        let foreground = self.choose(now, normal, wait, holding());
        if foreground && !normal {
            DATA.add(Metric::Promoted, 1);
        }
        foreground
    }
}
pub fn skip_repeat(holding: bool, same: bool, eligible: bool) -> bool {
    if holding && same && eligible {
        DATA.add(Metric::Saved, 1);
        return true;
    }
    false
}
pub fn completed(queued_us: u64, work: Duration, ok: bool) {
    DATA.add(Metric::Jobs, 1);
    IO[5].fetch_add(work.as_micros() as u64, Relaxed);
    DATA.max(Metric::QueueUs, queued_us);
    DATA.max(Metric::WorkUs, work.as_micros() as u64);
    if !ok {
        DATA.add(Metric::Errors, 1);
    }
}
pub fn status(us: u64) {
    DATA.max(Metric::StatusUs, us);
}
pub fn depth(n: usize) {
    DATA.max(Metric::Depth, n as u64);
}
pub fn staging() {
    DATA.add(Metric::Staging, 1);
}
pub fn file(len: usize, elapsed: Duration, pooled: bool) {
    DATA.add(Metric::FileReads, 1);
    DATA.add(Metric::Bytes, len as u64);
    DATA.max(Metric::IoUs, elapsed.as_micros() as u64);
    IO[3].fetch_add(elapsed.as_micros() as u64, Relaxed);
    if !pooled {
        DATA.add(Metric::Serial, 1);
    }
}
pub fn decode(elapsed: Duration) {
    DATA.max(Metric::DecodeUs, elapsed.as_micros() as u64);
    IO[4].fetch_add(elapsed.as_micros() as u64, Relaxed);
}
pub fn refused(budget: bool) {
    DATA.add(
        if budget {
            Metric::Budget
        } else {
            Metric::Arena
        },
        1,
    );
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn map_and_pause_override_streaming() {
        for reasons in [None, Some(0), Some(1), Some(2), Some(3)] {
            assert_eq!(classify(reasons, 2, Some(true)), Metric::Menu);
            assert_eq!(classify(reasons, 2, None), Metric::Ambiguous);
        }
        assert_eq!(classify(None, 2, Some(false)), Metric::Ambiguous);
        assert_eq!(classify(Some(3), 2, Some(false)), Metric::Ambiguous);
        assert_eq!(classify(Some(2), 2, Some(false)), Metric::Stream);
        assert_eq!(classify(Some(0), 2, Some(false)), Metric::Known);
        assert_eq!(classify(Some(1), 2, Some(false)), Metric::Other);
    }
    #[test]
    fn priority_relaxes_and_never_undercuts_original() {
        let mut worker = Worker::default();
        let t = Instant::now();
        assert!(!worker.choose(t, false, 7999, false));
        assert!(worker.choose(t, false, 8000, false));
        assert!(worker.choose(t + Duration::from_millis(124), false, 0, false));
        assert!(!worker.choose(t + GRACE, false, 0, false));
        assert!(worker.choose(t + GRACE, true, 0, false));
        assert!(worker.choose(t + GRACE, false, 0, true));
        assert!(!worker.choose(t + GRACE + GRACE, false, 0, false));
    }
    #[test]
    fn generated_images_only_skipped_for_hold_and_identical_camera() {
        for bits in 0..8 {
            assert_eq!(
                skip_repeat(bits & 1 != 0, bits & 2 != 0, bits & 4 != 0),
                bits == 7
            );
        }
    }
    #[test]
    fn streaming_times_count_transitions_without_double_counting_or_monitor_holes() {
        let p = Pauses::default();
        for t in [10,400_010,700_010,1_000_010,1_300_010] { p.observe(t, true); }
        p.observe(1_400_010, false);
        assert_eq!(p.seconds.load(Relaxed), 1);
        assert_eq!(p.longest.load(Relaxed), 1_400_000);
        assert_eq!(p.total.load(Relaxed), 1_400_000);
        p.observe(1_700_010, false);
        p.observe(2_000_010, true);
        p.observe(2_800_010, true);
        p.observe(3_100_010, false);
        assert_eq!(p.total.load(Relaxed), 1_700_000);
        assert_eq!(p.seconds.load(Relaxed), 1);
    }
    #[test]
    fn shadow_waiting_reserve_needs_all_three_signals() {
        let gate = AtomicU64::new(0);
        extend_relief(&gate, 100, 3999);
        assert!(!backlogged(101,gate.load(Relaxed),1000,90_000));
        extend_relief(&gate, 100, 4000);
        let until = gate.load(Relaxed);
        assert!(!backlogged(101,until,63,90_000));
        assert!(!backlogged(101,until,64,49_999));
        assert!(backlogged(101,until,64,50_000));
        assert!(!backlogged(250100,until,64,50_000));
        extend_relief(&gate, 99, 5000);
        assert_eq!(gate.load(Relaxed), until);
    }
    #[test]
    fn shadow_dlss_only_counts_clean_streamline_results_as_confirmed() {
        let stats = Streamline::default();
        for n in [0,1,2,2,3,6,7] { stats.sample(true,n,false); }
        stats.sample(false,2,true);
        stats.sample(false,2,false);
        assert_eq!(stats.take(),[1,2,1,1,3,1,1]);
        assert_eq!(stats.take(),[0;7]);
    }
    #[test]
    fn stable_log_columns_and_windows() {
        let s = Stats::new();
        s.add(Metric::Stream, 2);
        s.add(Metric::Stream, 3);
        s.max(Metric::QueueUs, 42);
        s.max(Metric::QueueUs, 4);
        s.add(Metric::Staging, 3);
        let a = s.take();
        assert_eq!(a.len(), 21);
        assert_eq!((a[1], a[6], a[20]), (5, 42, 3));
        assert_eq!(s.take(), [0; 21]);
    }
}
