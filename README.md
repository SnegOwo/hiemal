<div align="center">

<img src="assets/images/hiemal-otaku-logo.png" alt="hiemal" width="440"/>

### black. white. posters do the talking.

**track what u watch. pick up where u left off. that's it.**

anime & manga tracker for Android · MyAnimeList first · AniList optional (experimental)

[![Website](https://img.shields.io/badge/website-hiemal.vercel.app-black?style=flat-square)](https://hiemal.vercel.app/)
[![Flutter](https://img.shields.io/badge/built%20with-flutter-02569B?style=flat-square&logo=flutter&logoColor=white)](#)
[![License: MIT](https://img.shields.io/badge/license-MIT-black?style=flat-square)](/LICENSE)
[![Platform](https://img.shields.io/badge/platform-android-111111?style=flat-square)](#getting-started)
[![Version](https://img.shields.io/badge/version-0.1.4--alpha-2A2A2A?style=flat-square)](#getting-started)

<img src="store-assets/feature-graphic-anilist.gif" alt="Hiemal 0.1.4-alpha — AniList support is experimental" width="800"/>

[hiemal.vercel.app](https://hiemal.vercel.app/) · [docs](https://hiemal.vercel.app/docs) · [changelog](CHANGELOG.md) · [test plan](TEST_PLAN.md)

</div>

Hiemal is a quiet, monochrome anime and manga tracker. Use it with a local
profile, a MyAnimeList account, or both MyAnimeList and AniList connected at
the same time. An unofficial fork of [DailyAL](https://github.com/JICA98/DailyAL)
by Jica98, continued by Sneg. Not affiliated with or endorsed by MyAnimeList or
AniList; no provider logos are used.

> **AniList support is experimental.** It works, but mappings, merges and
> provider edge cases are still being hardened. Keep MyAnimeList as the source
> of truth for now.

## screenshots

<div align="center">
  <img src="store-assets/phone-01-home.png" width="23%" alt="this season, sorted — seasonal anime, rankings & news"/>
  <img src="store-assets/phone-02-detail.png" width="23%" alt="know before you start — scores, studios and reviews"/>
  <img src="store-assets/phone-03-profile.png" width="23%" alt="no account needed — your stats stay on this device"/>
  <img src="store-assets/phone-04-explore.png" width="23%" alt="one search, every answer — anime, manga, people, clubs"/>
  <br/>
  <img src="store-assets/phone-05-settings.png" width="23%" alt="set it once, forget it — dubs, tabs, themes, storage"/>
  <img src="store-assets/phone-06-forums.png" width="23%" alt="same show, same people — forums, clubs, episode threads"/>
  <img src="store-assets/phone-07-connect.png" width="23%" alt="your list, everywhere — connect MyAnimeList, sync stays optional"/>
  <br/>
  <img src="store-assets/phone-08-switch.png" width="23%" alt="two libraries, one tap — keep MyAnimeList and AniList connected"/>
  <img src="store-assets/phone-09-accounts.png" width="23%" alt="one sync, both ways — mirror edits, merge lists, or stay separate"/>
  <img src="store-assets/phone-10-anilist.png" width="23%" alt="AniList in Hiemal — lists, scores and stats in one place"/>
  <img src="store-assets/phone-11-potato.png" width="23%" alt="light on old phones — Potato Mode: flat, fast, reduced motion"/>
</div>

## AniList support (experimental)

AniList can be connected next to MyAnimeList from **Settings → Accounts & sync**.
The active profile controls the list, profile stats, links and quick switch.

- Sign in to AniList with its implicit-grant OAuth flow. The public AniList
  client id is in the app; no client secret is bundled.
- View, search, sort and filter AniList lists; edit status, score, progress,
  notes, volumes and dates; delete entries.
- Keep both lists in sync: every edit and delete goes to both accounts when
  **Keep both lists in sync** is on.
- Merge with confirmation: one-sided entries are added to the other account and
  shared entries use the most recent update. Merges pause for AniList rate
  limits and resume after an interruption.
- Profile stats and charts derive from the list when AniList statistics are
  incomplete. Source, studio and manga-author distributions work.
- Switch profiles with the quick switch button, the profile header Switch pill,
  or **Settings → Accounts & sync**. Switch uses a frost wipe that names the
  target service.
- Profile stats can be exported from **Profile → Stats → share icon** as a
  customisable 1080px card (PNG/JPG). Every section can be toggled.

<img src="store-assets/feature-graphic-anilist.png" alt="Hiemal AniList support — static promo" width="640"/>

Experimental caveats:

- AniList entries without a MAL id cannot be edited through the MAL mapping.
- Adult-flagged or missing mappings are skipped, not forced; merge reports them.
- Newest-wins can refresh MyAnimeList timestamps on a later merge.
- Deletions made outside the app are re-added by the next merge.
- MAL tags, priority and rewatch values are not mapped to AniList.
- `POINT_100` scores round when shown as MAL 0–10 scores.
- Manga “days read” is unknown on AniList and shows `?`.
- A large first merge takes time: AniList media ids are batch-resolved and
  writes are paced (~1s) with `Retry-After` handling.

## features

- **your lists, your way** — inline episode/score editing, sorting, filters,
  custom home sections, 2-column poster mode and a local profile.
- **AniList + MyAnimeList** — separate sign-ins, dual-write edits and deletes,
  confirmed list merge, quick profile switching and provider-aware links.
- **profile stats** — list-derived totals, score/genre/source/studio/author
  charts, monthly history on MAL, and a one-tap share card.
- **frost wipe switching** — switch profiles with the target service name under
  a frost sheet instead of a full app restart flash.
- **SUPER 0.1.4** — an animated pixel rainbow `SUPER` sits above the version in
  Settings and About. It respects reduced motion and Potato Mode.
- **support** — a one-time prompt offers to star the repo or report a bug; the
  same prompt can be opened any time from **Settings → Support**.
- **Potato Mode** — flat background, no blur/snow animation, shorter transitions
  and smaller image decodes for older or low-RAM phones.
- **home-screen widgets** — Hiemal Watching (4×2) and Hiemal Next Up (3×1).
- **share cards** — anime/manga detail cards and profile stats cards, saved to
  `Pictures/Hiemal` or sent through Android's share sheet.
- **new-episode alerts** — grouped digests with a daily cap and quiet hours.
- **updates and no account needed** — in-app APK checks, local profile, and
  optional MyAnimeList/AniList sync.

## what's new in 0.1.4-alpha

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

Full release notes are in [CHANGELOG.md](CHANGELOG.md).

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

| Component | Version |
| --- | --- |
| Flutter | 3.38.7 (recorded in `versions`) |
| Gradle | 9.5 |
| Android Gradle Plugin | 9.3.1 |
| Kotlin | 2.4.20 |
| Java | 17 |
| compileSdk / targetSdk | 36 |
| minSdk | 24 |

Release builds use a local, gitignored keystore.

## accounts, sync & privacy

- Tokens are stored in `flutter_secure_storage`, one per provider.
- Hiemal ships MyAnimeList's public client id and AniList's public implicit
  client id. Neither is a secret; no client secret is bundled.
- Developer env overrides (`assets/local/env.local`, `.env*`) are gitignored.
  Never commit keystores, `key.properties*`, `local.properties` or env files.
- Merges require explicit confirmation. Removing one account leaves the other
  connected; the active profile follows the remaining account.
- Security reports: [SECURITY.md](SECURITY.md). Manual verification:
  [TEST_PLAN.md](TEST_PLAN.md).

## under the hood

| area | where |
| --- | --- |
| design system | `lib/theme/design_system.dart`, `lib/widgets/hiemal/` |
| home / explore | `lib/pages/homepage.dart`, `lib/pages/explorepage.dart`, `lib/widgets/home/` |
| section shell / transitions | `lib/screens/homescreen.dart`, `lib/widgets/home_tab_stack.dart` |
| detail pages | `lib/screens/contentdetailedscreen.dart`, `lib/pages/animedetailed/` |
| local profile | `lib/util/local_profile_service.dart` |
| monthly stats | `lib/util/monthly_stats.dart`, `lib/widgets/user/monthly_stats_card.dart` |
| profile stats share card | `lib/util/profile_stats_share_data.dart`, `lib/widgets/common/profile_stats_share_card.dart` |
| AniList | `lib/api/anilist/`, `lib/api/account_sync.dart` |
| episode notifications | `lib/notifservice.dart`, `lib/util/episode_alert_planner.dart` |
| update checker | `lib/update/update_check.dart` |
| local API | `hiemal-api/` (in-process; `hiemal-rust-api/` optional) |

Data sources: MyAnimeList API v2, AniList GraphQL, Tenrai, Jikan and LiveChart.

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
