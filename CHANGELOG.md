# Changelog

Android release notes for Hiemal. Versions follow `pubspec.yaml`; build
metadata (`+N`) identifies a specific uploaded APK. For history before the
Hiemal rename, see the upstream [DailyAL](https://github.com/JICA98/DailyAL)
project.

## 0.1.3-alpha — 2026-12-19

### Added

- **Home-screen widgets**: `Hiemal Watching` (4×2, up to two currently-watching
  anime) and `Hiemal Next Up` (3×1, the next airing episode). Both use the
  frost/black card style, rounded posters and the system font, and open the
  matching anime detail page when tapped. A single watching entry gets its own
  layout so the poster fills the card.
- **Detail share card**: from any anime or manga, tap the share icon in the top
  bar (or the overflow menu) to open a live preview. Toggle MAL score, rank,
  popularity, members, episodes/chapters, genres, studio/author, synopsis and
  personal score/status/progress, then save a PNG/JPG to `Pictures/Hiemal` or
  share it through Android's share sheet. The card height follows the selected
  fields.
- **2-column poster mode**: one-tap cover-only grid with episode −/+ controls
  on each poster, available in both the MyAnimeList list and the local
  `your lists` screen.

### Changed

- **Detail header backdrop**: taller artwork strip, prefers the wide MAL
  `background` image when available, and fades into the frost sheet at its
  bottom edge.
- **Share card wordmark**: the `HIEMAL` header uses Poppins.
- **Local list live refresh**: changes made from the detail edit panel or the
  local poster steppers update `your lists` and the watching widget without an
  app restart.
- **Widget art**: smaller cards, versioned URL-aware poster cache, rounded
  corners via `clipToOutline`, and a cleaner frost glow/snow background.

### Fixed

- Widgets could keep the wrong cached poster when a cached file did not match
  the current poster URL; the cache is now versioned and re-downloaded when the
  URL changes.
- `Hiemal Next Up` no longer shows a fake next-airing countdown for finished
  local-profile entries (removed the MAL broadcast fallback for local data).
- Local watching entries now fetch status/total episodes for the first two
  widget rows, so episode progress is accurate.

## 0.1.2-alpha — 2026-12-18

### Added

- **Monthly watch timeline** on Profile → Stats: the current month is in focus,
  with a draggable month scrubber, episode or chapter totals and the top title
  (and its poster) for the selected month. A shimmer skeleton covers the first
  load. The card sits below the normal profile stats, so the already-known
  numbers stay in the first row.
- **Live search suggestions**: after two characters, live anime/manga results
  appear with poster, title and category. Selecting a row opens the title; the
  submit action keeps the full search path.
- **In-app update check**: Settings → About → Check for updates reads the
  Android release manifest, with a public GitHub Releases fallback, and shows a
  What's new dialog with the release notes before opening the APK.

### Changed

- **Section navigation** is a shorter 220ms blur/fade/swish (was 300ms). Both
  pages ease out, the swish is 24dp, and the blur is limited to the first 45%
  of the transition while the pages overlap. The selected pill glides across
  the bottom bar on the same timing, and tab icons crossfade between outline
  and filled states.
- Visited bottom-bar sections stay mounted and keep their state, scroll
  position and data. Unvisited sections load on first visit. Hidden sections
  pause their animations.
- Removed the duplicated page tree and the extra opening fade that previously
  ran on top of every first section visit.
- **Shorter motion system**: standard 220ms, reveal 140ms, micro 90ms, large and
  sheet-settle 320ms. Page push/pop routes are now 220ms instead of 420ms.
  Profile tabs, the Anime/Manga segmented toggle and the Home bars follow the
  same shorter timings.
- Profile stats now stays alive between profile tabs; hidden tabs pause, and
  the header's idle avatar pulse pauses while the page is scrolling.
- Search suggestions have more vertical breathing room.
- Startup boots independent work concurrently: streams, local profile, SDK
  info, high-refresh mode, the in-process API and notifications. Secure auth is
  read alongside preferences, and locale plus date-format setup run in parallel.
  Release cold start on the `mihon` emulator measured **705ms**, down from
  **740ms** for the previous release on the same emulator.
- Scrolling is smoother: rows and cards keep cached paint layers, staggered
  entrances run only for the first four items of a group, images decode at
  display size and use a 140ms fade, and horizontal lists prefetch less.

### Fixed

- Rapid month scrubbing no longer stacks two months in the timeline.
- Search suggestions no longer flicker when the keyboard closes.
- Monthly history starts in parallel with the user list instead of waiting for
  the full list first, shows cached data immediately and refreshes in the
  background. Its timestamp parser is precompiled.
- Hidden and off-screen pages no longer keep their animations running.
- Press/tilt feedback cancels once a pointer passes the touch slop, so cards no
  longer stay tilted while a list is being scrolled.

## 0.1.1-alpha — 2026-12-16

### Changed

- Rebranded from DailyAL to **Hiemal**: new name, README, app identity and
  monochrome frost design; the MIT license and the original DailyAL copyright
  and credit notices were kept.
- Switched MyAnimeList login to a public MAL client. No client secret is
  bundled: authorization uses PKCE and the app talks to MAL's token endpoints
  directly with the public client id.
- Android build tooling updated to Gradle 9.5, AGP 9.3.1, Kotlin 2.4.20,
  compileSdk 36 and Java 17.

### Added

- Frost identity work: the animated frost horse with a still fallback, idle
  frost crystallisation in Settings that thaws on interaction, and frost/glass
  treatments on surfaces.
- Reworked About and Settings, home and seasonal bars, profile headers and
  bottom navigation.
- Search filter/transition polish, richer forum post headers and smoother
  list/grid presentation.

## 0.1.0-alpha — 2026-12-13

- Initial Hiemal alpha: a community fork of DailyAL with the first Hiemal
  branding, Android builds and the existing DailyAL feature set.
