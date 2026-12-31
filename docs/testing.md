# Testing Suite & Verification Guide

Musii has unit, widget, and integration tests, plus the library audit regressions under `tool/audit`. See the [engineering handoff](ai-handoff.md) for the latest verified revision and Android build workflow.

---

## 1. Running Tests

### Run the full local suite

```bash
flutter test --no-pub test tool/audit
```

### Run with code coverage

```bash
flutter test --coverage
```

### Run static analysis

```bash
flutter analyze --no-pub
```

### Format changed Dart files

```bash
dart format path/to/changed_file.dart
```

---

## 2. Selected test paths

```
test/
├── unit/
│   ├── metadata_normalization_test.dart   # Tag cleaning, track prefix removal, artist deduplication
│   ├── result_and_failures_test.dart       # Sealed Result<S, F> functional error handling
│   ├── cache_and_playback_state_test.dart  # PlayerStateSnapshot, repeat modes, greeting calculation
│   └── playlist_and_search_test.dart       # Playlist model copyWith, search result emptiness
├── widget/                                # Screen and interaction tests
├── integration/                           # Repository, queue, and migration tests
└── widget_test.dart                        # MusiiApp launch smoke test, Cupertino tab switching
```

---

## 3. Test Coverage Breakdown

### `test/unit/metadata_normalization_test.dart`
- Verifies that track numbers (`01 - `, `01. `, `[01] `, `1-01`) are stripped from song titles.
- Verifies filename fallback formatting when audio tags are missing.
- Verifies that artist aliases ("Various Artists", "V/A", "VA") map to the canonical constant.
- Verifies that SHA-256 artwork hash keys are deterministic and case-insensitive.

### `test/unit/result_and_failures_test.dart`
- Verifies `Result.success` unpacking and functional `fold` mapping.
- Verifies `Result.failure` containment of `AppFailure` instances.
- Verifies error details, HTTP status code propagation, and technical details.

### `test/unit/cache_and_playback_state_test.dart`
- Verifies `AppGreeting.getGreeting` according to current local hour.
- Verifies `PlayerStateSnapshot.hasNext` and `hasPrevious` boundary calculations.
- Verifies `AudioRepeatMode` enum parsing and default fallbacks.

### `test/unit/playlist_and_search_test.dart`
- Verifies `Playlist.copyWith` immutability and property assignment.
- Verifies `SearchResults.isEmpty` and `isNotEmpty` composite logic.

### `test/widget_test.dart`
- Pumping of `MusiiApp` wrapped in `ProviderScope`.
- Verification of Cupertino tab labels (`Home`, `Library`, `Search`, `Settings`).
- Tab navigation transitions and stream query timer cleanup.

### YouTube Music regressions

- Signed-out Home, Drive source switching, personalized Home after sign-in, library pagination, mix playback, sign-out, and paginated search with stale-response handling. [Discovery widget tests](../test/widget/youtube_music_discovery_test.dart)
- Saved session restoration, sign-out cleanup, and cancelled or rejected sign-in. [Account tests](../test/unit/youtube_music_account_test.dart)
- Mixed queue restoration, repeated entries, a skip during an in-flight resolution, and retry at the saved position. [Playback integration tests](../test/integration/youtube_music_playback_test.dart)
- History sharing preference, played ranges across pauses and seeks, report continuation, and account changes. [History tests](../test/unit/youtube_music_playback_history_test.dart)
- Schema v12 to v13 migration and preservation of Drive track references. [Database migration tests](../test/integration/database_migration_test.dart)
- LRCLIB lookup, synchronized lyric persistence, local reuse, and plain YouTube Music fallback. [Lyrics loader tests](../test/unit/youtube_music_lyrics_loader_test.dart)

These tests use doubles for platform channels and remote services. A live catalog check covers a signed-out Home load, a result from each category, and a playlist continuation. On Android, play a result, open Lyrics, and test a Drive → YouTube Music → Drive queue with the screen locked. When verifying Last.fm, use the submitted history or successful sync log to confirm delivery.

On Android, sign in from YouTube Music Home with an account that has saved music and personal mixes. Open all four library categories, load another page, and play a mix. Relaunch to verify that the account restores. Sign out from the account tile and check that public discovery returns.

To check history delivery, sign in with YouTube watch history enabled. Turn on **Settings → YouTube Music → Sync listening history**, play a YouTube Music song for at least 30 seconds, and check the same account's History in YouTube Music. Turn the switch off and play a different song to verify that it stays out of YouTube's history. Relaunch Musii and check the switch again.

If Google offers an optional setup prompt during sign-in, tap **Not now**. Check that the dialog returns to Musii once YouTube Music verifies the session. If Google stops on another page, tap **Continue to YouTube Music** and check that the existing WebView session can finish connecting.


## Targeted Jam photo checks

Run these from the repository root to verify the photo flow without running the full Flutter or browser suites.

```sh
flutter analyze --no-pub
flutter test --no-pub --concurrency=1 --plain-name 'temporary photo' test/widget/jam_sheet_test.dart
flutter test --no-pub --concurrency=1 test/integration/jam_transport_test.dart
cd services/jam
npm run check
npx tsx --test --test-name-pattern='temporary photos' test/worker.test.ts
npx playwright test browser-test/room.spec.ts --grep 'temporary photos' --workers=1
npm run build
npx wrangler deploy --dry-run --config wrangler.local.jsonc
```

Worker tests advance a fake clock to check exact access expiry, replay, and cleanup retries. Chromium uses isolated local R2 and independent browser sessions. Set `MUSII_PHOTO_SCREENSHOTS` to an existing writable directory to capture the preview, inline photo, and viewer. Verify Android camera, picker, codecs, TalkBack, and audible playback separately using the [photo smoke test](../services/jam/README.md#photo-smoke-tests).


## Jam moment checks

- Run `flutter test --no-pub test/unit/jam_moment_test.dart test/widget/jam_sheet_test.dart`. Use fictional lyrics in new fixtures. The tests cover wire data, selection boundaries, date-based expiry, and the three Android entry points.
- In `services/jam`, run `npm run check`, `npm test`, and `npm run test:browser`. The Worker suite covers SQLite changes, per-socket fallback, idempotency, authorization, stale seeks, expiry, and occurrence offsets. Chromium covers two-way sharing, chat draft preservation, safe lyric rendering, and playback actions with independent participants.
- On an Android phone and a browser, share a timestamp at zero and near the end of a song, and share an instrumental segment. Adjust the memo timestamp while playback continues. Switch tracks while the composer is open, then send the captured moment. Repeat with a paused song, a narrow screen, large text, both themes, TalkBack, and the keyboard visible. Confirm dismissing a draft preserves any separate Room Chat text and reply.
- On Android, verify automatic lyric matching for a line-timed and a word-timed song. Select four consecutive lines, try to select a fifth, and deselect from each end. Share plain lyrics with and without a timestamp. Try a source change, an unavailable provider and a retry. Verify the sender and recipient both see the actual permitted excerpt and label when it was selected manually.
- Repeat as host, guest with playback controls, and guest with controls off. Open a card and cancel the shared seek. Change the active song right before a seek confirmation. Queue the same recording with two different timestamps and reorder it before playback. Confirm activation starts at each occurrence's offset, pause and resume follow the current room position, and expiry removes the cards while queued occurrences remain.
- Run mixed-version checks with a previous APK in either role and repeat with a browser on the same Worker. Drop the connection before an acknowledgement and retry against replay. Hold an action sheet open until expiry. Verify saved state on Android and audible starts in the browser’s visible YouTube player. Use a GitHub Actions APK for device testing.

## Lyrics image sharing

Run the focused tests with fictional lyrics and generated artwork fixtures.

```sh
flutter test --no-pub test/unit/lyric_image_selection_test.dart test/unit/lyric_image_export_test.dart test/widget/lyric_image_card_test.dart test/widget/lyric_image_flow_test.dart test/widget/lyrics_sheet_test.dart test/widget/now_playing_stress_test.dart
```

The tests cover lyric occurrences and stanza gaps, source invalidation, selection across track changes, word timing, rights confirmation, preview settings, a small viewport with large text, file retention, and error recovery. The card tests compare the Flutter preview’s pixels to the decoded PNG and check all three output dimensions. To write synthetic preview and export screenshots, set `MUSII_LYRIC_IMAGE_SCREENSHOTS` to a writable directory. Optionally set `MUSII_LYRIC_IMAGE_FONT` to a local Roboto TTF for rendered text in the screenshots.

Use the existing GitHub Actions APK workflow for Android checks. Prepare music, artwork and lyrics you have permission to share.

- Open a song with lyrics from YouTube Music, LRCLIB, NetEase, and QQ Music. Try the share icon and a line long press for each provider. Check that the preview and PNG contain the full song title and artist. Try a song with a missing credit and switch to the library lyrics when offered.
- Play a library song and check that normal timed rows seek, auto-follow and the source menu still work. Use the Share button before the first line, during an active line and during an instrumental break. Long-press a synced, word-synced and plain line. Repeat from a nonplaying library preview and offline with local assets.
- Select one and five lines, try a sixth, trim both ends, clear the range, and press system Back from both steps. Scroll manually before entering selection and verify position and follow behavior on return. Change the playback track while selecting and again during preview. Check the draft's captured song, then cancel back to the current lyrics. Repeat during background/resume and automatic advancement.
- Verify all three PNG dimensions in Pictures/Musii. Compare them to the preview and inspect small-screen, large-font and TalkBack focus order, selection announcements, back navigation, gesture insets, and both app themes. Try each style, artwork consent, missing artwork and a long multilingual excerpt.
- On Android 10 or newer, verify scoped gallery save. On Android 7–9, deny the storage request, grant it on retry, and confirm the actual gallery copy. Cancel the Android Sharesheet, then retry with available targets such as Instagram, Facebook or WhatsApp. Check that a target can open the PNG and the draft survives. On a low-memory device, try repeated export, returning from the chooser and backgrounding without audio interruption. Verify solo playback and repeat eligible and gated cases as Jam host and guest when available.

## Playlist import

Run targeted verification from the repository root.

```sh
flutter analyze --no-pub
flutter test --no-pub test/unit/playlist_import_test.dart test/integration/playlist_import_flow_test.dart test/integration/spotify_playlist_source_test.dart test/integration/database_migration_test.dart test/integration/library_database_flow_test.dart test/integration/google_drive_sync_regression_test.dart test/unit/youtube_music_account_test.dart test/widget/playlist_import_widget_test.dart test/widget/youtube_music_discovery_test.dart
```

The fixtures use fictional metadata and fake destination providers. They exercise the 120-song review flow, pause and database reopen at 77 of 120, queue filtering, duplicate and mixed-source behavior, a v19 database with repeated memberships, repair after ordinary playlist edits, linked-playlist rollback and ambiguous writes, loopback PKCE, owner checks, and the file flow at 360dp in light and dark themes.

Use an APK from the existing GitHub Actions workflow for device checks. Without Spotify configuration, open Library → Playlists → + and use a file exported from an account you control or the documented CSV format. Test picker cancellation, interrupted reads, Android Back, background/resume and force-stop, paused and active playback, and matching while connected to Jam. Check enlarged text, TalkBack, keyboard insets, and both themes. Capture the nine approved states on the device as applicable and compare with the mockups.

With the approved Spotify app configured, test the browser callback, cancellation, owned private and non-owned playlist links, multiple playlist selection, account switch and an expired authorization. With an active YouTube Music account, verify a private linked playlist, including ordering after the initial 50 songs. Exercise local fallback with a mixed playlist. The automated checks do not verify real provider access or Android rendering. [Configuration and recovery](playlist-import.md)
