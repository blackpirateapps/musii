# Playlist imports

Open **Library → Playlists → + → Import Playlist**. Choose a file, paste a link to an owned Spotify playlist, or connect Spotify and select owned playlists. Preview each selection, choose **Find Matches**, review the results, then confirm the save. A batch creates independent drafts. Open each draft to choose its settings, start it, and review its result.

## Supported files

Use the Android document picker. Each UTF-8 file may contain up to 100 playlists and 5,000 entries with a 4 MiB limit.

- **Spotify JSON.** Extract the `Playlist*.json` files from the Spotify Account Data download and select one. Musii accepts the playlist export's `playlists` list and each playlist's `name` and `items`. Music entries use `trackName`, `artistName`, `albumName` and optional `trackUri`. Episodes and removed entries remain identifiable as unavailable. A local track can be matched from its supplied song metadata. [Spotify Account Data documentation](https://support.spotify.com/in-en/article/understanding-your-data/)
- **CSV.** Use the header below. `title` is required for a song lookup. Recognized aliases include `track name`, `artist name`, `album name`, `duration seconds`, and `playlist name`. With no header, columns are title, artist, album, duration in milliseconds and ISRC, in that order. The optional playlist column groups rows into separately selectable playlists. Use CSV double quotes for fields containing commas, quotes or line breaks.
- **M3U or M3U8.** Use `#EXTINF:seconds,Artist - Title` or `#EXTINF:seconds,Title` followed by the entry location. Musii uses the label and duration as metadata. An entry without a label is kept for review. Stream manifests and ZIP files are unsupported.

```csv
title,artist,album,duration_ms,isrc,playlist
"Fictional Song, Part II",Example Artist,Example Album,204000,,Road Trip
```

The parser uses the bytes selected in Android's Storage Access Framework, without blanket storage permission. Raw files and entry locations stay off the network. Only the necessary title and artist query is sent to the destination catalog when a song lookup needs it.

## Spotify configuration

Register this exact redirect URI in the Spotify Developer Dashboard.

```text
http://127.0.0.1:43827/spotify/callback
```

Set `SPOTIFY_CLIENT_ID` to the approved app's public Client ID and `SPOTIFY_PLAYLIST_IMPORT_APPROVED` to `true` as GitHub Actions repository variables for the APK workflows. For another authorized build environment, pass the same names as Dart defines. Builds without both values keep file import available. A Personal tier app remains subject to its allowlist and quota. Public distribution requires the applicable Business tier and integration approval. [Access tiers](https://developer.spotify.com/personal/documentation/web-api/concepts/access-tiers) · [Developer Policy](https://developer.spotify.com/business/documentation/policy)

The app launches Authorization Code with PKCE in the system browser. It listens on the device's IPv4 loopback interface only, validates the host, callback path and one-time state, and closes the listener after success, cancellation or a three-minute timeout. When the browser says the callback was received, return to Musii. The app uses only `playlist-read-private`. The profile response supplies the user ID for comparisons with playlist ownership. Tokens remain in memory, and resuming an account-scoped import after process termination requires reconnecting the same Spotify account. The app follows the official `/v1/me/playlists` and `/v1/playlists/{id}/items` routes with bounded pagination. It validates supported Spotify links locally, only transfers owned, noncollaborative playlists, and confirms the snapshot revision after the last page. Disconnect clears Spotify-scoped drafts and retained Spotify placeholders. Saved destination songs stay in Musii. [Redirect URI rules](https://developer.spotify.com/personal/documentation/web-api/concepts/redirect_uri) · [PKCE documentation](https://developer.spotify.com/personal/documentation/web-api/concepts/authorization-code-pkce-flow) · [Playlist items](https://developer.spotify.com/personal/documentation/web-api/reference/get-playlists-items) · [December 2026 changes](https://developer.spotify.com/business/documentation/web-api/references/changes/december-2026)

## Matching and recovery

- **YouTube Music** searches the existing song catalog. The importer excludes known unavailable rows and video types other than catalog audio tracks. **Prefer Google Drive** uses a strong match from the active account's indexed library first, then falls back to YouTube Music. **Best available match** compares both catalogs.
- Automatic matching requires normalized title and artist agreement and compatible recording versions. It requires durations within 2%, bounded to 3–5 seconds, or a verified recording identifier on both sides without conflicting evidence. The current destination catalogs generally omit ISRC, so missing duration typically leads to review. An alternative within eight ranking points can force review. Equivalent, equally strong Drive and YouTube Music results can favor YouTube Music. Distinct versions do not collapse. Scoring is deterministic and local.
- Keep automatic suggestions, confirm a replacement, or explicitly omit an occurrence in Review Match. A provider failure pauses with the completed progress intact. Retry starts with the failed and unchecked entries. Run in Background continues within the running app. A process restart pauses work at the last committed checkpoint. Discarding an uncommitted import removes its draft and creates no playlist.
- Original occurrence order and repeats are kept by default. Without order preservation the importer sorts by normalized album, artist and title, then by original position. Deduplication keeps the first confirmed canonical match inside this playlist. Unavailable entries have their own identities and positions. The playlist detail can search for replacements, retry unresolved entries, or remove an unavailable entry. Playback uses only currently eligible canonical tracks.
- Local save registers canonical catalog tracks and commits playlist visibility, ordering, placeholders and job outcome in one Drift transaction. A prior import of the same source opens the existing destination unless the user explicitly chooses a copy.
- For a YouTube Music link, all retained entries must be distinct YouTube Music songs. If a playlist contains Drive tracks, retained unavailable entries or repeated videos, keep the complete result by saving locally. Musii creates a private remote playlist with the first 50 songs through the existing client, records the returned ID, adds the remainder in order, and verifies the remote order before committing the link. It records each pending write before sending it. An unknown creation outcome is never retried automatically. An ambiguous add resumes only when a read verifies that the intended occurrence exists at the expected position. If verification remains inconclusive, check YouTube Music or save a local copy. The earlier remote result is left in the account.

## Drift v20

The migration adds `playlist_import_jobs`, `playlist_import_entries`, and `playlist_unavailable_entries`. It keeps existing track and playlist tables. Job entries use the job ID and source ordinal as a compound key and are removed on successful commit or draft deletion. Provenance references the destination with `ON DELETE SET NULL`. Deleting a playlist cascades only its unavailable rows, and leaves canonical tracks and other playlists intact. Unavailable rows share the numeric order space of the canonical membership table, keeping their slots during removal, append and reorder. Repairs move the same occurrence ID into the canonical membership at its existing slot. Drive scans turn removed original imported Drive occurrences into unavailable entries. Startup prunes uncommitted drafts and deleted-destination history after 30 days when there is no pending remote write.

See the [verification guide](testing.md#playlist-import) for automated checks and the Android smoke test.
