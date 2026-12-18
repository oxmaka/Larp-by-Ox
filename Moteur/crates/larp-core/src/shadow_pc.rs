//! Optional native Windows mode for a streamed PC. No global process,
//! affinity, timer, driver, or audio-priority changes. All timestamps below
//! are host-side progress indicators, not proof of motion or audible sound.

use std::sync::OnceLock;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};
use std::time::{Duration, Instant};

pub mod stream;
pub mod preheat;

static ACTIVE: AtomicBool = AtomicBool::new(false);
static EPOCH: OnceLock<Instant> = OnceLock::new();

#[cfg(windows)]
fn native() -> bool {
    use windows_sys::Win32::System::LibraryLoader::{GetModuleHandleA, GetProcAddress};
    // SAFETY: lookup only, no function call through the returned pointer.
    unsafe {
        let ntdll = GetModuleHandleA(c"ntdll.dll".as_ptr().cast());
        !ntdll.is_null() && GetProcAddress(ntdll, c"wine_get_version".as_ptr().cast()).is_none()
    }
}
#[cfg(not(windows))]
fn native() -> bool {
    false
}

#[inline]
pub fn active() -> bool {
    ACTIVE.load(Relaxed)
}

/// Only called on the thread positively identified by the existing world join.
/// A report-only join must never change scheduling.
pub fn main_cap(on: bool, report_only: bool, priority: i32) -> Option<i32> {
    (on && !report_only && priority == 15).then_some(2)
}

/// Change only the normal-to-highest promotion of recording workers.
/// Keep explicit higher requests and the original behaviour everywhere else.
pub fn recorder_floor(on: bool, requested: i32) -> i32 {
    requested.max(if on { 1 } else { 2 })
}

#[derive(Default)]
struct Clock {
    last: AtomicU64,
    gap: AtomicU64,
    count: AtomicU64,
}

impl Clock {
    const fn new() -> Self {
        Self {
            last: AtomicU64::new(0),
            gap: AtomicU64::new(0),
            count: AtomicU64::new(0),
        }
    }

    fn hit(&self, us: u64) {
        let last = self.last.fetch_max(us, Relaxed);
        if last != 0 && us > last {
            self.gap.fetch_max(us - last, Relaxed);
        }
        self.count.fetch_add(1, Relaxed);
    }

    // Statistics only. At a window boundary an event may contribute to
    // adjacent observations. No game code waits on this reporter.
    fn read(&self, now: u64) -> [u64; 3] {
        let last = self.last.load(Relaxed);
        let gap = self.gap.swap(0, Relaxed);
        let age = if last == 0 {
            0
        } else {
            now.saturating_sub(last)
        };
        [self.count.swap(0, Relaxed), gap / 1000, age / 1000]
    }
}

static CLOCKS: [Clock; 5] = [const { Clock::new() }; 5];
#[repr(usize)]
pub enum Event {
    Tick,
    Present,
    Pacer,
    Spatial,
    Display,
}

#[inline]
fn micros(start: Instant) -> u64 {
    (start.elapsed().as_micros() as u64).saturating_add(1)
}

/// No locks, logging, allocation, or host priority calls on the audio path.
#[inline]
pub fn mark(event: Event) {
    if let Some(&start) = EPOCH.get() {
        CLOCKS[event as usize].hit(micros(start));
    }
}

#[derive(Clone, Copy)]
struct Cpu {
    idle: u64,
    total: u64,
    process: u64,
}

#[cfg(windows)]
fn cpu() -> Option<Cpu> {
    use windows_sys::Win32::Foundation::FILETIME;
    use windows_sys::Win32::System::Threading::{
        GetCurrentProcess, GetProcessTimes, GetSystemTimes,
    };
    fn val(t: FILETIME) -> u64 {
        (u64::from(t.dwHighDateTime) << 32) | u64::from(t.dwLowDateTime)
    }
    let [mut idle, mut k, mut u, mut start, mut end, mut pk, mut pu] = [FILETIME::default(); 7];
    // SAFETY: writable, non-aliasing FILETIMEs, process pseudo-handle valid here.
    if unsafe { GetSystemTimes(&mut idle, &mut k, &mut u) } == 0
        || unsafe { GetProcessTimes(GetCurrentProcess(), &mut start, &mut end, &mut pk, &mut pu) }
            == 0
    {
        return None;
    }
    Some(Cpu {
        idle: val(idle),
        total: val(k).checked_add(val(u))?,
        process: val(pk).checked_add(val(pu))?,
    })
}
#[cfg(not(windows))]
fn cpu() -> Option<Cpu> {
    None
}

fn cpu_pct(prev: Option<Cpu>, cur: Option<Cpu>) -> Option<(u64, u64)> {
    let (a, b) = (prev?, cur?);
    let elapsed = b.total.checked_sub(a.total)?;
    let used = elapsed.checked_sub(b.idle.checked_sub(a.idle)?)?;
    let game = b.process.checked_sub(a.process)?.min(elapsed);
    Some((
        used.checked_mul(100)?.checked_div(elapsed)?,
        game.checked_mul(100)?.checked_div(elapsed)?,
    ))
}

// Do less speculative spinning when the host is consistently short of CPU.
// A worker always retains its normal blocking wait, checks and wake protocol.
static THROTTLE: AtomicBool = AtomicBool::new(false);
#[derive(Default)]
struct Pressure {
    reduced: bool,
    streak: u8,
}

impl Pressure {
    fn next(&mut self, enabled: bool, cpu: i32, game: i32, frames: u64) -> bool {
        if !enabled || cpu < 0 || game < 0 || frames == 0 {
            *self = Self::default();
            return false;
        }
        let change = if self.reduced {
            cpu < 90 || game < 65
        } else {
            cpu >= 95 && game >= 75
        };
        if change {
            self.streak += 1;
            if self.streak >= if self.reduced { 3 } else { 2 } {
                self.reduced = !self.reduced;
                self.streak = 0;
            }
        } else {
            self.streak = 0;
        }
        self.reduced
    }
}

#[inline]
fn limited(n: u32, limit: u32, reduced: bool) -> u32 {
    if reduced { n.min(limit) } else { n }
}

#[inline]
pub fn spin_budget(n: u32, limit: u32) -> u32 {
    limited(n, limit, THROTTLE.load(Relaxed))
}

// Aggregate only. No images, audio, coordinates or camera matrices are stored.
#[derive(Default)]
struct Detail {
    generated: AtomicU64,
    camera: AtomicU64,
    moved: AtomicU64,
    pcm: AtomicU64,
    silent: AtomicU64,
}
impl Detail {
    fn generated(&self, interpolation: bool, result: i32) {
        if interpolation && result == 0 {
            self.generated.fetch_add(1, Relaxed);
        }
    }
    fn camera(&self, changed: bool) {
        self.camera.fetch_add(1, Relaxed);
        if changed {
            self.moved.fetch_add(1, Relaxed);
        }
    }
    fn pcm(&self, zero: bool) {
        self.pcm.fetch_add(1, Relaxed);
        if zero {
            self.silent.fetch_add(1, Relaxed);
        }
    }
    fn read(&self) -> [u64; 5] {
        [
            &self.generated,
            &self.camera,
            &self.moved,
            &self.pcm,
            &self.silent,
        ]
        .map(|n| n.swap(0, Relaxed))
    }
}
static DETAIL: Detail = Detail {
    generated: AtomicU64::new(0),
    camera: AtomicU64::new(0),
    moved: AtomicU64::new(0),
    pcm: AtomicU64::new(0),
    silent: AtomicU64::new(0),
};

#[inline]
pub fn watching() -> bool {
    EPOCH.get().is_some()
}
#[inline]
pub fn generated(interpolation: bool, result: i32) {
    if watching() {
        DETAIL.generated(interpolation, result);
    }
}
#[inline]
pub fn camera(changed: bool) {
    if watching() {
        DETAIL.camera(changed);
    }
}
#[inline]
pub fn pcm(zero: bool) {
    if watching() {
        DETAIL.pcm(zero);
    }
}

fn watch(start: Instant, adapt: bool) {
    let mut pressure = Pressure::default();
    let mut previous = cpu();
    let mut last = start;
    let mut window = start;
    let mut wake_late = 0u64;
    let period = Duration::from_millis(100);
    loop {
        std::thread::sleep(period);
        let now = Instant::now();
        wake_late = wake_late
            .max((now.saturating_duration_since(last).saturating_sub(period)).as_millis() as u64);
        last = now;
        let elapsed = now.saturating_duration_since(window);
        if elapsed < Duration::from_secs(1) {
            continue;
        }
        window = now;
        let cur = cpu();
        let (system, game) = cpu_pct(previous, cur).map_or((-1, -1), |(s, p)| (s as i32, p as i32));
        previous = cur;
        let us = micros(start);
        let [tick, show, pace, out, dx] = CLOCKS.each_ref().map(|clock| clock.read(us));
        let [made, views, moved, samples, silent] = DETAIL.read();
        let was = pressure.reduced;
        let reduce = pressure.next(adapt, system, game, show[0]);
        if was != reduce {
            THROTTLE.store(reduce, Relaxed);
        }
        // Fixed numeric format consumed by the launcher; no file/COM work on game threads.
        tracing::info!(
            "v11beat {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {} {}{}",
            us / 1000,
            elapsed.as_millis(),
            wake_late,
            system,
            game,
            tick[0],
            tick[1],
            tick[2],
            show[0],
            show[1],
            show[2],
            pace[0],
            pace[1],
            pace[2],
            out[0],
            out[1],
            out[2],
            u8::from(was),
            made,
            views,
            moved,
            samples,
            silent,
            dx[0],
            dx[1],
            dx[2],
            stream::report()
        );
        stream::detail(us / 1000);
        wake_late = 0;
    }
}

pub fn init() {
    static ONCE: std::sync::Once = std::sync::Once::new();
    ONCE.call_once(|| {
        let requested = |key| std::env::var(key).is_ok_and(|s| s.trim() == "1");
        let (fair, monitor) = (requested("LARP_SHADOW_PC"), requested("LARP_SHADOW_WATCH"));
        if !(fair || monitor) || !native() {
            return;
        }
        ACTIVE.store(fair, Relaxed);
        let adapt = fair && monitor && requested("LARP_SHADOW_ADAPT");
        let flow = fair && monitor && requested("LARP_SHADOW_STREAM");
        stream::enable(flow);
        tracing::info!(
            "Shadow V11 enabled fair={} monitor={} adapt={} stream={}",
            fair,
            monitor,
            adapt,
            flow
        );
        if monitor {
            let start = Instant::now();
            let _ = EPOCH.set(start);
            if let Err(e) = std::thread::Builder::new()
                .name("larp progress".into())
                .spawn(move || watch(start, adapt))
            {
                tracing::warn!("Shadow V11 monitor unavailable: {e}");
            }
        }
    });
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pressure_requires_two_busy_and_three_cool_windows() {
        let mut p = Pressure::default();
        for cpu in [95, 94, 100, 92, 100] {
            assert!(!p.next(true, cpu, 84, 20));
        }
        assert!(p.next(true, 99, 84, 20));
        for cpu in [92, 89, 87, 91, 88, 89] {
            assert!(p.next(true, cpu, 84, 20));
        }
        assert!(!p.next(true, 88, 84, 20));
    }
    #[test]
    fn no_reduction_outside_busy_gameplay_and_unavailable_counters_fail_open() {
        let mut p = Pressure::default();
        for _ in 0..5 {
            assert!(!p.next(true, 100, 50, 20));
        }
        for args in [(false, 100, 80, 30), (true, 100, 80, 0), (true, -1, -1, 30)] {
            assert!(!p.next(true, 100, 80, 30));
            assert!(p.next(true, 100, 80, 30));
            assert!(!p.next(args.0, args.1, args.2, args.3));
        }
    }
    #[test]
    fn never_increase_existing_or_disabled_budget() {
        for (in_n, limit, want) in [(0, 32, 0), (128, 32, 32), (16, 32, 16), (1024, 128, 128)] {
            assert_eq!(limited(in_n, limit, true), want);
            assert_eq!(limited(in_n, limit, false), in_n);
        }
    }
    #[test]
    fn only_successfully_submitted_interpolations_count_and_missing_is_not_silence() {
        let d = Detail::default();
        d.generated(false, 0);
        d.generated(true, 1);
        d.generated(true, -1);
        assert_eq!(d.read(), [0; 5]);
        d.generated(true, 0);
        d.generated(true, 0);
        d.camera(false);
        d.camera(false);
        d.camera(true);
        d.pcm(false);
        d.pcm(true);
        assert_eq!(d.read(), [2, 3, 1, 2, 1]);
        assert_eq!(d.read(), [0; 5]);
    }

    #[test]
    fn only_critical_main_in_active_mode_is_capped() {
        for p in [-15, -2, -1, 0, 1, 2, 15, i32::MAX] {
            assert_eq!(main_cap(true, false, p), (p == 15).then_some(2));
            assert_eq!(main_cap(false, false, p), None);
            assert_eq!(main_cap(true, true, p), None);
        }
        assert_eq!(recorder_floor(false, 0), 2);
        assert_eq!(recorder_floor(true, 0), 1);
        assert_eq!(recorder_floor(true, 2), 2);
        assert_eq!(recorder_floor(true, 15), 15);
    }
    #[test]
    fn no_spurious_gap_before_first_sample_or_when_timestamps_race() {
        let c = Clock::new();
        assert_eq!(c.read(8_000_000), [0, 0, 0]);
        c.hit(8_000_001);
        c.hit(8_000_000);
        assert_eq!(c.read(8_010_001), [2, 0, 10]);
    }
    #[test]
    fn long_silence_is_observable_both_during_and_after_stall() {
        let c = Clock::new();
        c.hit(1);
        c.hit(100_001);
        assert_eq!(c.read(100_001), [2, 100, 0]);
        assert_eq!(c.read(1_100_001), [0, 0, 1000]);
        c.hit(3_600_001);
        c.hit(3_601_001);
        assert_eq!(c.read(3_604_001), [2, 3500, 3]);
        assert_eq!(c.read(3_605_001), [0, 0, 4]);
    }
    #[test]
    fn system_times_include_idle_and_guard_missing_or_reversed_samples() {
        let a = Some(Cpu {
            idle: 5,
            total: 20,
            process: 5,
        });
        let b = Some(Cpu {
            idle: 15,
            total: 120,
            process: 70,
        });
        assert_eq!(cpu_pct(a, b), Some((90, 65)));
        assert_eq!(cpu_pct(b, a), None);
        assert_eq!(cpu_pct(b, b), None);
        assert_eq!(cpu_pct(None, b), None);
    }
}
