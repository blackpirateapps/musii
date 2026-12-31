# Lyrics Subsystem Architecture & Specification

## 1. Overview
Musii reads timed and plain embedded lyrics, sidecar `.lrc` files from Google Drive, and lyrics from online providers. Online lookup uses the track title and artist (and album or duration when available). YouTube Music uses the track's video ID.

## 2. Deterministic Lyric Priority
Indexing uses the first three sources below. The sheet's Automatic setting also checks online providers.

1. **Embedded Synced** (`LyricSource.embeddedSynced`): Synchronized time-stamped lyrics embedded directly within audio metadata tags (`SYLT`, `SLT`, or formatted LRC tags in comment/lyrics fields).
2. **Embedded Plain** (`LyricSource.embeddedPlain`): Unsynchronized lyrics text embedded within audio metadata tags (`USLT`, `ULT`, or plain text lyrics).
3. **Sidecar LRC** (`LyricSource.sidecarLrc`): Discovered `.lrc` files in the same Google Drive folder with matching base names (case-insensitive, normalized).
4. **Online** checks LRCLIB, YouTube Music on Android for tracks with a video ID, NetEase, and QQ Music in that order when there are no saved lyrics.

The Lyrics Source menu lists the providers that can serve the track. Choosing one requests only that source. The choice survives closing the sheet while the same queue item plays. A different item starts with Automatic. An empty response and a failed request have separate messages, and failed requests can be retried from the sheet.

LRCLIB, NetEase, and QQ Music require no API key or application setup. NetEase and QQ Music use their own HTTPS endpoints, which are unofficial and can change. SongSync's NetEase adapter has a hard-coded session cookie, and its QQ Music adapter uses a third-party lyrics proxy. Musii uses anonymous requests to the providers directly. [LRCLIB API docs](https://lrclib.net/docs) · [SongSync adapters](https://github.com/Lambada10/SongSync/tree/3a70ed1afa965153e6c9267d5c779fcd9b2479a3/app/src/main/java/pl/lambada/songsync/data/remote/lyrics_providers/others)

If sidecar `.lrc` files are updated or if a higher priority lyric is discovered, the database record is updated atomically.

## 3. LRC Parser Features
Located in `lib/features/lyrics/domain/services/lrc_parser.dart`:
- **Timestamp Formats**:
  - Centisecond: `[mm:ss.xx]` (e.g., `[01:23.45]`)
  - Millisecond: `[mm:ss.xxx]` (e.g., `[01:23.456]`)
- **Multi-Timestamps**: Supports multiple timestamps on a single line (e.g., `[00:12.00][00:24.00] Repeated line`), expanding each into distinct sorted `LyricLine` entries.
- **Offset Handling**: Parses ID tags such as `[offset:+/-ms]` (e.g., `[offset:+500]`) and shifts timestamps accordingly.
- **Metadata ID Tags**: Strips and ignores standard header tags (`[ar:Artist]`, `[ti:Title]`, `[al:Album]`, `[by:Author]`).
- **Range Validation**: Gracefully ignores invalid timestamp formats where seconds or minutes exceed 59 (e.g., `[99:99.99]`).
- **Plain Text Fallback**: If no timestamps are present in the text, cleanly preserves and renders the raw lines as unsynchronized plain lyrics.

## 4. Database Persistence (Drift SQLite)
`lib/core/database/tables.dart` defines the library lyrics tables.

- **`Lyrics`** (`@DataClassName('LyricRow')`):
  - `id`: Unique lyric identifier (`lyr_<trackId>`)
  - `trackId`: Unique track ID
  - `source`: Enum string (`embedded_synced`, `embedded_plain`, `sidecar_lrc`, `none`)
  - `isSynchronized`: Boolean flag
  - `offsetMs`: Millisecond offset integer
  - `rawText`: Complete raw lyric text
  - `updatedAt`: Timestamp
- **`LyricLines`** (`@DataClassName('LyricLineRow')`):
  - `id`: Line identifier (`lyrl_<trackId>_<seq>`)
  - `lyricsId`: ID of the parent lyrics record
  - `timestampMs`: Millisecond timestamp
  - `content`: Line lyric text (mapped to database column `text`)
  - `sequence`: Ordering integer

Schema version 16 adds `OnlineLyrics`. Successful online lyrics are cached by track, provider, and lookup metadata. Confirmed misses expire in memory, and network failures stay retryable. Previously stored LRCLIB and YouTube Music lyrics remain readable.

## 5. UI Presentation (`LyricsSheet`)
- The Now Playing lyrics popup follows the current track as the queue advances. Library track menus open a preview of the selected track, with synchronization and seeking available while that track is current.
- Pins the artwork, track metadata, and source picker above the scrolling lyrics. The backdrop uses a bounded palette cache keyed by artwork identity and revision. Missing or failed artwork uses an indigo, plum, and copper gradient.
- The synchronized list follows the active line near 45% of the viewport when scroll bounds permit. Its lazy slivers anchor directly at off-screen rows, including wrapped lyrics after a distant seek.
- Tap-to-seek: Tapping any lyric line immediately seeks playback to that line's timestamp.
- User scroll detection: If the user scrolls away, auto-scroll pauses and a floating "Return to current line" button appears.
- Supports plain lyrics mode and empty states when no lyrics are available.

Word-timed highlighting renders paused seeks directly from the audio position. It holds at the audio clock during buffering and extrapolates only while playback advances. Line-timed lyrics brighten the whole current line.

Inline lyrics skip lyric subscriptions on compact screens or when the setting is disabled. The per-track stream is released when the inline reel and full lyrics view have both stopped watching it.

The lyrics panel skips automatic scroll animation, row transitions, and clock extrapolation when the platform requests reduced motion. Timed highlighting still follows the reported audio position.

## 6. Lyrics image sharing

The Lyrics sheet can make a PNG from one to five consecutive logical lines in eligible library or online lyrics. **Share lyrics** uses the active synced line when one is available. A long press starts with the pressed line. Blank stanza rows preserve spacing and count as zero lines. An instrumental or excluded row blocks extension. Tapping a selected endpoint removes it. Tapping an interior row keeps the nearer side, with ties keeping the earlier side.

Embedded and sidecar lyrics require a per-draft rights confirmation. Local album artwork has a separate opt-in when a cached file is available. An image falls back to the app's palette and an initial tile when the artwork isn't authorized or can't be loaded. Album colors come from the same extractor as the Lyrics sheet. The visual reference's invented waveform is represented by the text-only Musii mark.

The project’s image-export approval for YouTube Music, LRCLIB, NetEase, and QQ Music requires the full song title and artist on each card. Musii uses the lyrics already resolved by the sheet. If a credit is missing, either entry point explains the requirement and offers available library lyrics for the song. The renderer wraps both credits and blocks export when they cannot fit legibly. During a Jam with Moment sharing available, a lyric row’s long-press menu also offers **Share Lyrics Image**.
