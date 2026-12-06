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
4. In GitHub Actions, run **Build Musii Android APK** on the feature branch and supply that HTTPS origin in the **Optional HTTPS Jam Worker URL for this APK build** input. To use the same origin by default for future builds, set the Actions repository variable `MUSII_JAM_BASE_URL`. A build with an empty URL hides Jam. Download the APK for the device's ABI from `musii-release-apks`.

Wrangler creates the `ROOMS` binding and SQLite migration on first deploy and uploads the Vite build as Workers Static Assets. The rate limiting bindings come from the same configuration. The host, guest, and invite credentials are generated on demand. Deployment credentials stay in Wrangler's local account session.

Workers Free allows 100,000 Worker requests per day. SQLite-backed Durable Objects have a separate allowance of 100,000 requests, 13,000 GB-s, 5 million row reads, and 100,000 row writes per day, plus 5 GB of stored data. Cloudflare counts 20 incoming WebSocket messages as one Durable Object request for billing. The hibernating sockets let idle rooms release compute time. The service applies approximate per-IP limits of 5 creates and 15 joins per minute per Cloudflare location. Free-plan operations fail when the applicable quota is reached. [Workers limits](https://developers.cloudflare.com/workers/platform/limits/) · [Durable Objects pricing](https://developers.cloudflare.com/durable-objects/platform/pricing/) · [Rate limiting binding](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/)

Each member can request 10 socket tickets and send 60 ordinary playback or queue commands per rolling minute. Valid commands count even when rejected, such as adding to a full queue. Authorized `next` and `playTrack` commands are exempt.

The queue accepts up to 50 entries. Longer titles and artist names can reach the serialized size limit sooner. The Worker reserves 2,000 bytes of each 8 KiB room snapshot for changes in playback and membership. `QUEUE_FULL` signals the 50-entry cap and `QUEUE_METADATA_LIMIT` signals the serialized size cap.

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

The browser starts with **Simulated player** selected. Load and buffer delay affect only that tab. **Drop connection** and **Reconnect** exercise the real WebSocket. Switch to **YouTube player** for an audible test, keep the tab foregrounded, and use **Enable playback** if autoplay is blocked. For the audible test, start with DEAF KEV’s “Invincible” (`J2X5mJ3HDYE`), which played in the local Chromium harness. The alternatives `djV11Xbc914` and `dQw4w9WgXcQ` both returned YouTube embed error 150 in that environment and can still be used in simulated mode. **Resync** restores the room position after using the iframe's controls. The diagnostics include timing and track IDs without invite or membership credentials. Record each tested role, mode, track ID, APK version, and observed drift separately. [YouTube IFrame Player API](https://developers.google.com/youtube/iframe_api_reference)

## Diagnose a room

- **Invite expired or room full**. Any participant can share an invite when there is a free seat. Copying reuses that member's valid link. **New invite** replaces it. Each invite can be used once and expires after 30 minutes. Removing a guest expires outstanding links. A dropped or never-connected guest has up to 60 seconds to reconnect. A dropped host has the same grace period before the room ends.
- **Creation or joining could not be confirmed**. Wait for the initial connection window to expire before asking for a replacement invite. A link preview and a request to `/join` do not redeem the invite.
- **Local track unavailable**. Try the other fixture or ask the host to skip. Check the actual local player state, buffering, autoplay, and the difference between measured and queued duration.
- **Browser capture looks healthy but App Links open in the browser**. Check the exact APK signer, manifest hostname, website association output, and Android verification state.
- **Room works locally but not after deployment**. Confirm the URL in the APK build, the Worker route and Durable Object migration in Workers & Pages, and Free usage for the relevant operation.

The browser uses YouTube's visible player and retains its standard controls. Musii Android uses the existing on-device YouTube Music resolver. Review the resolver and [YouTube developer policies](https://developers.google.com/youtube/terms/developer-policies-guide) before enabling public builds.
