<div align="center">

<img src="assets/images/hiemal-otaku-logo.png" alt="hiemal" width="440"/>

### black. white. posters do the talking.

**track what u watch. pick up where u left off. that's it.**

a calm, monochrome MyAnimeList client for anime & manga.
zero accent hues — the artwork brings every colour, hiemal keeps the room quiet.

[![Website](https://img.shields.io/badge/website-hiemal.vercel.app-black?style=flat-square)](https://hiemal.vercel.app/)
[![Flutter](https://img.shields.io/badge/built%20with-flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](#)
[![License: MIT](https://img.shields.io/badge/license-MIT-black?style=flat-square)](/LICENSE)
[![Platform](https://img.shields.io/badge/platform-android-111111?style=flat-square)](#getting-started)
[![Version](https://img.shields.io/badge/version-0.1.3--alpha-2A2A2A?style=flat-square)](#getting-started)

🌐 **[hiemal.vercel.app](https://hiemal.vercel.app/)** · 📖 **[docs](https://hiemal.vercel.app/docs)** · 📝 **[changelog](CHANGELOG.md)**

<img src="store-assets/feature-graphic.png" alt="Hiemal — anime & manga, without the noise" width="640"/>

</div>

A community fork of [DailyAL](https://github.com/JICA98/DailyAL) by Jica98,
continued by Sneg. Unofficial — not affiliated with or endorsed by
MyAnimeList, and it does not use their logo.

---

## screenshots

<div align="center">
  <img src="store-assets/phone-01-home.png" width="23%" alt="this season, sorted — seasonal anime, rankings & news"/>
  <img src="store-assets/phone-02-detail.png" width="23%" alt="know before you start — scores, studios and reviews"/>
  <img src="store-assets/phone-03-profile.png" width="23%" alt="no account needed — your stats stay on this device"/>
  <img src="store-assets/phone-04-explore.png" width="23%" alt="one search, every answer — anime, manga, people, clubs"/>
  <br/>
  <img src="store-assets/phone-05-settings.png" width="23%" alt="set it once, forget it — dubs, tabs, themes, storage"/>
  <img src="store-assets/phone-06-forums.png" width="23%" alt="same show, same people — forums, clubs, episode threads"/>
  <img src="store-assets/phone-07-connect.png" width="23%" alt="your list, everywhere — connect myanimelist, sync stays optional"/>
</div>

<div align="center">
  <img src="trailer/hiemal-trailer.gif" alt="Hiemal trailer" width="640"/>
</div>

## features

- **seasonal, ranked, discovered** — seasonal anime with a pick-year-and-season flow, top rankings, news, animated genre boards, studios and recommendations. The calendar keeps it quiet: time only when the episode number is unknown, countdown tucked inside its pill.
- **rich detail pages** — big poster, synopsis, episodes, characters & voice actors, videos, stats and forums. Poster hero flights from the rails, with a tilt toward your thumb.
- **your lists, your way** — inline episode/score editing, real sorting (popularity uses actual member counts, asc/desc are true reverses), filters and custom home sections. Reorder by drag handle or long press in settings; the order persists.
- **home-screen widgets** — a compact **Hiemal Watching** card (4×2, poster, episode progress, one-tap open) and **Hiemal Next Up** (3×1, next airing episode), both in the same frost/black style with rounded posters.
- **share cards** — open any anime or manga, tap the share icon or menu → **Share card**, choose which scores, ranks, genres, studio, synopsis and personal list data appear, then save a PNG/JPG to Pictures/Hiemal or send it through the system share sheet. Card height follows the selected fields.
- **2-column poster mode** — switch a list to cover-only posters in two columns with episode −/+ controls on every poster; available in the MyAnimeList list and the local `your lists` screen.
- **monthly watch timeline** — a focused current-month card with a draggable month strip, episode/chapter totals and the top title for each month. Normal stats stay above it.
- **live search suggestions** — poster, title and category while you type; selecting a suggestion opens the detail page. The current search query is cached for the session so dismissing the keyboard doesn't flash the list.
- **new-episode alerts** — “Episode 12 of … is out” for your watching list: grouped digests, daily cap and quiet hours 23:00–08:00. Never spammy.
- **updates without leaving the app** — check for a newer APK from About; the dialog includes release notes. A public GitHub Releases lookup backs up the website manifest.
- **no account needed** — use a local profile on the device, exportable at any time. MyAnimeList sync is optional.
- **friends, clubs & forums** — the MAL community inside the app, with animated profile stats.
- **monochrome by design** — frost, black and greys only; depth is one grey step plus a hairline. Springs, staggers and crossfades everywhere, with reduced-motion support.
- **quiet frost touches** — the frost horse drifts behind Settings → About → Special Thanks. Leave Settings untouched for eight seconds and frost crystallisation creeps in; touch anything and it thaws.
- **android first** — Android is the supported target. The Linux and Windows shells in this repo are kept for CI and desktop parity, but are not tested or supported as end-user builds.

## what's new in 0.1.3-alpha

- **home-screen widgets** — `Hiemal Watching` (4×2, compact, one entry fills
  the card) and `Hiemal Next Up` (3×1, the next airing episode), both in the
  app's frost style with rounded posters. Widgets refresh when the app syncs
  and open the matching detail page when tapped.
- **share cards** — a full card image from any anime/manga detail page with
  toggleable MAL score, rank, popularity, members, episodes/chapters, genres,
  studio/author, synopsis and your own score/status/progress. Save as PNG or
  JPG or share directly; the height follows the fields you keep.
- **2-column poster mode** — one tap turns the MyAnimeList list or the local
  `your lists` screen into two columns of cover-only posters with episode
  −/+ controls on each poster.
- **detail header** — taller backdrop with a soft frost fade at the bottom,
  preferring the wide MAL background artwork when available.
- **local list refresh** — local list changes now appear immediately without
  restarting the app.
- **widget correctness** — versioned, URL-aware poster cache (the right art
  every time) and no fake next-episode countdowns for finished shows.

Full release notes are in [CHANGELOG.md](CHANGELOG.md).

## getting started

Grab the latest published **Android APK** from
[Releases](../../releases/latest) and install it — no API key or account is
needed to browse or use a local profile. Sign in with MyAnimeList only if you
want sync. The current release is **0.1.3-alpha**.

From source (Flutter SDK; exact toolchain recorded in `versions`):

```bash
flutter pub get
flutter run -d <device>      # or: flutter emulators --launch <avd>
flutter build apk --release  # → build/app/outputs/flutter-apk/app-release.apk
flutter analyze              # must stay at 0 errors
flutter test
```

| Component | Version |
| --- | --- |
| Flutter | 3.38.7 (recorded in `versions`) |
| Gradle | 9.5 |
| Android Gradle Plugin | 9.3.1 |
| Kotlin | 2.4.20 |
| Java | 17 |
| compileSdk / targetSdk | 36 |
| minSdk | 24 |

Release builds are signed with a local, gitignored keystore. Never commit
`*.jks`, `*.keystore`, `key.properties*`, `android/local.properties` or env
files.

## under the hood

| area | where |
| --- | --- |
| design system | `lib/theme/design_system.dart`, `lib/widgets/hiemal/` |
| home / explore | `lib/pages/homepage.dart`, `lib/pages/explorepage.dart`, `lib/widgets/home/` |
| section shell / tab transition | `lib/screens/homescreen.dart`, `lib/widgets/home_tab_stack.dart` |
| detail pages | `lib/screens/contentdetailedscreen.dart`, `lib/pages/animedetailed/` |
| local profile | `lib/util/local_profile_service.dart` |
| monthly stats | `lib/util/monthly_stats.dart`, `lib/widgets/user/monthly_stats_card.dart` |
| episode notifications | `lib/notifservice.dart`, `lib/util/episode_alert_planner.dart` |
| update checker | `lib/update/update_check.dart` |
| local API | `hiemal-api/` (in-process by default; `hiemal-rust-api/` is the optional deployment) |

Data sources: MyAnimeList API v2, Tenrai (`api.tenrai.org`), Jikan and
LiveChart (airing schedule). Hiemal ships with MyAnimeList's **public** client
id — no client secret is bundled. Developers can override it with a gitignored
env file for testing; never commit credentials.

## contributing

Contributions are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md) for setup,
checks and house rules. Everyone follows the
[code of conduct](CODE_OF_CONDUCT.md); security issues go through
[SECURITY.md](SECURITY.md), privately.

For any problem or question, contact me at
**[contact@sneg.dev](mailto:contact@sneg.dev)**.

## thanks ❤️

**DailyAL** for the road this fork grew from · **MyAnimeList** for the API ·
**Mochy** for design inspiration · the anime community for being amazing.

## license

MIT — see [LICENSE](/LICENSE). The original copyright notice is kept.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/images/sneg-signature-white.png"/><img src="assets/images/sneg-signature-black.png" alt="Sneg" width="180"/></picture></p>

posters carry the colour. hiemal carries the rest.
