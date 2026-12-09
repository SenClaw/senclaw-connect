# SenClaw Connect

Flutter **remote-control client** for a [SenClaw](https://github.com/SenClaw/senclaw)
daemon (iOS, Android, macOS). It pairs over the encrypted **relay hub** (QR)
and tunnels every `/api/*` call and chat event through that one connection —
it never talks to the daemon directly.

This repo is one of the siblings split out of the old monorepo:
`../senclaw` (the daemon), `../desktop` (the Flutter console that supervises
the daemon), `../web-app` (the React console the daemon serves). This app is
for **controlling and interacting** with agents. There is no daemon
configuration here (LLM, embedding, cognitive, permission settings live in
desktop and web). The only client-side controls are connection (re-pair /
disconnect), theme, and language.

## Pairing

Scan the QR shown in the daemon's Channels UI (desktop or web). The payload
is `senclaw://connect?hub&cid&key&token` — the same string those clients
mint. A code from before the split (`semaclaw://connect`) still scans.

## Design system

Shares the desktop app's **Ant Design (v5)** token system, adapted for mobile:

- `lib/theme/tokens.dart` — `AppTokens` (brand/semantic colors, spacing, radii)
  and the `AppColors` `ThemeExtension`, accessed via `context.colors`.
- `lib/theme/app_theme.dart` — `AppTheme.light()` / `AppTheme.dark()`.
- `lib/theme/theme_mode_provider.dart` — persisted light/dark/system toggle.

The app supports **light and dark** themes (toggle in the *Thêm* tab). State is
managed with **Riverpod**; the relay transport (`RelayManager` / `RelayService`)
is exposed to the widget tree via `lib/core/relay_providers.dart`.

## Surfaces

Bottom tabs (`lib/screens/main_shell.dart`), grouped like the desktop rail:

- **Trang chủ** — "Cần bạn" (open permission / question requests, answerable
  in place), running or recent sessions, today's calendar.
- **Chat** — interact with the bound agent (history, tools, permissions, plans,
  and the **Workbench** button when the agent has built something). The ☰
  button opens the session list. Chat stays mounted across tab switches.
- **Space** — Apps, Notes, Calendar, Wiki.
- **Tự động** — Schedules, Workflows, Background tasks, Dispatch.
- **Thêm** — connection card (re-pair / disconnect), Code sessions, Cowork,
  Knowledge, Plugins, **Patterns**, **Kits**, **Usage**, then theme, language,
  notifications and periodic sync.

Hub tabs only mount the selected section (`HubScaffold`,
`lib/widgets/ui/hub_scaffold.dart`), so a section that polls stops when you
leave it. Shared components live in `lib/widgets/ui/sc_widgets.dart`.

### What is read-only, and why

Three surfaces here cannot be driven the way the desktop UI drives them, for
reasons in the daemon rather than in this app:

| Surface | Limit | Cause |
|---|---|---|
| **Dispatch** | polls, no live stream | `dispatch:update` goes to WebSocket *admin* clients only (`broadcast_to_admins`). This app polls the read-only `GET /api/dispatch` snapshot while the screen is open — the same pattern the Background-tasks screen uses for `bg:*`. |
| **Cowork team chat** | read-only | Reading works: a team is chat group `cowork:<id>` and `GET /api/chat/history` takes any jid. *Sending* is routed by `Channel::owns_jid`, which for the app channel matches only `app:<channelId>:user:<sender>`; making it claim `cowork:*` would change channel ownership daemon-wide, since every outbound loop takes the first channel that answers. Send from web/desktop. |
| **Patterns / Kits** | no file upload | `POST /api/patterns/import` and `POST /api/kits/install` take multipart or a raw body; the relay bridge carries JSON. Everything installable from a *source* — including the kits and pattern library compiled into the daemon — works. |

**Workbench** is not in that table: `WsGateway::broadcast` mirrors every `app:*`
jid into the app-channel event sink, and all four `notify_workbench_*` calls go
through it, so artifacts arrive live with no daemon change. But the daemon has
no endpoint that *lists* artifacts — they exist only as `workbench:new` events —
so `WorkbenchStore` is the source of truth on the device and caches to
`LocalCache`. A device shows the artifacts it received; it cannot backfill.

## Run

```bash
flutter pub get
flutter run          # device/emulator
flutter analyze      # static analysis
flutter test         # model/parse tests (no daemon needed)
flutter build apk    # or: flutter build ios / macos
```

CI (`.github/workflows/connect.yml`) runs analyze and test, then builds an
Android APK plus unsigned iOS and macOS bundles. Artifacts are on the workflow
run. A `v*` tag also publishes them as a GitHub Release. The APK is
debug-signed, matching `android/app/build.gradle.kts`.

Dart package name is `senclaw_connect`. Bundle ids are
`com.senclaw.senclawConnect` (Apple) and `com.senclaw.senclaw_connect` (Android).
