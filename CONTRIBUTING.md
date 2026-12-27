# contributing to hiemal

thanks for wanting to help. hiemal is a small, focused app — contributions
that keep it calm, fast and monochrome are very welcome.

## before you start

- **Flutter SDK** with the pinned Android toolchain in `android/`
  (Gradle 9.5, AGP 9.3, Kotlin 2.4, compileSdk 36, Java 17).
  `versions` at the repo root lists the exact Flutter/Rust versions. An older
  Flutter than that one does not compile.
- On Windows, enable Developer Mode for plugin symlinks:
  `start ms-settings:developers`

## run it locally

```bash
flutter pub get
flutter run -d <device>     # or: flutter emulators --launch <avd>
```

No account or API key is needed to browse or use a local profile.
MyAnimeList sync/search works out of the box — the app ships a public
(secretless) MAL client id and bundles no client secret. Optionally override
it with your own MAL panel app:

```text
# gitignored, optional (copy assets/env.example); usually leave the secret empty
# assets/local/env.local      (local override; takes precedence)
MAL_CLIENT_ID=<yours>
MAL_CLIENT_SECRET=<yours>
```

Leave `MAL_CLIENT_SECRET` empty unless you registered a confidential `web` app.
Never commit these files or any other secret — they are gitignored on purpose.

AniList support is experimental. It uses a public implicit-grant client id
(no client secret) and stores its token separately from MyAnimeList.

## checks before opening a PR

```bash
flutter analyze   # must stay at 0 errors
flutter test --concurrency=1   # full suite must pass; 1 opt-in live test is skipped
```

The suite takes about seven minutes. While you work, run only the test of what
you change.

## house rules

- **Read the surrounding code first** and match its style. Small, focused
  diffs win over rewrites.
- **Design system:** monochrome only (frost/drift/snowbank/rime/glacier).
  No accent hues, no decorative gradients, no shadows except the bottom
  pill's. Posters are the only colour. Tokens live in
  `lib/theme/design_system.dart` — screens read tokens, never raw hex.
  Each release has a pixel wordmark in Settings/About (`HANABI` for 0.2.0);
  it is monochrome too and must stay reduced-motion aware.
- **Motion:** springs/opacity/transform only, reduced-motion respected,
  no new looping animations without a reason.
- **Accounts:** sync edits must work for both providers when dual sync is on.
  Keep tokens and real list data out of tests, screenshots and logs.
- **UI changes need evidence:** include a before/after screenshot or a
  short screen recording in the PR.
- **Localization:** English copy goes in `lib/l10n/intl_en.arb`, then
  regenerate (`intl generate`). Other locales can stay untouched.
- Keep the MIT license + original copyright notice. No upstream
  hosting/update links from the original project.

## opening a PR

1. Branch from `main`, keep the change focused.
2. Fill in the PR template (what changed, how you verified it).
3. Make sure `flutter analyze` and `flutter test` pass locally.

## cutting a release

1. Bump `pubspec.yaml` (`version: x.y.z-alpha+N`), `appVersion` in
   `lib/pages/settings/about.dart`, the README badge/current release and add a
   `CHANGELOG.md` entry.
2. Run `flutter analyze` (0 errors) and `flutter test`, then
   `flutter build apk --release`. It refuses while a song is a stand-in we may
   not publish (`placeholder` in `assets/music/songs.json`). `HIEMAL_PRIVATE=1` builds
   it anyway, for your own phone only: never publish that file.
3. Rename/copy the signed APK to `hiemal-<version>-release.apk` and publish it
   on a `v<version>` GitHub Release with the changelog section as notes.
4. Update the website's `android/latest.json` and download links to the new
   release URL.

## reporting bugs

Open an issue with steps to reproduce, expected vs actual behavior, and a
screenshot/video when it helps. For anything security-sensitive, see
[SECURITY.md](SECURITY.md) instead — don't post secrets in public issues.

Everyone here follows the [code of conduct](CODE_OF_CONDUCT.md). Be kind.
