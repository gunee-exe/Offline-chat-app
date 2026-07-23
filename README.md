<div align="center">

<img src="assets/logo.png" alt="Offline Chat" width="140" />

# Offline Chat

**Message the people around you when there is no internet at all.**

[![Flutter](https://img.shields.io/badge/Flutter-3.32-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.8-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)](#)
[![State](https://img.shields.io/badge/State-Riverpod-3B82F6)](#)
[![Backend](https://img.shields.io/badge/Backend-none-F76C5E)](#)

</div>

---

A peer-to-peer messenger that runs entirely on your local WiFi. Devices discover each other
by username and exchange **text, photos, files, replies, reactions and group messages
directly** — phone to phone.

There is **no server, no account, and no internet connection** anywhere in the flow. Unplug
the internet cable from your router and the app keeps working perfectly, because it never
needed the internet to begin with.

> Every device is simultaneously a **client and a server**. That single idea drives the whole
> architecture.

---

## Screenshots

> **TODO — add screenshots.** Capture these on a device and drop them in `docs/screenshots/`.
> The table below already links to the expected filenames.

| Welcome | Online now | Conversation |
|:---:|:---:|:---:|
| <img src="docs/screenshots/welcome.png" width="230" /> | <img src="docs/screenshots/online-now.png" width="230" /> | <img src="docs/screenshots/chat.png" width="230" /> |
| Pick a username. That's the entire signup. | Live list of everyone on your WiFi. | Text, photos, replies and reactions. |

| Photo preview | Settings |
|:---:|:---:|
| <img src="docs/screenshots/preview.png" width="230" /> | <img src="docs/screenshots/settings.png" width="230" /> |
| Received photos open full-screen in-app. | Theme, username, and a full local-data wipe. |

<div align="center">

[<img src="docs/screenshots/demo-poster.png" width="260" alt="Watch the demo" />](docs/screenshots/demo.mp4)

*TODO — a 10–15s clip of two phones discovering each other and exchanging a message sells this better than any paragraph.*

<!--
  For a real inline video player on GitHub, replace the poster link above with a
  GitHub-hosted asset URL:
    1. Open any issue / PR / discussion in this repo (no need to submit it).
    2. Drag demo.mp4 into the comment box — GitHub uploads it and generates a
       https://github.com/user-attachments/assets/... URL.
    3. Paste that bare URL on its own line here.
  A relative .mp4 path will NOT play on github.com (and <video> tags are stripped),
  which is why the committed fallback is a poster image linking to the file.
-->

</div>

---

## The problem I set out to solve

Every "instant" messenger you use is not actually talking to the person next to you.

When you message someone sitting across the same room, your phone sends that text **out of
the building**, across the country to a datacentre, and back again. The two devices are
often less than a metre apart, joined to the same WiFi router — and yet they cannot exchange
a single character if the WAN link is down.

That felt absurd to me, and it breaks in situations that are not rare at all:

- **The internet goes out.** ISP outage, power cut, or a router that's up but the line is dead.
- **You're somewhere with no coverage.** Rural areas, basements, mountains, at sea.
- **The WiFi exists but the internet is throttled, paywalled, or captive-portalled.** Hotels,
  airports, trains, conference venues, guest networks.
- **You're on a closed network by design.** Campus and office LANs, labs, workshops.
- **You're rationing data**, or roaming, and don't want a chat app burning it.
- **You simply don't want a cloud account** holding your conversations to send a file to the
  person beside you.

The workarounds are all bad. Bluetooth is slow and fiddly for files. AirDrop-style tools are
platform-locked and only move files, not conversations. Setting up a local server means
someone has to be the host and keep an app running.

**So I built the thing that should have existed: a messenger where the WiFi router is the
only infrastructure, and every phone is its own server.**

---

## What it does

- 🔍 **Zero-config discovery** — open the app and everyone else on the WiFi appears by
  username within seconds. No IP addresses, no pairing codes, no QR scanning.
- 💬 **Direct 1:1 and group messaging** — messages travel phone-to-phone over the LAN.
- 🖼️ **Photos from your gallery**, rendered inline and previewable full-screen with pinch-zoom.
- 📎 **Any file type**, streamed straight to disk, then opened in your device's default app.
- ↩️ **Swipe to reply** with a quoted preview that jumps back and highlights the original.
- ❤️ **Hold to react** with emoji that sync to everyone in the conversation.
- 👥 **Groups with no host** — no one "owns" the group; it works as long as members are reachable.
- 🔔 **Local notifications** with proper de-duplication, mute, and "don't notify the chat I'm
  already looking at" logic.
- 🌗 **Light / dark / system theme**, persisted.
- 🕵️ **No accounts, no telemetry, no analytics, no crash reporting.** Nothing leaves the device
  except direct LAN traffic to a peer.

---

## How it works

### The core idea

Normally: `Phone A → internet → company server → internet → Phone B`.

Here: **`Phone A → WiFi router → Phone B`.** To make that possible, every device runs a tiny
embedded web server, so it can *receive* as well as *send*.

```mermaid
flowchart TB
    subgraph A["Device A"]
        AUI["UI layer<br/>chat screen, bubbles, reactions"]
        AREPO["LocalChatRepository<br/>in-memory store + JSON on disk"]
        ATR["Transport<br/>embedded server + outbound client"]
        ADI["Discovery<br/>mDNS advertise / browse"]
        AUI --> AREPO
        AREPO --> ATR
        ADI -.->|"peer host:port"| ATR
    end

    subgraph B["Device B"]
        BTR["Transport"]
        BREPO["LocalChatRepository"]
        BUI["UI layer"]
        BTR --> BREPO
        BREPO --> BUI
    end

    ATR -->|"ws:// message envelopes"| BTR
    BTR -->|"replies reuse the same socket"| ATR
    BTR -.->|"http:// GET /file/uuid — streamed"| ATR
```

### The three moving parts

**1. Discovery — how phones find each other with no server.**
Each device advertises an mDNS service (`_lanchat._tcp`) carrying its username and the port
its server is listening on, and simultaneously browses for others. This is the same
technology that makes a printer appear as `printer.local` — the router relays the multicast,
so no central registry is needed.

**2. Transport — how they talk.**
Each device binds an embedded server to an OS-assigned free port, exposing two routes:

| Route | Protocol | Purpose |
|---|---|---|
| `GET /ws` | WebSocket | Persistent two-way pipe for message envelopes |
| `GET /file/{uuid}` | HTTP | Streamed file download |

**3. The repository — how messages become chats.**
The UI never talks to the network. It talks to a repository interface that exposes streams
(`watchChats`, `watchMessages`) and commands (`sendText`, `setReaction`, …). The repository
maintains an in-memory store persisted to JSON, fed by inbound envelopes from the transport.

### What actually happens when you send a message

```mermaid
sequenceDiagram
    participant UA as Ali UI
    participant RA as Ali Repository
    participant TA as Ali Transport
    participant TB as Sara Transport
    participant RB as Sara Repository
    participant UB as Sara UI

    UA->>RA: sendText("hey")
    RA->>RA: build Message with a UUID, persist
    RA-->>UA: optimistic echo — bubble appears instantly
    RA->>TA: envelope {type: text, ...}
    TA->>TB: ws:// frame over the LAN
    TB->>RB: inbound envelope
    RB->>RB: dedupe on messageId, persist, bookkeeping
    RB-->>UB: stream emits — bubble appears
```

### The wire format

Everything on the socket is one JSON shape. The `type` tells the receiver how to read
`payload`:

```json
{
  "type": "text | reaction | file_offer | group_invite",
  "senderUsername": "ali",
  "timestamp": 1753142400000,
  "payload": { }
}
```

### File transfer uses two channels on purpose

Large files must never block the chat socket, so sending a file is split in two:

1. **The offer** goes over the WebSocket — a small `file_offer` envelope with the filename,
   size, mime type and a generated `fileId`. The recipient immediately sees a file bubble.
2. **The bytes** are fetched only when the recipient taps, over a *separate* HTTP request to
   the sender's server, **streamed directly to disk** so a large file never has to fit in
   memory on either side.

### Groups have no host

A group is just a locally-held member list. Creating one mints a UUID and sends a
`group_invite` to each member so everyone independently holds the same conversation. Sending
to a group means sending the same envelope to every currently-reachable member — a simple
mesh fan-out. Nobody is the server, so there's nobody whose departure breaks the group.

---

## Engineering decisions & trade-offs

The interesting part of this project wasn't the UI — it was the constraints that come from
having no server to arbitrate anything.

<details open>
<summary><b>Programming to an interface, so the data layer is swappable</b></summary>

The UI depends on the *shape* of the chat repository — method names and return types — never
on its implementation. Everything network-related sits behind that boundary. The practical
payoff: the entire data layer can be replaced (cloud → LAN, or LAN → anything else) without
editing a single widget. It also means the chat UI is testable against a fake repository with
no sockets involved.
</details>

<details open>
<summary><b>Deterministic conversation IDs — agreement without coordination</b></summary>

With no server, two devices must independently arrive at the *same* conversation ID for a 1:1
chat, or they'd each create their own and never converge. The fix is to derive it rather than
assign it: sort the two usernames and join them, so `ali` and `sara` both compute
`ali__sara` with zero negotiation. Group IDs can't be derived this way, so the creator mints a
UUID and distributes it in the invite.
</details>

<details open>
<summary><b>Sender-assigned UUIDs make delivery idempotent</b></summary>

The sender generates the message ID, not the receiver. That one choice makes duplicate
delivery harmless — if the same message arrives twice (both devices dialled each other, a
socket was re-established), the receiver recognises the ID and drops it. The same IDs also let
replies and reactions reference an exact message across devices.
</details>

<details open>
<summary><b>Full-duplex connection reuse</b></summary>

WebSockets are bidirectional, so when a peer dials in, the receiver remembers that socket
against their username and sends replies back down it instead of opening a second connection.
Connections are keyed by username rather than address, because an inbound socket's remote
port is ephemeral and won't match the peer's advertised server port.
</details>

<details open>
<summary><b>Optimistic local echo</b></summary>

Your own message is written to the local store and emitted on the stream *before* it hits the
network. The UI feels instant, and because there's no server acknowledgement in this model,
there's nothing to reconcile afterwards.
</details>

<details open>
<summary><b>JSON files instead of a database</b></summary>

Chat history persists as plain JSON files rather than a database engine. For LAN-sized history
the volume is small, it removes a dependency with real version-churn risk, it makes the stored
format trivially inspectable, and it keeps at-rest encryption a simple future addition — the
data is just bytes to wrap.
</details>

<details open>
<summary><b>The bookkeeping a server used to do for free</b></summary>

Without a backend, things you normally get for free became explicit work: maintaining each
conversation's last-message preview, unread counters, read state, and mute flags — all
recomputed locally on every send and receive.
</details>

<details open>
<summary><b>Deferring encryption — a deliberate scope call, not an oversight</b></summary>

Transit encryption was scoped out of v1 after weighing it honestly. Because there's no
certificate authority and no domain names on a LAN, TLS here means self-signed certificates
generated on-device — and without identity pinning (explicitly a non-goal), that buys
*confidentiality only*, not authentication. Since it's an isolated, additive change that
touches no UI or repository code, it was deferred rather than half-built. **The current
limitation is stated plainly below rather than papered over.**
</details>

---

## Security model

I'd rather document this accurately than oversell it.

**What it does protect against**

- **Path traversal on the file endpoint** — a `fileId` must match a strict UUID pattern
  *before* any filesystem lookup happens, and it is never interpolated into a path. Each ID is
  served exactly once and then expires, so the endpoint isn't left open.
- **Flooding** — a per-source-IP token-bucket rate limiter guards the server, plus a
  per-connection message flood guard, so one misbehaving device can't drown the mesh.
- **Data exfiltration** — there is no telemetry, analytics, crash reporting, or any network
  call that isn't LAN-local to a known peer.

**Explicit non-goals — what it does *not* do**

- 🔓 **Traffic is not encrypted.** v1 uses plaintext `ws://` and `http://` on the LAN. Someone
  running a packet sniffer on the same network could read messages and files. **Treat this as a
  trusted-network tool** (home, office), not a public-hotspot secure messenger.
- 🎭 **No identity verification.** Anyone can pick any username, and duplicates across devices
  are possible and accepted. There is no impersonation resistance by design.
- 📭 **No sync, no store-and-forward.** If you were offline when a message was sent, you never
  receive it. There is no shared source of truth to catch up from.

**The upgrade path**, when encryption is wanted: generate a self-signed keypair at first
launch, hand a `SecurityContext` to the server, switch the client URLs to `wss://` / `https://`,
and accept the peer's certificate on connect. No UI or repository changes required — that's the
benefit of keeping it behind the transport boundary.

---

## Challenges & what I learned

**Android silently drops multicast packets.** Discovery simply didn't work at first. The WiFi
chip discards multicast traffic to save battery unless the app holds a multicast lock — which
means `CHANGE_WIFI_MULTICAST_STATE` is not optional for mDNS. A permission line, but an
invisible failure until you know to look for it.

**Emulators can't be used to test this.** Android emulators sit behind their own virtual
network and aren't reachable over the real LAN, so they're fine for building UI but structurally
incapable of proving discovery. This project had to be validated on **two physical phones** —
which changed how I sequenced the work, building and verifying the transport layer before
anything was stacked on top of it.

**Native build config bites before code does.** The first real build failed on two Gradle
issues that had nothing to do with my code: plugins requiring **NDK 27** while the project
defaulted to 26, and a notifications dependency requiring **core library desugaring** to backport
modern Java APIs. Running a full native build *early* — before writing features on top — turned
these into a five-minute fix instead of a mystery later.

**Streaming vs. buffering is the whole ballgame for files.** Reading a file into memory to send
it works beautifully until someone shares a video. Both the serve and download paths stream
through, so memory use stays flat regardless of file size.

**A picker is not a picker.** Filtering a *file* picker to images opens a document browser, not
the gallery — a subtly worse experience. Photos go through the platform's actual photo picker,
files through the document picker, and they're deliberately separate entry points.

**Dependency APIs move.** A file-picker major version had relocated its entry point entirely.
Reading the installed package source beat guessing from memory — and pinning the versions that
the rest of the architecture was designed against prevented a cascade of breakage.

---

## Tech stack

| Concern | Choice |
|---|---|
| Framework | Flutter 3.32 / Dart 3.8 |
| State management | Riverpod |
| Routing | go_router (single-flag redirect) |
| Discovery | `nsd` (mDNS / DNS-SD) |
| Server | `shelf` + `shelf_web_socket` |
| Client sockets | `web_socket_channel` |
| Files | `file_picker`, `image_picker`, `open_filex`, `path_provider` |
| Persistence | JSON files + `shared_preferences` |
| Notifications | `flutter_local_notifications` |
| Typography | `google_fonts` (Fredoka) |

---

## Project structure

```
lib/
├── core/            design system, theme, router, prefs, notifications, utils
│   ├── local/       shared_preferences wrapper
│   ├── notifications/  notification service + de-duplicating notifier
│   ├── router/      single-flag redirect
│   ├── theme/       colours (logo palette), theme, theme controller
│   └── widgets/     glass surfaces, gradient background, avatars
├── setup/           welcome screen, username rules, hasCompletedSetup flag
├── discovery/       mDNS advertise + browse → live OnlinePeer stream
├── transport/       embedded server, connections, envelope, rate limiter
├── chats/           domain models, LocalChatRepository + store, chat UI
├── files/           UUID-guarded serving, streamed download
├── messaging/       home screen (Online now + Chats tabs)
└── settings/        theme, username, clear local data
```

---

## Getting started

You need **two devices on the same WiFi**. Two physical Android phones are the reliable setup —
emulators can't be discovered on the real LAN (see above).

```bash
flutter pub get
flutter run          # run on each device
```

1. **Setup** — pick a distinct username on each device and allow notifications.
2. **Discovery** — each device should list the other under *Online now* within a few seconds.
3. **Chat** — tap a peer, send a message, swipe to reply, hold to react.
4. **Groups** — *new group*, pick online peers, and messages fan out to everyone.
5. **Photos & files** — tap **+**, choose *photo* or *file*; tap the received bubble to fetch it.

> **If the devices can't see each other**, your router almost certainly has *AP isolation* /
> *client isolation* enabled, which blocks device-to-device traffic. Turn it off.

**Platform status:** verified on Android. An iOS scaffold exists (including the local-network
and photo-library usage descriptions) but has not been tested on device.

---

## Roadmap

- [ ] TLS transit encryption (self-signed, isolated to the transport layer)
- [ ] Encryption of chat history at rest
- [ ] Store-and-forward so messages survive a peer being briefly offline
- [ ] Desktop targets (macOS / Windows / Linux)
- [ ] Voice notes
- [ ] In-app preview for more file types (PDF, plain text)

---

<div align="center">

**Built with Flutter — and no backend whatsoever.**

<!-- TODO: add a LICENSE file and reference it here (MIT is a common choice for portfolio projects). -->

</div>
