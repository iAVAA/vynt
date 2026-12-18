# Vynt

A music social app for iOS and Android, built with Flutter and Firebase.
Share what you're playing, follow friends, see who's listening right now, and
listen together in real-time rooms.

## Features

- **Feed** of track posts shown as record sleeves; tap to play, double-tap to like, comments, Everyone/Following.
- **Listening now**: friends playing something right now, from Vynt or their linked Spotify.
- **Discover**: today's charts, albums, artists, people, and search across all of them.
- **Albums & artists** with track lists and 30-second previews (catalog by Deezer, no API key needed).
- **Listening rooms**: everyone hears the same song at the same second. Host or "everyone DJs" mode, queue, chat, live reactions.
- **Spotify** (optional): link with PKCE, play full songs on Spotify, rooms stay in sync on everyone's Spotify app (Premium).
- **Messages**: text, songs, photos and voice notes.
- **Profiles**: follow, followers/following, "on repeat" song, posts grid, private library of saved songs and albums.
- Dark and light themes, haptics, reduced-motion support.

## Project layout

```
lib/
  data/      models, Deezer catalog client, Firestore repositories
  services/  player, Spotify, presence, uploads, Firebase bootstrap
  state/     session, feed, room sync, theme
  theme/     design tokens and ThemeData
  ui/        screens and widgets
rules_tests/ Firestore/Storage security-rule tests + emulator seed data
```

## Setup

1. Install Flutter (stable) and run `flutter pub get`.
2. Create a `.env` file in the project root (it's git-ignored):

   ```
   FIREBASE_ANDROID_KEY=...
   FIREBASE_IOS_KEY=...
   FIREBASE_WEB_KEY=...
   # Optional: Google sign-in on Android needs the Web client ID
   GOOGLE_SERVER_CLIENT_ID=....apps.googleusercontent.com
   # Optional: Spotify linking
   SPOTIFY_CLIENT_ID=...
   SPOTIFY_REDIRECT_URI=vynt://spotify-auth
   ```

   Never put a Spotify client secret in `.env`: the file ships inside the app.
   Vynt uses PKCE, which doesn't need one.

3. Deploy the backend rules and indexes (no Cloud Functions are used):

   ```bash
   firebase deploy --only firestore,storage
   ```

4. Run on a device: `flutter run`.

### Spotify

In the [Spotify developer dashboard](https://developer.spotify.com/dashboard), add
`vynt://spotify-auth` as a redirect URI and enable the Web API. Apps in development
mode work only for Premium accounts on the app's user allowlist; request extended
access from Spotify before a public launch. Without Spotify, everything works with
30-second previews.

## Local preview without touching production

```bash
firebase emulators:start --only auth,firestore,storage --project demo-vynt
cd rules_tests && npm install && node seed.mjs   # demo users, posts, a live room
flutter run --dart-define=USE_EMULATORS=true \
  --dart-define=EMULATOR_HOST=10.0.2.2   # Android emulator; use localhost on iOS
```

Add `--dart-define=DEMO_EMAIL=iava@vynt.dev` to sign in automatically
(password `password123`). The `web/` folder exists only for this kind of preview.

## Tests

```bash
flutter analyze && flutter test
cd rules_tests && npm test   # needs JDK 25+ and firebase-tools
```

## Deploy (CI)

`.github/workflows/main.yml` runs on pushes to `master` and `alpha_ver`:
analyze + tests, security-rules tests, an Android APK and an unsigned iOS build,
uploaded as workflow artifacts. Secrets it reads: `FIREBASE_ANDROID_KEY`,
`FIREBASE_IOS_KEY`, `FIREBASE_WEB_KEY`, optional `GOOGLE_SERVICES_JSON`, and
optional `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`,
`ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` for release signing. Variables:
`SPOTIFY_CLIENT_ID`, `SPOTIFY_REDIRECT_URI`, `GOOGLE_SERVER_CLIENT_ID`.

## License

Fonts: Unbounded and Instrument Sans, SIL Open Font License (see `assets/fonts`).
