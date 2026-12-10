# Musii Jam friends and Android invites

## Goal

After listening together in a Jam, two people can become friends and invite each other to future Jams with an Android notification. The feature is account-free. People create and join Jams using the same display-name and invite-link flow they use today.

## Permanent member identity

- Musii silently provisions a permanent member ID the first time an Android user creates or joins a Jam with this feature. It stores the ID and a private credential in secure local storage and reuses them on subsequent launches and in every Jam. The permanent ID has no expiry.
- A Jam still gives each participant a room-scoped `memberId` and credential for reconnecting, chat, playback, and other room actions. The server links the room membership to the permanent member ID when the app presents a valid identity credential. Leaving, removal, and room expiry end the seat while the permanent identity and friendships persist.
- The display name remains editable in the existing flow. Friend requests and friendships use permanent member IDs, so two people with the same display name can be told apart by selecting their respective rows in the participant list. A name change keeps the same friendships.
- Browser participants and older clients can still create and join Jams through the existing flow. **Add friend** is available on participants whose room membership is linked to a permanent identity.

## Profile pictures

A profile picture is optional and belongs to the permanent Jam member ID. The owner, their accepted friends, either side of a pending friend request, and members of the same active Jam can see it. The profile editor tells the owner who can see the picture before they save it.

### Android app

1. After the first Jam creates the member identity, open **Jam → Friends → My profile** and tap **Add photo** or **Change photo**. Launch the Android system photo picker for one image. The picker gives Musii access to the selected image. [Android Photo Picker](https://developer.android.com/training/data-storage/shared/photo-picker)
2. Let the user position a square crop with a circular preview. On **Save**, correct the orientation, resize to 256 × 256 pixels, and encode a JPEG of at most 128 KiB with the source metadata stripped. Send those bytes to the Jam Worker with the same private credential used for friend actions.
3. Show **Saving…**, then display the new photo once the server confirms it. If the upload fails, keep the current photo and offer **Retry** with the selected crop. **Remove photo** restores the display-name initials after the server confirms removal.

Show the picture in Participants, Friends, and friend requests. Use initials while the image loads, when it is missing, or when it cannot be fetched. Fetch picture references when those lists open or refresh, and keep a short-lived in-memory copy keyed by picture version within the current room or Friends view. A replaced or removed picture updates the next time the list refreshes.

### Jam Worker and storage

- **Upload.** `PUT /api/v1/profile/avatar` accepts JPEG bytes. The Worker authenticates the permanent member, rate-limits uploads per member, enforces the 128 KiB limit while reading, and verifies the actual format and 256 × 256 dimensions before processing the image. The authenticated credential determines whose photo changes.
- **Process and save.** Re-encode the upload once to a static WebP with the Cloudflare Images binding, verify the output, and strip metadata from the stored WebP. The binding lacks a metadata-stripping option, so enforce that on the output. Write the finished thumbnail to a private R2 bucket under a new object key, then publish its reference and version in the persistent member record. The original photo stays on the user's device. Transformation happens on upload, and reads serve the stored thumbnail. [Cloudflare Images binding](https://developers.cloudflare.com/images/optimization/binding/) · [Metadata handling](https://developers.cloudflare.com/images/optimization/features/#metadata) · [R2 Workers API](https://developers.cloudflare.com/r2/api/workers/workers-api-reference/)
- **Serve.** Friends and Requests return the current picture reference with each eligible row. The Jam participant list fetches picture references using the existing room-scoped member IDs and room credential. The Worker checks the current relationship or room membership on every image fetch and streams only the active thumbnail version from private storage. Keep image bytes out of room snapshots and image responses out of shared caches.
- **Replace or remove.** Publish a replacement only after its object is stored successfully. `DELETE /api/v1/profile/avatar` clears the active reference so previous links stop serving the image. Serialize or conditionally commit updates per member so retries and overlapping saves or removals leave one current version. Delete superseded objects after the profile change and retry failed cleanup.

## Add a friend

1. From the Jam participant list, open another eligible participant's row and tap **Add friend**.
2. Musii records a pending request and shows **Request sent** on that row. The recipient can open it in **Friends → Requests**. If they have enabled Android notifications, the request also appears as an Android notification.
3. The recipient can **Accept** or **Decline** after either person leaves the Jam. Acceptance creates one mutual friendship and adds each person to the other's Friends list. Declining clears the pending request.

**Friends** is accessible from the Android Jam entry point between sessions. Repeat taps and retries reuse the existing pending request. If the other person already sent a request, show the action to accept it. A person can send a request only to another eligible member of their current Jam.

## Ping a friend to join a Jam

1. A host or guest in an active Jam opens **Invite → Invite friends** and selects an accepted friend. Musii checks that the sender is still in the room, a seat is available, and the friend is eligible to join.
2. Musii records a pending invitation for that friend and, if Android notifications are enabled, sends **“Maya invited you to a Jam.”** The same invitation is available in **Friends → Invites**.
3. Tapping the notification or in-app invitation opens Musii's existing Join sheet. The recipient confirms before joining. The server verifies the recipient's identity and checks room status and capacity again when they join.

A pending invitation lasts up to 30 minutes, ends when the room ends, and is consumed after a successful join. A seat is claimed at join time. If a room has ended, is full, or the invite has expired, the Join sheet shows the reason. If the recipient is already in another Jam, the existing leave-before-join flow applies. Repeated sends while an invite is pending reuse the invitation and avoid duplicate notifications.

## Persistence and delivery

- The Jam backend stores permanent identities, friend requests, friendships, and targeted invitations independently of each room's lifetime. The server authorizes social actions using the private identity credential and verifies that both sides of an invite have an accepted friendship.
- Firebase Cloud Messaging delivers Android notifications to the device registered to the permanent identity. Musii updates the registration when the push token changes. Notification taps carry a request or invite reference, and the app loads its current status from the server. [Firebase Cloud Messaging for Flutter](https://firebase.google.com/docs/cloud-messaging/flutter/receive-messages)
- Android notification permission controls whether Musii can show system notifications. Friend requests and Jam invitations stay available in the app when notifications are disabled or delivery fails. Public copy-and-share links remain available alongside friend invitations.

## Acceptance criteria

- Two Android users create and join with display names and a shared link, without any account prompt. Their previous Jam names still prefill the name field.
- Two people using the same display name can select the intended participant, send a single request, and accept it after leaving the room. Restarting Musii, changing a display name, and joining a new Jam preserve the friendship.
- Either friend can invite the other from a later Jam. With the recipient's app in the background and notifications enabled, tapping the notification opens the Join sheet for the correct room. With notifications disabled, the invitation can still be opened from Friends.
- A forwarded invitation opens only for the intended friend. A repeat tap, full room, expired invite, or ended room leaves membership consistent and shows the appropriate state.
- A member can add, replace, and remove a photo without signing in. An accepted friend and a current Jam participant see the correct photo after refreshing. A copied picture reference still requires the viewer to have access under the profile visibility rules.
- An oversized or invalid upload leaves the existing photo in place. The published thumbnail contains no source metadata. A removed photo stops serving and the app displays initials on refresh.
