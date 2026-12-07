# Musii Jam audit

[December 7 follow-up on artwork and playback latency](jam-playback-audit-2026-12-07.md)

Audited main at `f64e99a983c04dc5eeb061b4016222d30493a2c8` on 2026-12-05. Coverage included both Android roles, the deployed Jam service at `jam.blackpiratex.com`, and local Worker and Chromium runs for stress and fault injection.

## Findings

### JAM-01 · High · Android invite links fail App Links verification

**Fixed.** The live Worker serves the certificate from the audited Android APK. Google’s Digital Asset Links API confirms the association. An Android device was unavailable to repeat the invite tap.

On the Redmi K20 Pro, `pm verify-app-links --re-verify com.blackpirateapps.musii` left `jam.blackpiratex.com` in `legacy_failure`. The normal Android VIEW intent for an invite resolved to the system resolver. The installed APK declares the HTTPS host and `/join`, and its signer SHA-256 starts with `2a8d5fb4`. The deployed `/.well-known/assetlinks.json` returned HTTP 200 with an empty array, so Android has no signer association to verify. Users expect an ordinary tap on a shared invite to open Musii for join confirmation.

Reproduce with the commands below. To separate OS association from in-app parsing, deliver a fresh invite to the explicit Musii activity and verify that the sheet opens.

```sh
curl -fsS https://jam.blackpiratex.com/.well-known/assetlinks.json
adb shell pm verify-app-links --re-verify com.blackpirateapps.musii
adb shell pm get-app-links com.blackpirateapps.musii
adb shell cmd package resolve-activity --brief -a android.intent.action.VIEW \
  -c android.intent.category.BROWSABLE -d https://jam.blackpiratex.com/join
```

[Android manifest](../android/app/src/main/AndroidManifest.xml#L30-L36) · [Worker association response](../services/jam/src/worker.ts#L69-L77)

### JAM-02 · Medium · Next can acknowledge success and leave the song playing

**Fixed.** Next with an empty queue now finishes the current track during and after the publication window. Reducer tests cover both timings and confirm that peers receive the final paused state.

Start a track with **Play now** in an empty room. Press **Next** within the 900 ms publication window. In the local Worker probe the reply was accepted at playback revision 1, and the same transition kept playing after 1,050 ms. Confirm the queue is still empty and press **Next** again after the quiet period. That request advances the revision to 2 and pauses at the end of the current track. The reducer skips the empty-queue action whenever a track change is pending, then falls through to a successful acknowledgement. An accepted Next should have the same empty-queue result in both timing windows, or return an explicit rejection.

[Track-change window and Next branch](../services/jam/src/reducer.ts#L145-L210) · [Acknowledgement construction](../services/jam/src/reducer.ts#L240-L253)

### JAM-03 · Medium · Copy invite can invalidate an already-shared link

**Fixed.** Copying a valid invite returns the same link, including after another member invites someone or a full room opens a seat. Redeeming an invite only invalidates that member’s link. Browser and Worker regressions cover copying, redemption, and explicit rotation.

In Chromium, create a room and join as guest A. Generate one outstanding link from the host and a different link from guest A. Join as guest B with A’s link, bringing the roster to three. Back in the host tab click **Copy invite**. It silently requests a replacement. A fourth tab sees “This invite expired” with the original host link and joins successfully with the newly copied link. The Worker stores one link per member but increments a room-wide invite version for every join. Both clients clear their cached link on that version change. Copying then creates a new link for that member, overwriting their still-valid link. The old link should remain usable until redemption, expiration, or an explicit action that revokes it.

[Worker join and version update](../services/jam/src/worker.ts#L190-L212) · [Worker invite replacement](../services/jam/src/worker.ts#L262-L269) · [Browser invalidation](../services/jam/web/main.ts#L277-L291) · [Browser copy](../services/jam/web/main.ts#L481-L493) · [Android invalidation](../lib/features/jam/data/jam_controller.dart#L358-L367)

### JAM-04 · Medium · Browser connection loss is hidden by the previous success message

**Fixed.** The main status and live region display the connection state alongside action feedback. The browser regression drops the connection immediately after copying an invite.

Connect a browser host and guest. On the host tab, copy an invite, then click **Drop connection**. The main status and its live region stay at “Invite copied.” Playback buttons disable, the guest’s roster shows the host reconnecting, and the host diagnostics report reconnecting. The main status prioritizes the last action message and changing the connection does not clear it. A user should be able to see the current connection state even after another action provides feedback.

[Status rendering](../services/jam/web/main.ts#L394-L417) · [Drop and reconnect actions](../services/jam/web/main.ts#L587-L594)

### JAM-05 · Medium · Browser YouTube player cannot retry a failed API script load

**Fixed.** A failed script load clears the attachment attempt and tells the user how to retry. The browser regression aborts the first request, switches modes, and exercises playback with the second load.

In a local Chromium room, fail the first request for `https://www.youtube.com/iframe_api` using Playwright. Select **YouTube player** and observe the YouTube 0 error. Switch to **Simulated player**, switch back, then start a fixture. The player remains on “Loading YouTube player” and Chromium records one script request across the attempts. The mode selector marks YouTube as attached before the load succeeds. Changing modes resets the displayed player state but cannot initiate another load. The player needs a retry path after a transient startup failure.

[Mode selector](../services/jam/web/main.ts#L565-L575) · [API script failure callback](../services/jam/web/player.ts#L174-L194)

### JAM-06 · Medium · Browser room creation gets stuck when saving the display name fails

**Fixed.** The browser keeps the current session usable when storage reads, writes, or cleanup fail. The browser regression covers a display-name quota error and a guest browser with storage blocked entirely.

In local Chromium, arrange for `Storage.prototype.setItem` to throw `QuotaExceededError` for `musii.jam.name`, leaving storage reads available. Enter a valid name and click **Create room**. Chromium raises the exception, the button stays disabled on “Creating room…”, and no create request leaves the page. The display-name preference write is outside the guarded block after the UI enters the busy state. Opening the page with storage reads blocked also threw during startup before the form handlers were installed. A storage failure should either permit the current session to proceed or leave a usable form with an actionable error.

[Startup preference read](../services/jam/web/main.ts#L82-L87) · [Room creation and preference write](../services/jam/web/main.ts#L148-L175)

### JAM-07 · Low · The queue reports full well below 50 songs with valid metadata

**Fixed.** The Worker reports a separate metadata size limit, and both clients explain why the queue can fill before 50 tracks. Reducer tests cover the 50-entry cap and the metadata cap.

Send 50 ordinary enqueue requests in a room with one member and an active track. Use a valid 11-character video ID, a 200-byte title (50 instances of `🎵`) and a 120-byte artist (30 instances). The Worker preserved 13 entries, then returned `QUEUE_FULL` for the remaining 37. The last snapshot was 6,041 bytes. The short-metadata stress run reached 50 queue entries. The documented byte limit allows a lower cap, and the Worker reserves a further 2,000 bytes for snapshot growth. The clients show “queue is full” for both caps, so the message gives no reason for the early failure.

[Metadata limits](../services/jam/src/protocol.ts#L73-L85) · [Queue limits and reserved capacity](../services/jam/src/reducer.ts#L168-L177) · [Android error text](../lib/features/jam/domain/jam_protocol.dart#L320-L337) · [Browser error text](../services/jam/web/main.ts#L94-L110)

### JAM-08 · Low · The documented per-member command limit differs from playback behavior

**Fixed in the documentation.** The README describes the rolling limit for ordinary commands and the exemption for authorized Next and Play now. A Worker regression verifies both behaviors after an ordinary-command burst.

The README states that each member can send 60 commands per minute. In an isolated Worker room with shared playback enabled, one guest sent 100 track selections in a burst and all 100 were accepted. An independent member’s 65 ordinary enqueues hit `RATE_LIMITED` on the last five, including ordinary attempts that had already received `QUEUE_FULL`. The Worker directly exempts authorized track-changing commands. The peer applied only the last track selection, as designed. The distinction matters for users and maintainers sizing service load and interpreting command errors.

[Documented limits](../services/jam/README.md#L19-L25) · [Worker command accounting](../services/jam/src/worker.ts#L376-L405)

### JAM-09 · Low · Browser elapsed time jumps to the end while the last track is still playing

**Fixed.** The seekbar previews an explicit seek and keeps advancing during a scheduled end pause. The browser regression checks the elapsed time both before and after the pause takes effect.

Play the default “Invincible” fixture in a local browser room, leave the queue empty, and seek to 4:29. The browser then shows 4:33 of 4:33 while the simulated player remains in Playing state. In the recorded run, the slider reached the end 1,432 ms before the scheduled pause. The Worker preannounces the natural pause at track end. The seekbar treats its new position-sync ID as a pending user seek. The elapsed time should keep following the clock until the natural pause takes effect.

[Worker natural pause scheduling](../services/jam/src/reducer.ts#L92-L107) · [Browser pending position display](../services/jam/web/main.ts#L335-L355)

### JAM-10 · Medium · Pause cannot cancel the first scheduled start

**Fixed.** Pause cancels a scheduled first start and leaves the queued track available for Play. Reducer and browser regressions cover cancellation and restarting the same track.

In a new Chromium room, add a fixture to the queue. Click **Play**, wait for “Up next: Invincible”, and press **Pause** before the song starts. The pending start had 1,479 ms left when the probe proceeded to Pause. The server returned `QUEUE_EMPTY` and the browser displayed “Add a track to the queue first.” The queued song still started. Until the start takes effect, the reducer has a pending anchor but no current track. The Pause branch rejects that state without cancelling the pending start.

[Worker Play and Pause branches](../services/jam/src/reducer.ts#L212-L223) · [Browser queue error](../services/jam/web/main.ts#L100-L104)

## Android and deployed service

The exact-build tests used a Redmi K20 Pro running Android 16 (API 36), with a 1080 × 2340 display. The initial smoke test used the APK already on the handset. Its SHA-256 differed from the main artifact despite sharing version `1.0.0`, version code `2002`, and the same signer. After verifying the GitHub Actions archive digest, I installed the arm64 release APK from CI run `47529698675` in place and checked the installed package bytes. The installed package and artifact shared SHA-256 `be33a817cfe2f117590bd6b831771a345438a7726aed118ae9625016ea9895ba`. [Build Musii Android APK for the audited commit](https://github.com/blackpirateapps/musii/actions/runs/47529698675)

With the exact APK as guest, a browser host cued “Invincible” (`J2X5mJ3HDYE`). The Android media session reached Playing. Android’s media Pause did not pause the room while guest controls were off. After the host enabled guest controls, the guest paused the room, sought to 42 seconds, and resumed playback. Android and the simulated browser both reported 42,000 ms at the paused seek. The phone kept the same process and returned to the connected sheet after two Home-and-return cycles. Browser moderation removed the phone and its solo media session restored paused at 23,042 ms.

With the exact APK as host, the Android Now Playing overflow created an empty room. A browser guest joined through an Android-generated invite, queued “Invincible”, and followed Play and Pause from the phone. At the first paused checkpoint, Android reported 9,514 ms and the browser room projected 9,719 ms. When the host enabled shared controls, the browser guest advanced the queue and sought to 35 seconds. Both players reported 35,000 ms while paused. During a six-second airplane-mode interruption, the phone displayed Reconnecting and its media session stayed Playing. It returned to Connected after network service resumed, and host moderation removed the browser guest. End Jam succeeded and restored the previous solo track paused at 23,042 ms. Android’s event log had no Musii crash or ANR during the exact-build runs.

The preliminary APK showed “Departure could not be confirmed” once after a network interruption and a lock/unlock cycle. The offline-leave option restored the solo session. The exact-build run confirmed normal departure after a radio interruption. The full lock/unlock and departure sequence remains unverified on that build.

The deployed browser’s real YouTube iframe reported Playing for the same fixture. One post-start sample put the iframe at 56,463 ms against a projected room position of 58,506 ms, a 2,043 ms lag. That compares browser video time with the room clock. The headless run measured player telemetry, with acoustic synchronization outside its scope.

## Verification and stress results

| Environment | Workload | Observed result |
| --- | --- | --- |
| Flutter 3.47.2 / Dart 3.13.2 | Static analysis and full Flutter suite | No analyzer issues. All 410 tests passed, including Dart Jam transport, sheet layout, and playback restoration fixtures. |
| Node 22.23.1 / local Worker | Type checks and existing Worker tests | Both TypeScript checks and all 13 tests passed. Coverage includes single-use invites, seat and role enforcement, reconnect and replacement, restart persistence, and simulated and fake-iframe player adapters. |
| Local Wrangler / Chromium | Existing Playwright matrix | Both tests passed, including scheduled transport, buffering, reconnect, removal, and injected iframe autoplay and embed errors. |
| Local Wrangler / five independent Chromium contexts | Five simultaneous enqueues, then five cycles of track selection, buffering, drop, pause, reconnect, and seek | All five tabs agreed on the five queue entries in 89 ms. The 68-second run finished with all four guests receiving the host-end message and zero browser page errors. Across 25 paused post-seek samples, the simulated positions matched the projected room position. |
| Local Miniflare / five WebSockets | 160 interleaved enqueues, 32 guest reconnects across eight rounds, sixth join, host end | 50 enqueues accepted and 110 returned `QUEUE_FULL`. All five clients converged on the same ordered queue. The largest snapshot observed was 5,013 bytes. The sixth join was rejected and all five sockets received the terminal event. |
| Local Miniflare / shared playback | 100 immediate selections by an authorized guest | All 100 acknowledged in 92 ms. The peer saw one new selection, the final track, at 995 ms from the start of the burst. |
| Local Miniflare / disconnect | Abrupt guest socket close with the host kept alive | The guest’s seat cleared after 59,998 ms from the first disconnected-roster observation. The expired membership’s next socket-ticket request returned 401. |
| Local Miniflare / metadata budget | 50 valid, long Unicode tracks | 13 accepted and 37 returned `QUEUE_FULL`. See JAM-07. |

The burst timings measure acknowledgements and snapshot convergence on one machine. Production throughput, decoder timing, and cross-device audio latency remain unmeasured.

## Reproduction setup

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
cd services/jam
npm ci
npm run check
npm test
npx playwright install chromium
npm run test:browser
```

The extra concurrent probes were run with temporary harnesses against the main-branch source. To repeat the queue stress workload, use the Miniflare setup in `test/worker.test.ts`, attach one host and four guests, and send 32 enqueue messages from each socket with distinct command IDs per member. Keep the track metadata short, compare the final entry ID order across all sockets, then close the four guest sockets and reconnect each one eight times. For the track burst, enable guest controls, select a long fixture, and send 100 `playTrack` commands within one publication window using the same observed playback revision. Record individual acknowledgements and the distinct current tracks visible to a second participant.

[Worker fixtures](../services/jam/test/worker.test.ts) · [Browser fixtures](../services/jam/browser-test/room.spec.ts) · [Android transport fixture](../test/integration/jam_transport_test.dart) · [Android sheet fixtures](../test/widget/jam_sheet_test.dart)
