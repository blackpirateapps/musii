# Musii Jam

Musii Jam supports up to five participants across Android and the browser, including the host. Each client plays the same public, on-demand YouTube video locally. Any member can enqueue tracks and share invites. The host can enable **Let guests control playback** to share transport, direct song selection, and queue editing. Only the host can remove guests.

Ordinary playback leaves offsets below five seconds alone. A track change or explicit seek brings listeners to the room position. The browser shows elapsed and total time and lets participants with playback controls drag the seekbar to seek for the room. Rapid Next and catalog selections update the requester immediately and other listeners switch to the final track after 900 ms without another change. Playing a queued occurrence immediately broadcasts the new current song and removes only that occurrence. **Previous** walks room history and places the displaced song at the front of Up next when the queue has space. The Worker stores room state in a SQLite-backed Durable Object and serves the browser harness from the same origin.

The optional `canGoPrevious` snapshot field announces support for `previous`, `playNow`, `playNext`, `removeEntry`, and `moveEntry` on `musii-jam.v1`. Queue commands refer to entry IDs, and a move also carries a neighbor ID and a before or after placement. Existing clients and stored rooms are compatible. Roll out the Worker before the Android release to enable the new controls immediately. Previous becomes available after a room records a track change.

## Deploy on Cloudflare Workers Free

The checked-in Wrangler config targets Musii production. If you are deploying a separate instance, use your own Worker name, domain, D1 database, and private R2 bucket. See [Permanent Musii profiles](#permanent-musii-profiles) for the required bindings.

1. Sign in to a Cloudflare account on **Workers Free**. Under **Workers & Pages**, register the account's `workers.dev` subdomain if prompted. Node 22.12 or newer is required. [Cloudflare CLI setup](https://developers.cloudflare.com/workers/get-started/guide/) · [workers.dev configuration](https://developers.cloudflare.com/workers/configuration/routing/workers-dev/)
2. From the Musii checkout, install the locked dependencies and deploy as the account owner.

   ```sh
   cd services/jam
   npm ci
   npx wrangler login
   npm run deploy
   ```

3. Copy the HTTPS origin Wrangler prints, which has the form `https://musii.<your-subdomain>.workers.dev`. Open that origin to create a simulated room. Open its invite in an independent browser tab and choose **Join the Jam** → **Continue in browser**. Invites use `/join#room=…&invite=…`, and browser rooms use `wss://` on the deployed origin.
4. In GitHub Actions, run **Build Musii Android APK** for the branch that contains the desired commit and supply that HTTPS origin in the **Optional HTTPS Jam Worker URL for this APK build** input. To use the same origin by default for future builds, set the Actions repository variable `MUSII_JAM_BASE_URL`. A build with an empty URL hides Jam. Download the APK for the device's ABI from `musii-release-apks`.

Wrangler creates the `ROOMS` binding and SQLite migration on first deploy and uploads the Vite build as Workers Static Assets. The rate limiting bindings come from the same configuration. The host, guest, and invite credentials are generated on demand. Deployment credentials stay in Wrangler's local account session.

Workers Free allows 100,000 Worker requests per day. SQLite-backed Durable Objects have a separate allowance of 100,000 requests, 13,000 GB-s, 5 million row reads, and 100,000 row writes per day, plus 5 GB of stored data. Cloudflare counts 20 incoming WebSocket messages as one Durable Object request for billing. The hibernating sockets let idle rooms release compute time. The service applies approximate per-IP limits of 5 creates and 15 joins per minute per Cloudflare location. Free-plan operations fail when the applicable quota is reached. [Workers limits](https://developers.cloudflare.com/workers/platform/limits/) · [Durable Objects pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/) · [Rate limiting binding](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/)

Each member can request 10 socket tickets and send 60 ordinary playback or queue commands per rolling minute. Valid commands count even when rejected, such as adding to a full queue. Authorized `next` and `playTrack` commands are exempt.

Updated clients advertise `largeQueue: true` on their socket tickets. They can start a collection with its first song and send the rest with `appendCollection`. The Worker preserves the order and acknowledges each batch. Clear Up Next cancels pending imports. Expanded rooms hold up to 200 upcoming entries. Older clients receive a preview containing up to 50 entries within the legacy snapshot size. Rooms using the legacy queue retain the 50-entry and metadata size limits until an updated client submits a collection.

## Invite links

When a browser opens an invitation, `/join` shows the Musii landing page with Android APKs and interactive Jam previews. After installing, guests can reopen or copy the original invite. **Join the Jam** → **Continue in browser** opens the browser join form. Visiting the landing page leaves room admission to the app or browser join form.

Temporary links from `/invite` or `/rotate-invite` belong to the member who issues them. Each works once within 30 minutes and requires an available seat. Copying reuses the current link. **New invite** replaces it. Removing a guest revokes outstanding temporary links.

An authenticated member can copy the room-wide link with `POST /api/v1/rooms/{roomId}/permanent-invite`. It admits multiple guests as seats become available, survives a host handoff, and expires when the room ends. Only the host can revoke and replace it with `POST /api/v1/rooms/{roomId}/reset-permanent-invite`. Reset affects future joins. A guest who has been removed can still rejoin with the permanent link until the host resets it. The snapshot's optional `permanentInviteVersion` field advertises support and lets clients refresh after a reset. Both types use the existing `/join` fragment and join endpoint. This feature uses the existing room storage and needs no new Worker bindings or migrations.

## Song Turn

In Now Playing → Jam, the host opens **Song Turn** beside Participants. If guest playback control is off, **Turn on** applies the existing room setting and opens **Give a turn** after confirmation. The host can give the turn to a connected, compatible guest, replace the current assignment, or end it. The holder sees **You’re up!** once for each assignment. They can **Choose a song**, **Pass my turn** to another compatible participant (including the host), or tap **Not now** and return to the reminder above Queue. Android uses local listening history and YouTube Music search and checks the selected song with its local stream resolver. The browser offers **Search test songs** and a tab’s own recently played tracks in both player modes.

A pick moves the first matching upcoming YouTube video to the front or adds a new occurrence there. The current song keeps playing or stays paused. A scheduled advance can follow the new head when clients still have time to receive it. The Worker rejects a change in the final 250 ms of a conflicting scheduled transition or during a coalesced track switch, leaving the turn available to retry. Turning off guest playback control clears the turn with the settings change. Reconnecting within the existing membership grace period preserves it. Leaving, removal, expiry, and room teardown clear the affected assignment.

The existing `musii-jam.v1` ticket request accepts optional `{"songTurn":true}`. The Worker uses the capability of the current authenticated socket. Compatible snapshots advertise nullable `songTurn`, a `songTurnRevision`, per-member eligibility, and per-entry `addedBy` and `pickedBy` credits. The legacy snapshot stays within its original budget, and compatible Android clients accept snapshots up to 32 KiB. Client command and chat frame limits stay at 8 KiB. `giveTurn`, `endTurn`, `passTurn`, and `pickTurn` use the normal command ID and carry the expected assignment ID. An empty-slot give carries a null assignment ID and the expected Song Turn revision, so it cannot reuse a slot that has since changed. Credits come from the authenticated member at commit time. The existing Durable Object transaction stores the queue, attribution, turn, and deduplicated result together. No SQLite schema change, new binding, or Wrangler migration is required.

## Room chat

Both host and guests can chat as soon as they have a valid room connection, including with an empty queue. The optional `chat` capability in the initial snapshot lets Android and web subscribe on the existing `musii-jam.v1` socket, even with chat closed. Older clients continue to use the room without subscribing. Updated clients show **Chat unavailable** on an older Worker. Roll out the Worker and its bundled browser client before distributing the updated Android build.

Application replay is available for **15 minutes from server acceptance**, while the room and membership are valid. The room keeps a monotonic sequence and a short SQLite buffer. It batches deletion beginning 30 seconds after the oldest row expires, targeting deletion within 60 seconds under normal operation. Replays exclude expired rows, even if cleanup runs late. Room teardown removes both the buffer and its sequence. Cloudflare’s SQLite point-in-time recovery operates separately from application replay. The existing `ROOMS` binding and `v1` SQLite Durable Object migration support the lazily created `chat_messages` table and chat metadata, so deploying chat requires no new bindings, secrets, or Wrangler migration. [Cloudflare SQLite storage and recovery](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/)

Chat accepts trimmed plain text with normalized line endings, up to 500 Unicode code points and 2 KiB of UTF-8, within the socket’s 8 KiB frame limit. The server allows 5 accepted sends per member per rolling 10 seconds and up to 300 unexpired messages per room. `CHAT_RATE_LIMIT` and `CHAT_BUFFER_FULL` report when a rejected send can be retried. Invalid chat requests use the member's existing ordinary socket request budget. Exact retries with the same ID and normalized body reuse the original sequence. When delivery is uncertain, both clients permit an explicit same-ID retry for 60 seconds from the first attempt and reconcile pending messages on replay.

Chat shares the room’s existing Free allowances and alarm. Each accepted message inserts one row and updates the sequence and cleanup metadata. Lookups, replay, and cleanup count toward SQLite usage, and alarm scheduling can add writes. The cap bounds the size of each room’s queries and storage. Watch row reads, writes, and alarm usage in the Cloudflare dashboard. [Durable Objects pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/)

Android and web can opt in to room activity with `activityAfter` on `chat_sync` when the Worker advertises `chatActivity`. The room records confirmed activity alongside its state, and chat replays it in order with messages for the same 15-minute window. Activity has a separate sequence and storage table, uses the shared cleanup alarm, and has no effect on message quotas, unread indicators, or previews.

## Share a Moment

Start a song and choose **Share Moment** from Room Chat’s **+** menu. Android also offers the action in Now Playing and from a lyric line’s context menu. Choose a timestamp or a segment, add an optional message, and share it to the room. Android can attach permitted synchronized or manually selected lyrics. Browser participants see these excerpts and can compose their own timestamps and segments. Manual segments span one to 30 seconds. A synchronized excerpt can span up to 60 seconds. The composer offers a start-only option when the interval exceeds the limit.

Room Chat messages carry a `song_moment` variant for sockets that negotiate `chatSongMoments`. Older chat clients see a short song-and-time message at the same sequence. The Worker adds the nullable `moment` column on the first accepted moment. The existing chat quota, replies, 15-minute replay window, and cleanup apply. There are no new Wrangler bindings. [Chat protocol and retention](#room-chat)

With `momentPlaybackOffsets`, **Jump to Moment** seeks an expected current occurrence after confirmation. **Play Now**, **Play Next**, and **Add to Queue** use the existing permission model. An accepted entry keeps its offset after the source message expires. The Worker uses the same authoritative playback anchors consumed by older followers. Launch the updated Worker and bundled browser before the new Android APK. Verify a prior APK in each room role during rollout. [Device and mixed-version procedure](../../docs/testing.md#jam-moment-checks)

## Temporary room photos

**Attach photo** opens the platform photo library or camera. Participants can preview one still image and add a caption before sending. The caption uses the same normalization and limits as regular chat. Photos retain their chat position, sender, and reply context. Tap a photo to view it full screen. The viewer supports zoom and closes when the photo expires or membership ends. Browser camera capture and HEIC/HEIF decoding depend on the device and browser. Android uses the system Photo Picker, the device camera, and native image decoding.

The Worker accepts JPEG, PNG, and WebP stills up to 2,000,000 bytes and 1,600 pixels on the longest side. Clients downsample and re-encode locally. The Worker checks the byte count and container structure, strips metadata, and checks a bounded decode before writing. Room guests can send photos with playback controls disabled. HTTPS and per-request room membership checks protect access to the private object. Recipients can retain copies through screenshots or other external methods.

### Protocol and storage

Android and web request `chatImages: true` on the existing `musii-jam.v1` socket ticket. The compatible snapshot advertises the capability when both the binding and feature flag are present. Text frames retain their existing shape. An image message adds `kind: "image"` and a `media` record with its ID, MIME type, dimensions, size, and expiry. Older clients receive **📷 Photo — update Musii to view** with the original sequence, ID, sender, and acceptance time. Replies carry the sender and a compact **Photo** label with the original expiry, without a media ID.

The HTTP routes below are relative to `/api/v1/rooms/{roomId}`. Each request uses the existing bearer credential and supplies the socket snapshot’s `clockEpoch` as `X-Jam-Instance`. This epoch identifies the room instance throughout host handoff. New rooms receive a fresh epoch.

| Method and path | Purpose |
| --- | --- |
| `POST /media` | Reserve by stable `clientId` and encoded `bytes`. Reusing the ID resumes a valid reservation or returns its accepted sequence. |
| `PUT /media/{id}` | Upload the binary image with its MIME type. |
| `POST /media/{id}/finalize` | Commit with optional `caption` and `replyTo` after the bytes are available. Returns the accepted sequence. |
| `GET /media/{id}` | Read an accepted, unexpired photo. Responses use `Cache-Control: private, no-store`. |
| `DELETE /media/{id}` or `DELETE /media` with `clientId` | Release a known pending reservation. The reservation deadline covers an interrupted request whose outcome is still unknown. |

SQLite stores reservations in `jam_media`, rate slots in `jam_media_rate`, and short-lived cancellation markers in `jam_media_cancelled`. The existing chat table gains a nullable `media` column on its first image. These changes initialize lazily and retain active chat history and the current Durable Object migration tags. R2 holds image bytes under `jam-media/{clockEpoch}/{mediaId}`. A conditional write protects retries after an uncertain R2 result. The final SQLite transaction records the accepted upload and chat message before broadcasting.

Reservations last five minutes. Published media expires 15 minutes after server acceptance. Replay and HTTP access enforce the timestamp independently of the alarm. The shared room alarm removes expired chat rows and claims up to eight R2 deletions per pass. Failed deletions start retrying after five seconds and back off up to one hour. Teardown revokes all media and retains the cleanup journal until its objects are deleted. A departing member’s pending uploads are revoked, while the remaining room can still read their accepted photos. Host handoff retains the same media. Android and web keep received bytes in memory and clear expired images and departing-room state.

### Enable and deploy photo sharing

The local config binds `musii-jam-media-local` with `JAM_CHAT_IMAGES=enabled` and uses Wrangler’s local emulator. For a persistent test Worker, use a separate Standard R2 bucket and separate Wrangler configuration. Automated tests use isolated local storage.

The production configuration enables photos and binds the private **R2 Standard** bucket `musii-jam-media-production`. It uses a one-day backup expiration rule for the `jam-media/` prefix. Keep the public development URL and custom domains disabled for this bucket. To set up an independent deployment, run these commands from `services/jam` with your own bucket name. [R2 bindings](https://developers.cloudflare.com/r2/api/workers/workers-api-usage/) · [R2 object lifecycle rules](https://developers.cloudflare.com/r2/buckets/object-lifecycles/)

```sh
npx wrangler r2 bucket create musii-jam-media-production --storage-class Standard
npx wrangler r2 bucket lifecycle add musii-jam-media-production jam-media-backstop jam-media/ --expire-days 1
npx wrangler r2 bucket lifecycle list musii-jam-media-production
```

Bind the bucket as `JAM_MEDIA_BUCKET` and set `JAM_CHAT_IMAGES` to `enabled` in `vars`. Bind the matching isolated bucket in each test environment where photos are enabled. Deploy the Worker and bundled browser first. Verify text chat with a previous APK before distributing the updated APK. Monitor storage size, R2 Class A/B operations, Worker CPU and errors on uploads, and Durable Object alarm retries. A `Jam media cleanup will retry` warning records the batch size for a failed R2 delete. The lifecycle rule backs up application cleanup and can run on a longer schedule. [Wrangler R2 commands](https://developers.cloudflare.com/workers/wrangler/commands/r2/)

| Optional environment variable | Default |
| --- | --- |
| `JAM_MEDIA_PER_MINUTE` | 5 new reservations per member per rolling minute |
| `JAM_MEDIA_ROOM_LIMIT` | 20 active or reserved attachments per room |
| `JAM_MEDIA_ROOM_BYTES` | 40,000,000 bytes reserved or active per room |
| `JAM_MEDIA_MEMBER_PENDING` | 2 pending reservations per member |

For rollback, set `JAM_CHAT_IMAGES=disabled` and keep the bucket binding on the cleanup-capable Worker while it drains the journal. Keep the lifecycle rule through a rollback to an earlier Worker so objects abandoned by that rollback still expire.

### Photo smoke tests

1. Open two sessions on the same local Worker. Start playback and open chat in both. Leave an unsent text draft, select a photo, add a caption, and send. Confirm the draft remains, the other participant receives the photo in order, and playback continues. Reply to the photo, then open it, zoom, pan, and dismiss.
2. Interrupt an upload and retry with the same photo. Cancel another upload. Check that each accepted photo appears once. Keep one photo open at expiry and verify the viewer closes. Remove a guest while viewing, and end a separate room with a pending upload.
3. On Android, repeat using the Photo Picker and camera, including a rotation-tagged photo, a transparent image, an HEIC image supported by that device, and camera cancellation. Check TalkBack, light and dark settings, large text, and the keyboard in landscape. Use the browser for the other seat and repeat with a previous APK.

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

1. Start Wrangler as above. In browser A, create a room and use **Copy invite**. In an independent browser session B, open the link and choose **Join the Jam** → **Continue in browser**. Enter a name and select **Join room**. Keep **Simulated player** selected. In A, open **Song Turn**, choose **Cancel**, and verify the switch is still off. Reopen and choose **Turn on**, then select B in **Give a turn**.
2. In B, dismiss **You’re up!** with **Not now**. Check **Your turn to pick** in B and the headphones badge on B in both sessions. In B, open **Diagnostics**, choose **Drop connection**, then **Reconnect** within 60 seconds. Confirm the popup stays dismissed. Choose **Pass my turn** and select A. Confirm only A has the new prompt and the queue matches across both sessions.
3. With a third session available, share a fresh invite from either member and join as C. Use **Pass my turn** in A to forward the turn to C. Before picking, use **Add to queue** with different fixtures in A and B and start a track. In C, choose **Choose a song** and select a recently played track or use **Search test songs** to select a fixture already up next. Check the current track keeps playing, the chosen occurrence moves to the head, its **Added by** stays intact, and **Picked by** names C whenever the original adder differs. Check that only C gets the pick confirmation and every client clears the badge.
4. Give another turn, open the picker, and turn off **Let guests control playback** from A. Check that the picker, reminder, and badge disappear. Re-enable with the switch and verify no assignment returns. Test **Give to someone else** and **End turn** from the host menu, including canceling the confirmation.
5. Repeat with a phone and the browser, first with Android as host and then as guest. On Android check **Recently played**, **Search YouTube Music**, keyboard and platform back, reopening Jam after **Not now**, and TalkBack on participants and queue credits. Switch the browser to **YouTube player** and use the audible playback check below. The test fixture picker uses the same live room commands in either browser mode.

Run the automated three-session flow and capture its browser screens with `npm run test:browser -- --grep 'Song Turn'`. Playwright writes the chooser, popup, reminder, picker, and pick confirmation images under `test-results`.

### Separate YouTube playback smoke test

Switch to **YouTube player** for an audible test, keep the tab foregrounded, and use **Enable playback** if autoplay is blocked. Start with DEAF KEV’s “Invincible” (`J2X5mJ3HDYE`), which played in the local Chromium harness. The alternatives `djV11Xbc914` and `dQw4w9WgXcQ` both returned YouTube embed error 150 in that environment and can still be used in simulated mode. **Resync** restores the room position after using the iframe's controls. Record each tested role, mode, track ID, APK version, and observed drift separately. [YouTube IFrame Player API](https://developers.google.com/youtube/iframe_api_reference)

## Diagnose a room

- **Invite expired or room full**. A used or expired temporary link requires a fresh invite. A permanent link works when a seat opens, as long as the room is active and the host has not reset the link. A dropped or never-connected guest has up to 60 seconds to reconnect. A dropped host has the same grace period before the room ends.
- **Creation or joining could not be confirmed**. Wait for the initial connection window to expire before asking for a replacement invite. A link preview and a request to `/join` do not redeem the invite.
- **Local track unavailable**. Try the other fixture or ask the host to skip. Check the actual local player state, buffering, autoplay, and the difference between measured and queued duration.
- **Browser capture looks healthy but App Links open in the browser**. Check the exact APK signer, manifest hostname, website association output, and Android verification state.
- **Room works locally but not after deployment**. Confirm the URL in the APK build, the Worker route and Durable Object migration in Workers & Pages, and Free usage for the relevant operation.

The browser uses YouTube's visible player and retains its standard controls. Musii Android uses the existing on-device YouTube Music resolver. Review the resolver and [YouTube developer policies](https://developers.google.com/youtube/terms/developer-policies-guide) before enabling public builds.

## Permanent Musii profiles

A profile is optional for music playback. Android and the browser provision an account after the first authenticated Jam admission. Android stores the account token, cached profile, and pending provisioning receipt in origin-scoped secure storage. The browser uses an HttpOnly, Secure, SameSite=Strict `__Host-` session cookie on HTTPS, with an HttpOnly provisioning cookie and same-origin mutation checks. The browser's tab storage retains its existing temporary Jam credentials and can remember an admitted room while provisioning is pending.

An account can set a password to sign in on another device. Passwordless access relies on an existing authenticated session. Musii has no password reset or unauthenticated recovery. Sessions can renew up to 180 days from an authenticated renewal. Changing a password revokes other account sessions and keeps the current session. Sign-out and deletion in the app use the existing Jam leave flow. A host's confirmed departure ends the room. Account deletion revokes every account session and clears public profile data. Existing chat and queue credits retain the display name recorded when they were written.

### Local development with profiles

The default Wrangler config targets the production Worker on jam.blackpiratex.com. Use the local config for development with emulated D1 and R2 resources and a separate Worker name.

```sh
cd services/jam
npm ci
npx wrangler d1 migrations apply ACCOUNT_DB --local --config wrangler.local.jsonc
npm run dev -- --config wrangler.local.jsonc --ip 127.0.0.1
```

Run `npm run check`, `npm test`, and `npm run test:browser`. The browser command runs the existing suite with the local profile flag disabled, then the profile suite with an isolated local database and bucket. To trigger the cleanup cron during local development, call `http://127.0.0.1:8787/cdn-cgi/local/scheduled`. Use the existing `adb reverse` procedure with a CI-built debug APK for Android device testing.

### Configure and stage on Cloudflare

1. Create a D1 database for Musii accounts and a private R2 bucket for avatars, or use an existing private bucket with the dedicated Musii prefix. Use separate resources for staging and production.
2. Add the bindings in your deployment config using the shapes in [wrangler.local.jsonc](wrangler.local.jsonc). Use the actual D1 database UUID for `ACCOUNT_DB` and the bucket name for `PROFILE_AVATARS`. Add `PROFILE_COMPUTE`, `PROFILE_LIMIT`, `PROFILE_AUTH_LIMIT`, and the five-minute cron. Migration `v2` creates a separate SQLite-backed `ProfileCompute` namespace. Keep the existing `ROOMS` namespace and its `v1` migration.
3. Apply [0001_profiles.sql](migrations/0001_profiles.sql) in staging with `npx wrangler d1 migrations apply ACCOUNT_DB --remote --config <staging-config>`. The avatar keys have the form `musii/profiles/avatars/<random>.png`. R2 displays the prefix as folders once the first object is uploaded. Keep public bucket access disabled. [R2 objects and prefixes](https://developers.cloudflare.com/r2/objects/)
4. Argon2id and PNG validation run through the private `ProfileCompute` Durable Object, which has a separate CPU budget on Workers Free. Build with `npm run build` and validate the config with `npx wrangler deploy --dry-run --config <staging-config>`. Enable staging by setting `MUSII_PROFILES=enabled`. Measure sign-in, password changes, and avatar uploads against the deployed runtime and check that cleanups run. The local harness exercises the same password implementation and D1/R2 calls. [Durable Object limits](https://developers.cloudflare.com/durable-objects/platform/limits/) · [OWASP password storage guidance](https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html)
5. Test the installed release APK and a browser together before enabling the bindings for production. Users should be able to enter existing rooms, send chat and playback commands, and restore membership. Verify a new APK against the legacy Worker too. Apply production bindings, migrations, and releases only after the production change is authorized.

To disable the feature, set `MUSII_PROFILES=disabled` or remove the variable. Keep D1, R2, `PROFILE_COMPUTE`, and the cleanup cron bound so pending cleanup can finish. After a Durable Object migration, the rollback target must include the same class lifecycle changes. Existing Jam admission and playback stay available. To re-enable profiles, restore the flag with the original resources. Roll back application code with profile data and the existing Durable Object namespace retained.

### Profile API

Profile routes live under `/api/v1/profiles`. Responses use structured `{code}` errors. Android uses `Authorization: Bearer <account-token>` for private profile requests. Browser account requests send `X-Musii-Profile: 1`; POST requests also require the browser's same-origin `Origin`. Account and Jam credentials serve separate endpoints.

| Route | Method | Contract |
| --- | --- | --- |
| `capabilities` | GET | Returns `musiiProfiles` when the feature flag and bindings are ready. |
| `prepare` | POST | Sets the browser's provisioning cookie before the first provisioning attempt. |
| `provision` | POST | Accepts `roomId`, temporary Jam `credential`, and a random Android `intent` or the browser's intent cookie. A committed receipt restores the same new session for up to two days. |
| `link` | POST | Associates a proved room membership with the authenticated account. Takes `roomId` and temporary Jam `credential`. |
| `sign-in`, `sign-out`, `renew` | POST | Signs in with username/password, revokes this session, or extends its expiration when due. |
| `me` | GET | Returns the authenticated profile. |
| `display-name`, `username` | POST | Saves a validated field. Use `profileRevision` to detect a stale edit. Username claims are case-insensitive and limited to one change per hour. |
| `username-availability` | POST | Checks a normalized username for an authenticated editor. The unique D1 constraint decides concurrent claims. |
| `password` | POST | Accepts a new password and the current password when one exists. Passwords use at least 15 characters and at most 1,024 UTF-8 bytes. |
| `avatar`, `remove-avatar` | POST | Uploads a 256 × 256 PNG up to 280 KiB, or clears the current object. `X-Musii-Avatar-Revision` protects against a stale write. |
| `avatars/<userId>/<avatarRevision>` | GET | Serves the current version to its authenticated owner or a valid room member. For room access, use `X-Musii-Room: <roomId>` and the Jam bearer. |
| `delete` | POST | Takes the confirmed username and, where configured, the account's current password. A short-lived receipt makes repeated deletion requests safe. |

A returning Android client can pass `X-Musii-Account` on create or join. The browser opts in with `X-Musii-Profile: 1`. The Worker resolves the display name from the authenticated account before admission. Updated clients opt in separately with `musiiProfiles: true` in their existing socket ticket. The Worker sends `musii_profiles` frames to opted-in sockets, carrying a revisioned public roster alongside the existing `musii-jam.v1` stream.

### Manual profile smoke test

- Start and join with a fresh client, then repeat with a saved Jam name. Try an expired invite and a full room. Open Settings during setup and after completion. Reopen the app and confirm the same username and default avatar.
- Change an avatar from the gallery and camera, cancel a crop, remove a saved photo, and retry an interrupted upload. Check gesture navigation, TalkBack, high text scaling, and both appearance themes on Android.
- Join from Android and a browser with different accounts. Open chat, start playback, and rename or change one avatar while the other participant edits the queue. Confirm current roster updates, original chat and queue attribution, and avatar restoration on reconnect.
- Set a password on an authenticated Android device and sign into a separate browser or phone. Change the password, then confirm the other account session needs sign-in again. Test both sign-out warning paths and delete a test account with the correct confirmation. Check that the music service connections remain available.
- Repeat room admission with an existing release and a Worker without the profile flag. Simulate unavailable account storage and verify that room admission, existing queue commands, and playback continue.
