# Musii Jam playback audit

Tested main at `4c67d4384887c6142dfa1550e20440f806768172` on 2026-12-07. The Flutter Dart VM rendered the app's Now Playing and Jam widgets at phone sizes. The real Dart transport, controller, playback handler, catalog and database ran against a local Wrangler Worker. The harness simulated platform audio and used a local image fixture. Headed Chromium exercised the web client separately.

## Confirmed findings

### JAM-11 · Medium · Now Playing loses album art in Jam

**Reproduce.** Start an eligible YouTube Music track with artwork in solo playback. Create a Jam while that song is selected, start shared playback, and open Now Playing on both host and guest. Repeat with the same cover already saved in both clients' local catalogs.

**Observed.** The solo screen used the file-backed artwork. In Jam the host and guest had the same title and recovered album name, but the cover was replaced by the gradient and the song's initial. Both playback `Track` objects had null `artworkPath` and `artworkUrl`, and the Dart media item's `artUri` was null. Both catalog rows still held the original artwork. Leaving Jam restored the host's solo cover.

**Expected.** Keep the known cover when the same track enters a room. Recipients without saved artwork should have a consistent thumbnail fallback when available.

**Code path.** `JamEntry.toTrack()` creates a track without artwork. The controller's catalog write preserves an existing row, then the controller hands the artwork-free track to the audio handler. The queue row derives its own YouTube thumbnail from the video ID, which explains why the queue can display art independently of Now Playing.

[Room track conversion](../lib/features/jam/domain/jam_protocol.dart#L182) · [Playback handoff](../lib/features/jam/data/jam_controller.dart#L948) · [Queue thumbnail](../lib/features/jam/presentation/jam_queue.dart#L721)

### JAM-12 · Medium · Selecting a track, pressing Next, or resuming gives delayed feedback

**Reproduce.** Create a room and select a YouTube Music song from the catalog. Once something is playing, queue a second track and tap Next from Now Playing. Then pause the room and tap Play in Now Playing. Use a slow connection or relay the command and response frames with 600 ms added in each direction.

**Observed.** The first selection retained the empty player until a room snapshot arrived. Next retained the previous title and left the control enabled. Play retained its icon and remained tappable during command submission and after a scheduled resume arrived. The existing “Loading audio…” state appeared once the confirmed track entered local audio loading. The 600 ms relay profile took about 1.2 seconds to deliver the selection snapshot. A slower profile took about 2.4 seconds.

**Expected.** Acknowledge the tap on the next render with an accessible pending label or loading indicator. Keep that feedback through confirmation and transition scheduling, then show audio loading if needed. Clear the pending state on success, rejection, or disconnect and surface any outcome where the action was taken. Shared playback can still follow the Worker schedule.

**Code path.** The playback handler forwards Jam intents and returns. Now Playing reads local player flags for loading and the Play/Pause icon. Command acknowledgement and scheduled playback are tracked separately in the controller and room snapshot.

[Playback action forwarding](../lib/features/playback/data/repositories/playback_repository_impl.dart#L592) · [Now Playing loading state](../lib/features/playback/presentation/pages/now_playing_page.dart#L525) · [Controller command handling](../lib/features/jam/data/jam_controller.dart#L597) · [Worker scheduling](../services/jam/src/reducer.ts#L371)

### JAM-13 · Medium · Repeated Play taps create duplicate requests and hide the rejection

**Reproduce.** Open Now Playing in a room with a paused track. Add 600 ms in each direction for playback commands and responses. Tap Play twice before the first room update.

**Observed.** The two taps sent separate command IDs with the same expected playback revision. The Worker accepted the first request and rejected the second with `STALE_PLAYBACK`. Playback resumed once. The controller recorded “Room playback changed. Try again.”, but Now Playing did not display the message. One run received the scheduled resume at 1,282 ms and applied it at 1,422 ms after the first tap.

**Expected.** While Play is pending, another tap should have a clear meaning. Coalesce identical requests or disable the duplicate action until the outcome is known. If an action is rejected, show the result on the originating screen.

[Now Playing Play/Pause handler](../lib/features/playback/presentation/pages/now_playing_page.dart#L600) · [Acknowledgement handling](../lib/features/jam/data/jam_controller.dart#L438) · [Worker revision check](../services/jam/src/reducer.ts#L364)

### JAM-14 · Medium · Play cannot start the first queued track in an empty room

**Reproduce.** Create a Jam without a current track. Enqueue one eligible song with the queue action or from a guest. On the host, press Play in Now Playing. Open the Jam sheet and check Play and Next in the Queue header.

**Observed.** Now Playing rendered an enabled Play button, but tapping it sent zero commands. The Jam sheet disabled Play while showing “Nothing playing” and the queued song. Next was enabled and started the song from the same room state.

**Expected.** Offer Play when the room can start its first queue entry. Otherwise, make the unavailable action clear and expose the available way to start.

**Code path.** Now Playing requires a local track before it calls Resume. The Jam sheet requires the room's current track before it enables Play. The Worker can schedule Play from the head of the queue even when the room has no current track.

[Now Playing guard](../lib/features/playback/presentation/pages/now_playing_page.dart#L614) · [Jam sheet guard](../lib/features/jam/presentation/jam_queue.dart#L413) · [Worker Play handling](../services/jam/src/reducer.ts#L413)

### JAM-15 · Low · The last selection in a burst can be silently dropped

**Reproduce.** With host and guest connected, call the app's playback repository with 40 distinct track selections in one burst while responses are delayed by 600 ms each way.

**Observed.** The app sent 32 commands and the Worker accepted all 32. The last eight never reached the wire. Both clients converged on selection 32, leaving selection 40 unapplied. The controller set “Waiting for the room to confirm earlier commands.”, which Now Playing did not display. This was an automated stress workload.

**Expected.** Surface backpressure to the user when it prevents a selection. Keep the latest selection actionable or indicate that the user must submit it again.

[Controller in-flight limit](../lib/features/jam/data/jam_controller.dart#L648) · [Worker track-change publication](../services/jam/src/reducer.ts#L215)

### JAM-16 · Medium · Collection Play and Shuffle drop the rest of the collection in Jam

**Reproduce.** Join a Jam and open a YouTube Music album, artist, or playlist with several loaded songs. Use the page-level Play or Shuffle control where available. Check the current track and Up Next in the Jam sheet.

**Observed.** A Dart VM probe clicked Play and Shuffle on album and artist detail and Play on public playlist detail, using two loaded tracks per page. Each host action sent one `playTrack` command and left the pre-existing room queue intact. Play selected the first track. Shuffle chose one starting track locally and sent no shuffled sequence. With playback permission disabled, a guest's collection Play request sent one `enqueue` command for the first track.

**Code path.** The album, artist, and playlist supply a list to the playback repository. The Jam branch returns after forwarding a single track. The public YouTube playlist detail offers Play, while album and artist detail offer both controls.

**Expected.** A collection-level action should play or queue the eligible songs loaded for that collection in the chosen order, within the room's queue limits. Collection-level Shuffle should affect the queued sequence as well as the starting song. The action should make any omitted songs visible.

[Album playback](../lib/features/library/presentation/widgets/album_detail_view.dart#L59) · [Artist playback](../lib/features/youtube_music/presentation/youtube_music_catalog_widgets.dart#L380) · [Playlist playback](../lib/features/youtube_music/presentation/youtube_music_catalog_widgets.dart#L576) · [Jam playback branch](../lib/features/playback/data/repositories/playback_repository_impl.dart#L592)

### JAM-17 · Low · A populated Jam has no Clear Up Next action

**Reproduce.** While hosting, open the Jam sheet with a current track and several songs in Up Next. Check the queue header and the individual row menus.

**Observed.** The host's Jam sheet showed two queued songs with no **Clear Queue** or **Clear Up Next** control. Calling either solo clear method while joined sent zero room commands and left both entries in place. The room offers **Remove from queue** per entry, and the Jam protocol only supports individual removal.

**Expected.** A member with queue-edit permission should be able to clear the upcoming shared entries in one action and keep the current song playing.

[Jam row removal](../lib/features/jam/presentation/jam_queue.dart#L218) · [Jam action list](../lib/features/jam/domain/jam_protocol.dart#L85) · [Solo clear methods](../lib/features/playback/data/repositories/playback_repository_impl.dart#L1375)

### Search and Add to Jam behavior

Tapping a YouTube song result starts that selected song for a member with playback permission. The Dart VM probe tapped the second of two results and observed one `playTrack` command, with the pre-existing Up Next entry intact. A guest without playback permission goes through the same single-track branch and queues the selected song. Search passes the results list to the local playback repository, and only the selected song reaches the Jam command.

**Add to Jam** in a song's overflow menu appends one occurrence of that song for either role. In the probe, choosing it for the first result appended that one song and left the second result playing. The action uses `playLast` with one track. The large Play and Shuffle controls are the collection-level actions.

[YouTube search song rows](../lib/features/search/presentation/widgets/search_sections.dart#L115) · [Track playback callback](../lib/features/youtube_music/presentation/youtube_music_catalog_widgets.dart#L57) · [Add to Jam menu action](../lib/features/library/presentation/widgets/track_overflow_sheet.dart#L317) · [Single-track enqueue](../lib/features/playback/data/repositories/playback_repository_impl.dart#L1235)

## Selection latency

Single-machine probe, with 350 ms of simulated audio load per client. The relay applied the stated delay to outgoing command frames and incoming snapshot and acknowledgement frames. Clock probes used the undelayed loopback path. Each row is one selection, with times measured from submission. The first row starts an empty room. Subsequent rows switch tracks.

| Added delay each way | Host snapshot | Host player reports Playing | Guest player reports Playing |
| --- | ---: | ---: | ---: |
| 0 ms | 36 ms | 392 ms | 1,282 ms |
| 75 ms | 196 ms | 552 ms | 1,449 ms |
| 600 ms | 1,253 ms | 1,611 ms | 2,510 ms |
| 1,200 ms | 2,440 ms | 2,798 ms | 3,696 ms |

The host's local loading feedback began with the confirmed track. The guest's later update is consistent with the Worker's 900 ms publication window for direct selections and Next. Resume uses a separate 750 ms scheduled transition for an already-selected track. These timings describe simulated player state and app feedback. Android rendering, platform notifications, real YouTube audio buffering, and cross-device acoustic sync remain unmeasured.

[Track publication window](../services/jam/src/protocol.ts#L12) · [Worker transition logic](../services/jam/src/reducer.ts#L364)

## Verification

| Environment | Result |
| --- | --- |
| Flutter 3.47.2 and Dart 3.13.2 | Static analysis reported zero issues. All 422 existing Flutter tests passed. |
| Dart VM with two Flutter clients and a local Worker | All five audit probes reproduced their expected observations. With an injected socket close, the host's Next control disabled while reconnecting. A guest with shared controls changed tracks during the interruption. The host reconnected in 1,065 ms and played the guest's selection by 1,876 ms, measured from the guest's submission. A guest without shared controls could enqueue and could not seek. |
| Collection follow-up on `971e06f` | The Dart VM probe passed with fixture catalog data and the real local Worker. It exercised album, artist and playlist controls, a search-result row, the Add to Jam menu, a guest without playback permission, and the host's queue clear paths. Static analysis and all 422 tracked Flutter tests passed again. |
| Node 22.23.1 and local Worker | Type checks and all 31 tests passed. Coverage included permissions, seat limits, stale queue edits, rapid track changes, reconnect and ticket replacement, persistence, chat replay and Song Turn. |
| Headless Chromium | All seven Playwright tests passed. |
| Headed Chromium on the Linux desktop | All seven Playwright tests passed with a 60-second test budget. Covered two-client transport and buffering, queue occurrence edits, reconnect, chat replay, Song Turn, and simulated YouTube errors. |

The first headed run passed six of seven tests under the default 30-second budget. The two-client test timed out while waiting for the guest to show Paused after the host tapped Pause following a guest Next. Two isolated headed reruns passed in about 21 seconds each, and the full headed rerun passed. The failing run did not capture the Pause acknowledgement, so the specific cause remains unverified.

## Reproduction

The tracked baseline suites can be rerun from a clean checkout.

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
cd services/jam
npm run check
npm test
npm run test:browser -- --headed --timeout 60000
```

For the end-to-end probes, start the local Worker with `npm run dev -- --ip 127.0.0.1 --port 8797` from `services/jam`. Use separate host and guest `JamController` instances with in-memory stores and databases, a simulated platform player, and phone-sized `NowPlayingPage` views. Keep the real HTTP membership and WebSocket ticket flow. A WebSocket relay can timestamp and delay only command, snapshot, and acknowledgement frames to recreate the matrix. Use distinct command IDs and compare the acknowledgement payloads, rendered text and icons, media item metadata, and both clients' final tracks.

[Dart transport tests](../test/integration/jam_transport_test.dart) · [Flutter Jam widget tests](../test/widget/jam_sheet_test.dart) · [Worker tests](../services/jam/test/worker.test.ts) · [Browser tests](../services/jam/browser-test/room.spec.ts)
