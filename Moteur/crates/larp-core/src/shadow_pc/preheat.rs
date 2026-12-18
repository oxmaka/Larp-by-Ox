//! Optional archive read-ahead for a subsequent run. The profile contains
//! only opaque identities, block numbers and scores. No paths or game data.
//! Before the title starts, read matching extents into a disposable buffer.
//! Nothing here supplies bytes to the title or changes completion order.
use std::{
    collections::HashMap,
    fs::{self, File},
    io::{self, Read, Seek, SeekFrom, Write},
    path::{Path, PathBuf},
    sync::{
        OnceLock,
        mpsc::{self, SyncSender},
    },
    time::{Duration, Instant, UNIX_EPOCH},
};

const BLOCK: u64 = 256 << 10;
const MAX_TRACKED: usize = 131_072;
const MAX_KEEP: usize = 8192;
const MAGIC: &[u8; 8] = b"LARP7R01";
const RECORD: usize = 20;
const LIMIT: Duration = Duration::from_secs(40);
type Map = HashMap<(u64, u64), u32>;
struct Hit {
    id: u64,
    offset: u64,
    len: usize,
    weight: u32,
}
static TX: OnceLock<SyncSender<Hit>> = OnceLock::new();

// Name, byte count and modification time need only identify a hint. Even
// on a collision the result is discarded and the real request runs normally.
fn identity(name: &str, meta: &fs::Metadata) -> Option<u64> {
    if !meta.is_file() || meta.len() < (1 << 20) {
        return None;
    }
    let time = meta
        .modified()
        .ok()?
        .duration_since(UNIX_EPOCH)
        .ok()?
        .as_nanos();
    Some(
        name.to_lowercase()
            .bytes()
            .chain(meta.len().to_le_bytes())
            .chain(time.to_le_bytes())
            .fold(0xcbf29ce484222325, |h, b| {
                (h ^ u64::from(b)).wrapping_mul(0x100000001b3)
            }),
    )
}

pub fn key(name: Option<&str>, file: &File) -> Option<u64> {
    TX.get()?;
    identity(name?, &file.metadata().ok()?)
}

pub fn observe(id: u64, offset: u64, len: usize, costly: bool) {
    if let Some(tx) = TX.get() {
        let weight = if costly { 4 } else { 1 };
        // Full mailbox, storage errors, or no learner: skip the observation.
        let _ = tx.try_send(Hit {
            id,
            offset,
            len,
            weight,
        });
    }
}

fn add(map: &mut Map, h: Hit) {
    if h.len == 0 {
        return;
    }
    let first = h.offset / BLOCK;
    let last = h.offset.saturating_add(h.len as u64 - 1) / BLOCK;
    for page in first..=last.min(first + 31) {
        let k = (h.id, page);
        if map.len() < MAX_TRACKED || map.contains_key(&k) {
            let count = map.entry(k).or_default();
            *count = count.saturating_add(h.weight);
        }
    }
}

fn top(map: &Map, n: usize) -> Vec<((u64, u64), u32)> {
    let mut list: Vec<_> = map.iter().map(|(k, v)| (*k, *v)).collect();
    let rank = |&(k, score): &((u64, u64), u32)| (std::cmp::Reverse(score), k);
    if list.len() > n {
        list.select_nth_unstable_by_key(n, rank);
        list.truncate(n);
    }
    list.sort_unstable_by_key(rank);
    list
}

fn save(path: &Path, map: &Map) -> io::Result<()> {
    let mut data = MAGIC.to_vec();
    for ((id, page), score) in top(map, MAX_KEEP) {
        data.extend_from_slice(&id.to_le_bytes());
        data.extend_from_slice(&page.to_le_bytes());
        data.extend_from_slice(&score.min(256).to_le_bytes());
    }
    let temp = path.with_extension(format!("{}.part", std::process::id()));
    let mut file = File::options().write(true).create_new(true).open(&temp)?;
    let result = file.write_all(&data);
    drop(file);
    let result = result.and_then(|_| fs::rename(&temp, path));
    if result.is_err() {
        let _ = fs::remove_file(temp);
    }
    result
}

fn load(path: &Path) -> Option<Map> {
    let mut data = Vec::new();
    let file = File::open(path).ok()?;
    file.take((MAGIC.len() + RECORD * MAX_KEEP + 1) as u64)
        .read_to_end(&mut data)
        .ok()?;
    let payload = data.strip_prefix(MAGIC)?;
    if payload.len() % RECORD != 0 {
        return None;
    }
    let mut map = Map::new();
    for r in payload.chunks_exact(RECORD) {
        let id = u64::from_le_bytes(r[..8].try_into().ok()?);
        let page = u64::from_le_bytes(r[8..16].try_into().ok()?);
        let score = u32::from_le_bytes(r[16..].try_into().ok()?);
        if !(1..=256).contains(&score) || page > u64::MAX / BLOCK {
            return None;
        }
        map.insert((id, page), score);
    }
    Some(map)
}

#[cfg(windows)]
fn link(m: &fs::Metadata) -> bool {
    use std::os::windows::fs::MetadataExt;
    m.file_attributes() & 0x400 != 0 // FILE_ATTRIBUTE_REPARSE_POINT, including junctions
}
#[cfg(not(windows))]
fn link(m: &fs::Metadata) -> bool {
    m.is_symlink()
}

// Resolve hints only against regular files actually below the title root.
// The binary profile cannot select paths. Avoid junctions and bound traversal.
fn index(root: &Path, start: Instant) -> HashMap<u64, PathBuf> {
    let mut found = HashMap::new();
    let mut dirs = vec![(root.to_owned(), 0)];
    let mut left = 16_384;
    while let Some((dir, d)) = dirs.pop() {
        let Ok(entries) = fs::read_dir(dir) else {
            continue;
        };
        for entry in entries.flatten() {
            if left == 0 || start.elapsed() >= LIMIT {
                return found;
            }
            left -= 1;
            let Ok(meta) = entry.metadata() else { continue };
            if link(&meta) {
                continue;
            }
            if meta.is_dir() && d < 8 {
                dirs.push((entry.path(), d + 1));
            } else if let Some(id) = identity(&entry.file_name().to_string_lossy(), &meta) {
                found.insert(id, entry.path());
            }
        }
    }
    found
}

fn read_ahead(root: &Path, map: &Map, mb: usize, start: Instant) -> u64 {
    if map.is_empty() || mb == 0 {
        return 0;
    }
    let paths = index(root, start);
    let mut pages: Vec<_> = top(map, MAX_KEEP)
        .into_iter()
        .map(|(k, _)| k)
        .filter(|(id, _)| paths.contains_key(id))
        .take(mb.min(2048) * 4)
        .collect();
    pages.sort_unstable();
    let mut total = 0;
    let mut buf = vec![0; BLOCK as usize];
    let mut iter = pages.into_iter().peekable();
    while let Some(&(id, _)) = iter.peek() {
        if start.elapsed() >= LIMIT {
            break;
        }
        let group = std::iter::from_fn(|| iter.next_if(|k| k.0 == id));
        let path = &paths[&id];
        let mut file = File::open(path).ok();
        let size = file
            .as_ref()
            .and_then(|f| f.metadata().ok())
            .map_or(0, |m| m.len());
        let mut next = 0;
        for (_, page) in group {
            if start.elapsed() >= LIMIT {
                return total;
            }
            let Some(f) = file.as_mut() else { continue };
            let Some(offset) = page.checked_mul(BLOCK).filter(|o| *o < size) else {
                continue;
            };
            let n = BLOCK.min(size - offset) as usize;
            if (next != offset && f.seek(SeekFrom::Start(offset)).is_err())
                || f.read_exact(&mut buf[..n]).is_err()
            {
                file = None;
                continue;
            }
            next = offset + n as u64;
            total += n as u64;
        }
    }
    total
}

fn learn_every(rx: mpsc::Receiver<Hit>, mut map: Map, path: PathBuf, interval: Duration) {
    // De-emphasise older trips; replace the profile only after useful reads.
    for v in map.values_mut() {
        *v = (*v / 4).min(16);
    }
    map.retain(|_, v| *v > 0);
    let mut last = Instant::now();
    let mut updates = 0;
    loop {
        match rx.recv_timeout(Duration::from_secs(2)) {
            Ok(h) => {
                add(&mut map, h);
                updates += 1;
            }
            Err(mpsc::RecvTimeoutError::Disconnected) => return,
            Err(mpsc::RecvTimeoutError::Timeout) => (),
        }
        if updates >= 256 && last.elapsed() >= interval {
            if let Err(e) = save(&path, &map) {
                tracing::warn!("Shadow V11 archive profile unavailable: {e}");
                return;
            }
            tracing::info!(
                "Shadow V11 archive profile saved blocks={}",
                map.len().min(MAX_KEEP)
            );
            updates = 0;
            last = Instant::now();
        }
    }
}

pub fn start(root: &Path, cfg: &crate::Config) {
    let yes = |key| std::env::var(key).is_ok_and(|s| s.trim() == "1");
    if !yes("LARP_SHADOW_PC")
        || !yes("LARP_SHADOW_STREAM")
        || !yes("LARP_SHADOW_WATCH")
        || yes("LARP_PRELOAD")
        || !super::native()
        || TX.get().is_some()
    {
        return;
    }
    let mb = std::env::var("LARP_SHADOW_PREHEAT_MB")
        .ok()
        .and_then(|s| s.parse::<usize>().ok())
        .unwrap_or(0)
        .min(2048);
    if mb == 0 {
        return;
    }
    let Ok(dir) = cfg.cache_subdir("shadow-v11") else {
        return;
    };
    let path = dir.join("archives.v1");
    let map = load(&path).unwrap_or_default();
    let start = Instant::now();
    tracing::info!(
        "Shadow V11 archive scan blocks={} budget_mb={}",
        map.len(),
        mb
    );
    let bytes = read_ahead(root, &map, mb, start);
    tracing::info!(
        "Shadow V11 archive preheat bytes={} ms={} hints={}",
        bytes,
        start.elapsed().as_millis(),
        map.len()
    );
    let (tx, rx) = mpsc::sync_channel(4096);
    if std::thread::Builder::new()
        .name("archive hints".into())
        .spawn(move || learn_every(rx, map, path, Duration::from_secs(30)))
        .is_ok()
    {
        let _ = TX.set(tx);
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::{AtomicU32, Ordering};
    struct Dir(PathBuf);
    impl Dir {
        fn new() -> Self {
            static N: AtomicU32 = AtomicU32::new(0);
            let dir = std::env::temp_dir().join(format!(
                "larp-archive-{}-{}-{}",
                std::process::id(),
                std::time::SystemTime::now()
                    .duration_since(UNIX_EPOCH)
                    .unwrap()
                    .as_nanos(),
                N.fetch_add(1, Ordering::Relaxed)
            ));
            fs::create_dir(&dir).unwrap();
            Self(dir)
        }
    }
    impl Drop for Dir {
        fn drop(&mut self) {
            let _ = fs::remove_dir_all(&self.0);
        }
    }

    #[test]
    fn read_across_boundaries_and_prefer_costly() {
        let mut map = Map::new();
        add(
            &mut map,
            Hit {
                id: 42,
                offset: BLOCK - 2,
                len: 3,
                weight: 1,
            },
        );
        add(
            &mut map,
            Hit {
                id: 42,
                offset: BLOCK,
                len: 30,
                weight: 4,
            },
        );
        add(
            &mut map,
            Hit {
                id: 42,
                offset: 0,
                len: 0,
                weight: 4,
            },
        );
        assert_eq!(map.len(), 2);
        assert_eq!(top(&map, 1), vec![((42, 1), 5)]);
        add(
            &mut map,
            Hit {
                id: 1,
                offset: u64::MAX,
                len: usize::MAX,
                weight: 2,
            },
        );
        assert_eq!(map.len(), 3);
    }

    #[test]
    fn save_replace_and_reject_invalid_or_torn_profiles() {
        let root = Dir::new();
        let p = root.0.join("archives.v1");
        assert!(load(&p).is_none());
        let mut map = Map::from([((3, 4), 2)]);
        save(&p, &map).unwrap();
        map.insert((6, 7), 8);
        save(&p, &map).unwrap();
        assert_eq!(load(&p).unwrap(), map);
        let mut bytes = fs::read(&p).unwrap();
        bytes.pop();
        fs::write(&p, &bytes).unwrap();
        assert!(load(&p).is_none());
        fs::write(&p, vec![0; 64]).unwrap();
        assert!(load(&p).is_none());
        fs::write(
            &p,
            [MAGIC.as_slice(), &vec![0; MAX_KEEP * RECORD + 1]].concat(),
        )
        .unwrap();
        assert!(load(&p).is_none());
    }

    #[test]
    fn reads_bound_to_budget_matching_metadata_and_eof() {
        let root = Dir::new();
        let path = root.0.join("mock.bin");
        let bytes = vec![0x54; (BLOCK * 6 + 39) as usize];
        fs::write(&path, &bytes).unwrap();
        let meta = path.metadata().unwrap();
        let id = identity("MoCK.BIN", &meta).unwrap();
        let mut map = Map::new();
        for p in 0..10 {
            map.insert((id, p), 10);
        }
        assert_eq!(read_ahead(&root.0, &map, 0, Instant::now()), 0);
        assert_eq!(read_ahead(&root.0, &map, 1, Instant::now()), 1 << 20);
        assert_eq!(
            read_ahead(&root.0, &map, 2, Instant::now()),
            bytes.len() as u64
        );
        assert_eq!(fs::read(&path).unwrap(), bytes);
        File::options()
            .write(true)
            .open(&path)
            .unwrap()
            .set_len(BLOCK * 5)
            .unwrap();
        assert_eq!(read_ahead(&root.0, &map, 2, Instant::now()), 0);
    }

    #[test]
    fn learner_flushes_on_timer_without_using_paths_from_hints() {
        let root = Dir::new();
        let p = root.0.join("archives.v1");
        let (tx, rx) = mpsc::sync_channel(512);
        for n in 0..256 {
            tx.try_send(Hit {
                id: 100,
                offset: n * BLOCK,
                len: 1,
                weight: 1,
            })
            .ok()
            .unwrap();
        }
        drop(tx);
        learn_every(rx, Map::new(), p.clone(), Duration::ZERO);
        let map = load(&p).unwrap();
        assert_eq!(map.len(), 256);
        assert_eq!(read_ahead(&root.0, &map, 1, Instant::now()), 0);
    }

    #[cfg(unix)]
    #[test]
    fn links_cannot_extend_the_scan() {
        let root = Dir::new();
        let outside = Dir::new();
        let f = outside.0.join("mock.bin");
        fs::write(&f, vec![1; 1 << 20]).unwrap();
        std::os::unix::fs::symlink(&outside.0, root.0.join("external")).unwrap();
        std::os::unix::fs::symlink(&f, root.0.join("mock.bin")).unwrap();
        assert!(index(&root.0, Instant::now()).is_empty());
    }
}
