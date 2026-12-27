<div align="center">

<img src="assets/images/hiemal-otaku-logo.png" alt="hiemal" width="440"/>

### black. white. posters do the talking.

**track what u watch. pick up where u left off. that's it.**

anime & manga tracker for Android · MyAnimeList first · AniList optional (experimental)

[![Website](https://img.shields.io/badge/website-hiemal.vercel.app-black?style=flat-square)](https://hiemal.vercel.app/)
[![Flutter](https://img.shields.io/badge/built%20with-flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](#)
[![License: MIT](https://img.shields.io/badge/license-MIT-black?style=flat-square)](/LICENSE)
[![Platform](https://img.shields.io/badge/platform-android-111111?style=flat-square)](#getting-started)
[![Version](https://img.shields.io/badge/version-0.2.0--alpha-2A2A2A?style=flat-square)](#getting-started)

<img src="store-assets/feature-graphic-hanabi.gif" alt="hiemal 0.2.0-alpha, the HANABI edition" width="800"/>

[hiemal.vercel.app](https://hiemal.vercel.app/) · [docs](https://hiemal.vercel.app/docs) · [changelog](CHANGELOG.md) · [290+ downloads](https://github.com/SnegOwo/hiemal/releases)

</div>

Hiemal is a quiet (shhhhh), monochrome (tuff) anime and manga tracker. Use it with a local profile, a MyAnimeList account, an AniList account or even both, MyAnimeList and AniList connected at the same time. An unofficial fork of [DailyAL](https://github.com/JICA98/DailyAL)
by Jica98 (thanks to him!!), continued by Sneg (me). Not affiliated with or endorsed by MyAnimeList or AniList and no provider logos are used.

> **AniList support is experimental.** It works, but mappings, merges and
> provider edge cases are still being hardened. Keep MyAnimeList as the source
> of truth for now (if you can ofc).

## what's new in 0.2.0-alpha

**HANABI**. it means fireworks. this one is for showing people:

- your year in anime, made of your own posters. touch them
- your year has a song, and your posters play it on the beat. so can you
- tilt your card and share it like that, in 3D
- your 3x3, tier lists with your own tiers, and a dice for when you can't choose
- a star on your list: only see your 10s, or what you never scored
- share an anilist or mal link to hiemal and it opens
- hold a poster to see the trailer (turn it on in user preferences)
- a widget for your favourite, designed by you
- friend profiles finally work, search suggests everywhere, and sync stopped
  making up finish dates
- some characters answer when you tap their name. i won't say who

<details>
<summary>older versions</summary>

### 0.1.6-alpha

still **BLIZZARD**. mostly the things that annoyed me on my own phone:

- new home-screen widgets, the old ones were ugly
- the first launch starts frozen. touch it
- settings don't lag anymore
- profile scrolls with your finger, not twice as fast
- the anime/manga switch slides, and fits on small screens
- the "what's new" popup is one small card now, nobody read the old one

on 0.1.5? hiemal tells you, tap **Update now** and that's it.

### 0.1.5-alpha

i spent it on how the app feels:

- hiemal updates itself now, no more apk hunting on github
- a real anime calendar, with a countdown to the next episode
- settings you can play with (please wipe the ice)
- a new setup, a new sign-in screen, and animations you can actually see
- the detail page stops jumping back to the first tab

still on 0.1.4? install the newest one over it, don't uninstall first. your
lists and logins stay. it's the last time you do it by hand.

### 0.1.4-alpha

- **AniList support (experimental)** — connect AniList beside MyAnimeList,
  mirror edits, merge lists, switch profiles and use AniList profile stats.
- **profile stats share card** — fully customisable card from Profile → Stats.
- **SUPER 0.1.4** — animated rainbow pixel wordmark above the version.
- **frost wipe profile switch** — no more Phoenix restart flash.
- **support prompt** — dismissable one-time prompt plus a permanent Settings
  entry under **Support**.
- **fixes** — profile no longer shows the previous provider after switching;
  MAL monthly card width matches the other stat cards; stats share button has
  its own image icon; SUPER stays aligned in Potato Mode; graph and list-loading
  fixes; AniList list requests are coalesced and profiles cached.

</details>

Full release notes are in [CHANGELOG.md](CHANGELOG.md).

## screenshots

<div align="center">
  <img src="store-assets/phone-01-home.png" width="23%" alt="Home screen with seasonal anime"/>
  <img src="store-assets/phone-02-detail.png" width="23%" alt="Anime detail page"/>
  <img src="store-assets/phone-03-profile.png" width="23%" alt="Profile stats"/>
  <img src="store-assets/phone-04-explore.png" width="23%" alt="Explore and search"/>
  <br/>
  <img src="store-assets/phone-12-calendar.png" width="23%" alt="Anime calendar with the next episode and a timeline"/>
  <img src="store-assets/phone-05-settings.png" width="23%" alt="Settings"/>
  <img src="store-assets/phone-13-widgets.png" width="23%" alt="Home-screen widgets"/>
  <img src="store-assets/phone-07-ice.png" width="23%" alt="Onboarding, with the ice shattering"/>
  <br/>
  <img src="store-assets/phone-08-switch.png" width="23%" alt="Switch between MyAnimeList and AniList"/>
  <img src="store-assets/phone-09-accounts.png" width="23%" alt="Account sync screen"/>
  <img src="store-assets/phone-10-anilist.png" width="23%" alt="AniList list in Hiemal"/>
  <img src="store-assets/phone-11-potato.png" width="23%" alt="Potato Mode"/>
</div>

## AniList support (experimental, since 0.1.4)

Connect AniList next to MyAnimeList from **Settings → Accounts & sync**.
The active profile controls the list, profile stats, links and quick switch.
View, search, sort, filter and edit AniList lists, including status, score,
progress, notes, volumes and dates. With **Keep both lists in sync** on, edits
and deletes go to both accounts. Merges need confirmation, use the newest
update for shared entries, and resume after a rate limit or interruption.

<details>
<summary>known limits</summary>

- entries without a MAL id only exist on AniList: they are edited there and never
  copied to MAL
- adult or unmatched entries are skipped and reported
- deletions made outside the app are re-added by the next merge
- MAL tags, priority and rewatch values are not mapped
- `POINT_100` scores round when shown as MAL 0-10 scores
- manga days read are unknown on AniList
- a large first merge takes time: AniList media ids are batch-resolved and writes
  are paced

know how to fix one? open an issue or a pr, or write to contact@sneg.dev please.

</details>

<img src="store-assets/feature-graphic-anilist.png" alt="Hiemal AniList support — static promo" width="640"/>

## features

- **your lists, your way** — inline episode/score editing, sorting, filters,
  custom home sections, 2-column poster mode and a local profile.
- **AniList + MyAnimeList** — separate sign-ins, dual-write edits and deletes,
  confirmed list merge, quick profile switching and provider-aware links.
- **your year in anime** - from december 10 to the end of january. your posters
  fly around, make a podium, and freeze into a snow crystal you can share.
- **your 3x3** - nine favourites, filled from your scores, ready to post. anime,
  manga, or characters.
- **tier lists** - made from your scores, changed by you, argued about by your
  friends. name the tiers yourself, or go from 10 to 1. only 2026? only romance?
  sure.
- **pick for me** - the dice on your plan-to-watch list. it spins, you watch.
- **your own widget** - your favourite show on your home screen, on its poster,
  your picture or snow.
- **share a link to hiemal** - AniList or MyAnimeList, from any app. a title
  works too.
- **profile stats** — list-derived totals, score/genre/source/studio/author
  charts, monthly history on MAL, and a one-tap share card.
- **frost wipe switching** — switch profiles with the target service name under
  a frost sheet instead of a full app restart flash.
- **updates itself** — tap once and the new version installs. it checks the
  file is really hiemal first, and your lists and logins stay where they are.
- **anime calendar** — your week, what airs next, and how long you have to wait.
- **settings you can poke** — hold a tile and see. also, wipe the ice.
- **motion** — tabs swish, pages come into focus, and finishing a series does
  something nice. reduced motion and Potato Mode turn it all off.
- **support** — a one-time prompt offers to star the repo or report a bug; the
  same prompt can be opened any time from **Settings → Support**.
- **Potato Mode** — flat background, no blur/snow animation, shorter transitions
  and smaller image decodes for older or low-RAM phones.
- **home-screen widgets** — what airs next on its own poster, and a row of what
  you're watching. make them bigger, you get more posters.
- **share cards** — anime/manga detail cards and profile stats cards, saved to
  `Pictures/Hiemal` or sent through Android's share sheet.
- **new-episode alerts** — grouped digests with a daily cap and quiet hours.
- **no account needed** — local profile by default, MyAnimeList and AniList
  when you want them.

## getting started

Install the latest APK from [Releases](../../releases/latest). No API key or
account is needed to browse or use a local profile. Sign in to MyAnimeList, and
optionally AniList, from **Settings → Accounts & sync**.

From source (Flutter SDK; exact toolchain recorded in `versions`):

```bash
flutter pub get
flutter run -d <device>
flutter build apk --debug
flutter build apk --release
flutter analyze              # 0 errors; existing warnings/infos remain
flutter test --concurrency=1
```

| Component              | Version                         |
| ---------------------- | ------------------------------- |
| Flutter                | 3.50.3 (recorded in `versions`) |
| Gradle                 | 9.5                             |
| Android Gradle Plugin  | 9.3.1                           |
| Kotlin                 | 2.4.20                          |
| Java                   | 17                              |
| compileSdk / targetSdk | 36                              |
| minSdk                 | 24                              |

Release builds use a local, gitignored keystore. The songs of your year are not in
this repo, so a build from source has no music.

## accounts, sync & privacy

- Tokens are stored in `flutter_secure_storage`, one per provider.
- Hiemal ships MyAnimeList's public client id and AniList's public implicit
  client id. Neither is a secret; no client secret is bundled.
- Developer env overrides (`assets/local/env.local`, `.env*`) are gitignored.
  Never commit keystores, `key.properties*`, `local.properties` or env files.
- Merges require explicit confirmation. Removing one account leaves the other
  connected; the active profile follows the remaining account.
- The music in your year comes with the app. Nothing is sent anywhere for it.
- No ads and no analytics in the app.
- Security reports: [SECURITY.md](SECURITY.md).

## under the hood

| area                        | where                                                                                        |
| --------------------------- | -------------------------------------------------------------------------------------------- |
| design system               | `lib/theme/design_system.dart`, `lib/widgets/hiemal/`                                        |
| home / explore              | `lib/pages/homepage.dart`, `lib/pages/explorepage.dart`, `lib/widgets/home/`                 |
| section shell / transitions | `lib/screens/homescreen.dart`, `lib/widgets/home_tab_stack.dart`                             |
| detail pages                | `lib/screens/contentdetailedscreen.dart`, `lib/pages/animedetailed/`                         |
| local profile               | `lib/util/local_profile_service.dart`                                                        |
| monthly stats               | `lib/util/monthly_stats.dart`, `lib/widgets/user/monthly_stats_card.dart`                    |
| profile stats share card    | `lib/util/profile_stats_share_data.dart`, `lib/widgets/common/profile_stats_share_card.dart` |
| your year, and its game     | `lib/screens/year_recap_screen.dart`, `lib/screens/year_game_screen.dart`                    |
| 3x3 and tier lists          | `lib/screens/three_by_three_screen.dart`, `lib/screens/tier_list_screen.dart`                |
| AniList                     | `lib/api/anilist/`, `lib/api/account_sync.dart`                                              |
| episode notifications       | `lib/notifservice.dart`, `lib/util/episode_alert_planner.dart`                               |
| update checker              | `lib/update/update_check.dart`                                                               |
| local API                   | `hiemal-api/` (in-process; `hiemal-rust-api/` optional)                                      |

Data sources: MyAnimeList API v2, AniList GraphQL, Tenrai, Jikan and LiveChart.
Trailers: YouTube, only when you open one.

## contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for setup, checks and house rules; all
contributors follow the [code of conduct](CODE_OF_CONDUCT.md). Security issues
go through [SECURITY.md](SECURITY.md).

Contact: **[contact@sneg.dev](mailto:contact@sneg.dev)**.

## thanks

**DailyAL** for the road this fork grew from · **MyAnimeList** and **AniList**
for their APIs · **Mochy** for design inspiration · the anime community.

## license

MIT — see [LICENSE](/LICENSE). The original copyright notice is kept.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/images/sneg-signature-white.png"/><img src="assets/images/sneg-signature-black.png" alt="Sneg" width="180"/></picture></p>

posters carry the colour. hiemal carries the rest.
