//! Only schedules periodic housekeeping; all frees, age tests and fence
//! checks stay on their original path under the original sweep guard.
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};

pub(super) const WINDOWS: u8 = 1;
pub(super) const UPLOADS: u8 = 2;
pub(super) const POOLS: u8 = 4;
pub(super) const SLABS: u8 = 8;
pub(super) const HEAPS: u8 = 16;
const ALL: u8 = WINDOWS | UPLOADS | POOLS | SLABS | HEAPS;
const PERIOD: u64 = 1000;
const STEP: u64 = PERIOD / 5;

/// Called exclusively by the winner of try_enter_sweep. No worker, timer,
/// queue or blocking lock. After a sparse period (e.g. behind a GPU fence),
/// run all due work just as in the original path, never five catch-up runs.
pub(super) struct Schedule {
    next: AtomicU64,
    task: AtomicU64,
}
impl Schedule {
    pub(super) const fn new() -> Self {
        Self {
            next: AtomicU64::new(PERIOD),
            task: AtomicU64::new(0),
        }
    }
    pub(super) fn take(&self, now: u64, spread: bool) -> u8 {
        let next = self.next.load(Relaxed);
        if now < next {
            return 0;
        }
        if !spread || now - next >= PERIOD - STEP {
            self.task.store(0, Relaxed);
            self.next.store(now.saturating_add(PERIOD), Relaxed);
            return ALL;
        }
        let task = self.task.load(Relaxed);
        self.task.store((task + 1) % 5, Relaxed);
        self.next.store(now.saturating_add(STEP), Relaxed);
        1 << task
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn legacy_groups_all_work_only_once_a_second() {
        let s = Schedule::new();
        assert_eq!(s.take(999, false), 0);
        assert_eq!(s.take(1000, false), ALL);
        assert_eq!(s.take(1999, false), 0);
        assert_eq!(s.take(2000, false), ALL);
    }
    #[test]
    fn smooth_runs_each_group_once_and_never_batches_when_current() {
        let s = Schedule::new();
        for base in [1000, 2000, 3000] {
            let mut seen = 0;
            for t in base..base + 1000 {
                let jobs = s.take(t, true);
                assert!(jobs.count_ones() <= 1);
                assert_eq!(seen & jobs, 0);
                seen |= jobs;
            }
            assert_eq!(seen, ALL);
        }
    }
    #[test]
    fn sparse_sweeps_cannot_starve_other_groups_or_form_a_backlog() {
        let s = Schedule::new();
        assert_eq!(s.take(1000, true), WINDOWS);
        assert_eq!(s.take(6001, true), ALL);
        assert_eq!(s.take(6002, true), 0);
        assert_eq!(s.take(7001, true), WINDOWS);
        assert_eq!(s.take(7201, true), UPLOADS);
        assert_eq!(s.take(11001, true), ALL);
    }
}
