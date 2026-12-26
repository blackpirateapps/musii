# Musii Jam

Musii Jam supports up to five participants across Android and the browser, including the host. Each client plays the same public, on-demand YouTube video locally. Any member can enqueue tracks and invite others while space is available. The host can enable **Let guests control playback** to share transport, direct song selection, and queue editing. Only the host can remove guests.

Ordinary playback leaves offsets below five seconds alone. A track change or explicit seek brings listeners to the room position. The browser shows elapsed and total time and lets participants with playback controls drag the seekbar to seek for the room. Rapid Next and catalog selections update the requester immediately and other listeners switch to the final track after 900 ms without another change. Playing a queued occurrence immediately broadcasts the new current song and removes only that occurrence. **Previous** walks room history and places the displaced song at the front of Up next when the queue has space. The Worker stores room state in a SQLite-backed Durable Object and serves the browser harness from the same origin.

The optional `canGoPrevious` snapshot field announces support for `previous`, `playNow`, `playNext`, `removeEntry`, and `moveEntry` on `musii-jam.v1`. Queue commands refer to entry IDs, and a move also carries a neighbor ID and a before or after placement. Existing clients and stored rooms are compatible. Roll out the Worker before the Android release to enable the new controls immediately. Previous becomes available after a room records a track change.

## Deploy on Cloudflare Workers Free

1. Sign in to a Cloudflare account on **Workers Free**. Under **Workers & Pages**, register the account's `workers.dev` subdomain if prompted. Node 22.12 or newer is required. [Cloudflare CLI setup](https://developers.cloudflare.com/workers/get-started/guide/) · [workers.dev configuration](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/)
2. From the Musii checkout, install the locked dependencies and deploy as the account owner.

   ```sh
   cd services/jam
   npm ci
   npx wrangler login
   npm run deploy
   ```

3. Copy the HTTPS origin Wrangler prints, which has the form `https://musii.<your-subdomain>.workers.dev`. Open that origin to create a simulated room. Open its invite in an independently opened browser tab to join. The browser uses `/join#room=…&invite=…` for confirmation and `wss://` on the deployed origin.
4. In GitHub Actions, run **Build Musii Android APK** for the branch that contains the desired commit and supply that HTTPS origin in the **Optional HTTPS Jam Worker URL for this APK build** input. To use the same origin by default for future builds, set the Actions repository variable `MUSII_JAM_BASE_URL`. A build with an empty URL hides Jam. Download the APK for the device's ABI from `musii-release-apks`.

Wrangler creates the `ROOMS` binding and SQLite migration on first deploy and uploads the Vite build as Workers Static Assets. The rate limiting bindings come from the same configuration. The host, guest, and invite credentials are generated on demand. Deployment credentials stay in Wrangler's local account session.

Workers Free allows 100,000 Worker requests per day. SQLite-backed Durable Objects have a separate allowance of 100,000 requests, 13,000 GB-s, 5 million row reads, and 100,000 row writes per day, plus 5 GB of stored data. Cloudflare counts 20 incoming WebSocket messages as one Durable Object request for billing. The hibernating sockets let idle rooms release compute time. The service applies approximate per-IP limits of 5 creates and 15 joins per minute per Cloudflare location. Free-plan operations fail when the applicable quota is reached. [Workers limits](https://developers.cloudflare.com/workers/platform/limits/) · [Durable Objects pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/) · [Rate limiting binding](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/)

Each member can request 10 socket tickets and send 60 ordinary playback or queue commands per rolling minute. Valid commands count even when rejected, such as adding to a full queue. Authorized `next` and `playTrack` commands are exempt.

Updated clients advertise `largeQueue: true` on their socket tickets. They can start a collection with its first song and send the rest with `appendCollection`. The Worker preserves the order and acknowledges each batch. Clear Up Next cancels pending imports. Expanded rooms hold up to 200 upcoming entries. Older clients receive a preview containing up to 50 entries within the legacy snapshot size. Rooms using the legacy queue retain the 50-entry and metadata size limits until an updated client submits a collection.

## Song Turn

In Now Playing → Jam, the host opens **Song Turn** beside Participants. If guest playback control is off, **Turn on** applies the existing room setting and opens **Give a turn** after confirmation. The host can give the turn to a connected, compatible guest, replace the current assignment, or end it. The holder sees **You’re up!** once for each assignment. They can **Choose a song**, **Pass my turn** to another compatible participant (including the host), or tap **Not now** and return to the reminder above Queue. Android uses local listening history and YouTube Music search and checks the selected song with its local stream resolver. The browser offers **Search test songs** and a tab’s own recently played tracks in both player modes.

A pick moves the first matching upcoming YouTube video to the front or adds a new occurrence there. The current song keeps playing or stays paused. A scheduled advance can follow the new head when clients still have time to receive it. The Worker rejects a change in the final 250 ms of a conflicting scheduled transition or during a coalesced track switch, leaving the turn available to retry. Turning off guest playback control clears the turn with the settings change. Reconnecting within the existing membership grace period preserves it. Leaving, removal, expiry, and room teardown clear the affected assignment.

The existing `musii-jam.v1` ticket request accepts optional `{"songTurn":true}`. The Worker uses the capability of the current authenticated socket. Compatible snapshots advertise nullable `songTurn`, a `songTurnRevision`, per-member eligibility, and per-entry `addedBy` and `pickedBy` credits. The legacy snapshot stays within its original budget, and compatible Android clients accept snapshots up to 32 KiB. Client command and chat frame limits stay at 8 KiB. `giveTurn`, `endTurn`, `passTurn`, and `pickTurn` use the normal command ID and carry the expected assignment ID. An empty-slot give carries a null assignment ID and the expected Song Turn revision, so it cannot reuse a slot that has since changed. Credits come from the authenticated member at commit time. The existing Durable Object transaction stores the queue, attribution, turn, and deduplicated result together. No SQLite schema change, new binding, or Wrangler migration is required.

## Room chat

Both host and guests can chat as soon as they have a valid room connection, including with an empty queue. The optional `chat` capability in the initial snapshot lets Android and web subscribe on the existing `musii-jam.v1` socket, even with chat closed. Older clients continue to use the room without subscribing. Updated clients show **Chat unavailable** on an older Worker. Roll out the Worker and its bundled browser client before distributing the updated Android build.

Application replay is available for **15 minutes from server acceptance**, while the room and membership are valid. The room keeps a monotonic sequence and a short SQLite buffer. It batches deletion beginning 30 seconds after the oldest row expires, targeting deletion within 60 seconds under normal operation. Replays exclude expired rows, even if cleanup runs late. Room teardown removes both the buffer and its sequence. Cloudflare’s SQLite point-in-time recovery operates separately from application replay. The existing `ROOMS` binding and `v1` SQLite Durable Object migration support the lazily created `chat_messages` table and chat metadata, so deploying chat requires no new bindings, secrets, or Wrangler migration. [Cloudflare SQLite storage and recovery](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/)

Chat accepts trimmed plain text with normalized line endings, up to 500 Unicode code points and 2 KiB of UTF-8, within the socket’s 8 KiB frame limit. The server allows 5 accepted sends per member per rolling 10 seconds and up to 300 unexpired messages per room. `CHAT_RATE_LIMIT` and `CHAT_BUFFER_FULL` report when a rejected send can be retried. Invalid chat requests use the member's existing ordinary socket request budget. Exact retries with the same ID and normalized body reuse the original sequence. When delivery is uncertain, both clients permit an explicit same-ID retry for 60 seconds from the first attempt and reconcile pending messages on replay.

Chat shares the room’s existing Free allowances and alarm. Each accepted message inserts one row and updates the sequence and cleanup metadata. Lookups, replay, and cleanup count toward SQLite usage, and alarm scheduling can add writes. The cap bounds the size of each room’s queries and storage. Watch row reads, writes, and alarm usage in the Cloudflare dashboard. [Durable Objects pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/)

## Verify Android App Links

Use the certificate on the **exact APK** installed for testing. Debug fallback builds can be signed by a different key from the release APK.

```sh
apksigner verify --print-certs /path/to/app-arm64-v8a-release.apk
```

The Worker associates `jam.blackpiratex.com` with the official Musii release signer by default. For a custom hostname or signing key, format the signer certificate SHA-256 digest as 32 colon-separated hex byte pairs. From `services/jam`, set the fingerprint on the already deployed Worker and paste it when prompted.

```sh
npx wrangler secret put ANDROID_CERT_SHA256
```

For multiple valid signing certificates, supply a comma-separated list. `ANDROID_PACKAGE` defaults to `com.blackpirateapps.musii`. The Worker serves `/.well-known/assetlinks.json` over HTTPS, and the APK's manifest uses the hostname from its build-time Jam URL. Verify both values against the installed APK.

```sh
curl -fsS https://musii.<your-subdomain>.workers.dev/.well-known/assetlinks.json
adb shell pm verify-app-links --re-verify com.blackpirateapps.musii
adb shell pm get-app-links com.blackpirateapps.musii
```

After the hostname reports `verified`, tap an invite and confirm Musii opens the Join sheet. **Paste invite link** under Home → YouTube Music → Join a Jam works while the association is being set up. [Android website associations](https://developer.android.com/training/app-links/configure-assetlinks) · [Android verification](https://developer.android.com/training/app-links/verify-applinks)

## Develop and test locally

```sh
cd services/jam
npm ci
npm run check
npm test
npx playwright install chromium
npm run test:browser
npm run dev -- --ip 127.0.0.1
```

Use `http://127.0.0.1:8787` in the browser so desktop and Android debug invites use the same origin. For an attached device, `adb reverse tcp:8787 tcp:8787` connects the Android device to Wrangler on your computer. A Flutter debug run can pass `--dart-define=MUSII_JAM_BASE_URL=http://127.0.0.1:8787` and use paste to join. Build release test APKs through GitHub Actions.

To exercise both roles on a phone and laptop, create a room on the phone from a YouTube track's Now Playing overflow, then join in the browser. Leave and create a fresh room in the browser to test the phone as guest. Verify the phone catches up after returning from lock screen and after a brief network loss. Use two independently opened browser tabs for browser-only testing.

### Chat smoke tests

Use the local Wrangler origin or the deployed HTTPS origin for both participants. Keep **Simulated player** selected for browser tests. **Diagnostics → Drop connection** closes the browser socket and pauses automatic reconnect. **Reconnect** requests a fresh ticket.

1. Create a room in one browser session and join from a separate tab opened independently or a second browser profile. Open Chat in both and send in both directions. Close Chat in the guest tab, drop its connection, send from the host, then reconnect the guest within 60 seconds. Open Chat and check that each message appears once and in order, with an unread dot before opening and no dot after viewing the latest message. Check that an unsent draft survives the reconnect. Copied diagnostics give sync state, last applied sequence, replay count, and the last typed error alongside the playback timings.
2. Use one Android phone and one browser. Create on Android from a YouTube track’s Now Playing → Jam flow and join in the browser. Send in both directions with guest playback controls disabled. Drop the browser connection, send from Android, and reconnect within 60 seconds. Confirm the browser catches up in order without duplicates. Briefly disconnect Android from its network and verify the same catch-up in the other direction. Repeat with chat closed to check the unread dots. End the room, create a fresh one in the browser, and repeat with Android as guest. The local debug URL can be passed through `adb reverse` as described above. For a deployed run use a GitHub Actions APK built against the deployed origin.

### Song Turn smoke tests

1. Start Wrangler as above. In browser A, create a room and use **Copy invite**. In an independent browser session B, open the link, enter a name, and select **Join room**. Keep **Simulated player** selected. In A, open **Song Turn**, choose **Cancel**, and verify the switch is still off. Reopen and choose **Turn on**, then select B in **Give a turn**.
2. In B, dismiss **You’re up!** with **Not now**. Check **Your turn to pick** in B and the headphones badge on B in both sessions. In B, open **Diagnostics**, choose **Drop connection**, then **Reconnect** within 60 seconds. Confirm the popup stays dismissed. Choose **Pass my turn** and select A. Confirm only A has the new prompt and the queue matches across both sessions.
3. With a third session available, share a fresh invite from either member and join as C. Use **Pass my turn** in A to forward the turn to C. Before picking, use **Add to queue** with different fixtures in A and B and start a track. In C, choose **Choose a song** and select a recently played track or use **Search test songs** to select a fixture already up next. Check the current track keeps playing, the chosen occurrence moves to the head, its **Added by** stays intact, and **Picked by** names C whenever the original adder differs. Check that only C gets the pick confirmation and every client clears the badge.
4. Give another turn, open the picker, and turn off **Let guests control playback** from A. Check that the picker, reminder, and badge disappear. Re-enable with the switch and verify no assignment returns. Test **Give to someone else** and **End turn** from the host menu, including canceling the confirmation.
5. Repeat with a phone and the browser, first with Android as host and then as guest. On Android check **Recently played**, **Search YouTube Music**, keyboard and platform back, reopening Jam after **Not now**, and TalkBack on participants and queue credits. Switch the browser to **YouTube player** and use the audible playback check below. The test fixture picker uses the same live room commands in either browser mode.

Run the automated three-session flow and capture its browser screens with `npm run test:browser -- --grep 'Song Turn'`. Playwright writes the chooser, popup, reminder, picker, and pick confirmation images under `test-results`.

### Separate YouTube playback smoke test

Switch to **YouTube player** for an audible test, keep the tab foregrounded, and use **Enable playback** if autoplay is blocked. Start with DEAF KEV’s “Invincible” (`J2X5mJ3HDYE`), which played in the local Chromium harness. The alternatives `djV11Xbc914` and `dQw4w9WgXcQ` both returned YouTube embed error 150 in that environment and can still be used in simulated mode. **Resync** restores the room position after using the iframe's controls. Record each tested role, mode, track ID, APK version, and observed drift separately. [YouTube IFrame Player API](https://developers.google.com/youtube/iframe_api_reference)

## Diagnose a room

- **Invite expired or room full**. Any participant can share an invite when there is a free seat. Copying reuses that member's valid link. **New invite** replaces it. Each invite can be used once and expires after 30 minutes. Removing a guest expires outstanding links. A dropped or never-connected guest has up to 60 seconds to reconnect. A dropped host has the same grace period before the room ends.
- **Creation or joining could not be confirmed**. Wait for the initial connection window to expire before asking for a replacement invite. A link preview and a request to `/join` do not redeem the invite.
- **Local track unavailable**. Try the other fixture or ask the host to skip. Check the actual local player state, buffering, autoplay, and the difference between measured and queued duration.
- **Browser capture looks healthy but App Links open in the browser**. Check the exact APK signer, manifest hostname, website association output, and Android verification state.
- **Room works locally but not after deployment**. Confirm the URL in the APK build, the Worker route and Durable Object migration in Workers & Pages, and Free usage for the relevant operation.

The browser uses YouTube's visible player and retains its standard controls. Musii Android uses the existing on-device YouTube Music resolver. Review the resolver and [YouTube developer policies](https://developers.google.com/youtube/terms/developer-policies-guide) before enabling public builds.
