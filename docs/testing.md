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
