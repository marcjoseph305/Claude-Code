# Skywrite

Geo-anchored AR messages in the sky, shared with private groups. iOS first.

- **Prototype:** https://claude.ai/artifact/8ger5yyays4d74ufgY83xv
- **Backend:** Supabase (Postgres + PostGIS, RLS) in `supabase/`
- **App:** SwiftUI + ARKit + ARCore Geospatial (VPS) in `ios/`

## MVP scope

| Decision | Choice |
|---|---|
| Platform | iOS 17+, iPhone XS or newer |
| Audience | Private groups first; public layer later |
| Content | Styled text (Neon, Smoke, Banner), 60 chars |
| Visibility | Always visible in view to group members |
| Placement | ~60 m ahead of the author, 10–100 m above terrain |
| Facing | **Always faces viewer** (default) or fixed direction |
| Expiry | Author picks 24h / 7d (default) / 30d / permanent |
| Identity | Sign in with Apple; optional phone (stored as SHA-256) for contact matching |
| Groups | Invite link or 6-character code |
| Safety | Report, block, delete (author or group owner), 30 posts/hour limit |

## How it works

1. ARKit tracks the phone; ARCore Geospatial matches camera frames against Street View to get a pose accurate to a few metres and degrees.
2. Nothing renders until accuracy is within **5 m / 5°** (drops out above 10 m / 10°). Placing a message needs **3 m / 3°**.
3. Each nearby message (nearest 40, within 500 m) becomes an ARCore **terrain anchor** at `height_m` above the ground.
4. Billboard messages are rotated toward the camera every frame; fixed ones use the anchor's stored heading. Text is scaled with distance so it stays readable.
5. All access control lives in Postgres RLS: you only ever receive messages from groups you belong to, that haven't expired, from people you haven't blocked.

## Quick start: everything on your Mac (free)

Needs: a Mac with Xcode, [Homebrew](https://brew.sh), Docker Desktop or OrbStack running, an iPhone on the same Wi-Fi.

```sh
cd skywrite && ./scripts/dev-up.sh
```

This installs the Supabase CLI and XcodeGen, starts the backend in Docker (migrations apply automatically), writes `ios/Config/Config.xcconfig` pointing at `http://<your-mac>.local:54321`, generates the Xcode project and opens it. Then:

1. Xcode → Signing & Capabilities → Team: your Apple ID (a free one works; the app must be reinstalled every 7 days).
2. iPhone: Settings → Privacy & Security → Developer Mode on. Plug it in, select it, Run.
3. On first launch allow Local Network, then tap **Dev sign-in** (debug builds only; anonymous user, no Apple account needed).
4. For the AR sky: put a Google Cloud API key with the ARCore API enabled in `ARCORE_API_KEY`. Groups and Nearby work without it.

Backend dashboard: http://127.0.0.1:54323. Stop with `supabase stop`. The Mac must be on and awake for the phone to reach it.

## Hosted setup (when you're ready to share beyond your Wi-Fi)

### 1. Supabase

1. Create a project at supabase.com.
2. Apply the migration: `supabase link --project-ref <ref> && supabase db push` (or paste `supabase/migrations/*.sql` into the SQL editor).
3. **Auth → Providers → Apple:** enable it and add your app's bundle ID (e.g. `app.skywrite.ios`) as an authorized client ID. Native Sign in with Apple needs no secret key.
4. Copy the project host (`<ref>.supabase.co`) and the anon key.

Run the backend tests locally (needs `postgresql` + `postgis`):

```sh
cd skywrite && ./supabase/tests/run_local.sh   # run as a user that can create databases
```

### 2. Google Cloud (ARCore)

1. Create a Google Cloud project and enable the **ARCore API**.
2. Create an API key; restrict it to the ARCore API and your iOS bundle ID.
3. For production, switch to keyless (token) auth. An API key is fine for TestFlight.

### 3. iOS app

```sh
brew install xcodegen
cd skywrite/ios
cp Config/Config.example.xcconfig Config/Config.xcconfig   # fill in team ID, bundle ID, keys
xcodegen
open Skywrite.xcodeproj
```

In Xcode: select your team, add the **Sign in with Apple** capability if signing complains, then run on a physical iPhone (AR and VPS do not work in the simulator). Test outdoors, near buildings, in an area with Street View coverage.

Unit tests (`⌘U`) cover geo math, quaternion conventions, invite links, phone normalisation and draft validation.

## Layout

```
supabase/
  migrations/20261212000000_init.sql   schema, RLS, RPCs, rate limit, expiry purge
  tests/                               local Postgres stub + 24 behavioural tests
ios/
  project.yml                          XcodeGen spec (Supabase + ARCore via SPM)
  Skywrite/AR/                         GeospatialController, text entity factory
  Skywrite/Services/                   Supabase client, auth/group/message stores, GPS
  Skywrite/UI/                         Sign-in, Sky (AR), Compose, Nearby, Groups, detail
  SkywriteTests/
```

## Known gaps / next steps

- The iOS code has not been compiled yet. It was written against ARCore 1.58 and supabase-swift 2.55; expect small fixes on the first Xcode build.
- Phone normalisation is US/Canada-centric; swap in libphonenumber. `find_friends` needs rate limiting before launch (hash enumeration).
- Universal links (`https://…/j/CODE`) need an associated domain; MVP uses `skywrite://join/CODE`.
- Moderation queue / admin review of `reports`; App Store guideline 1.2 needs it before any public layer.
- Push notifications for group messages nearby (P1).
