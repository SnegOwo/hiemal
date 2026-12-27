# Changelog

Android release notes for Hiemal. Versions follow `pubspec.yaml`; build
metadata (`+N`) identifies a specific uploaded APK. For history before the
Hiemal rename, see the upstream [DailyAL](https://github.com/JICA98/DailyAL)
project.

## 0.2.0-alpha - 2026-12-27

The HANABI one, for New Year. Things to make, and things to show people.

### Added

- **Your year in anime.** From December 10 to the end of January, on your
  profile. Your posters circle the year, form the number you finished, stack up
  by score, and freeze into a snow crystal on a card you can share. The podium
  is yours to change. Touch the posters.
- **Your year has a song.** Pick one of three on the first page: snow, fire or
  dawn. The one that suits what you watched is picked already. The chorus comes
  in with your posters on the beat, in the order you watched them, and the ones
  you loved go higher. It stays quiet if you are already listening to something,
  and the speaker next to it turns it off.
- **Play your year.** On the page of the song: your shows fall on the beat, in
  the order you watched them. Tap them when they land. Every hit lights up in the
  colour of its poster. A rank, a million points, and a picture to share.
- **Something missing?** Your year counts everything you watched, like
  MyAnimeList does: also what you dropped or haven't finished, and what was
  started, came out or was put on your list this year. For the rest, tap what you watched.
- Fireworks you can hear, for whoever wins the podium.
- **Your card in 3D.** Tilt it, or tap one of four ways to hold it. It is saved
  and shared the way you leave it.
- **Your 3x3.** Nine favourites in a grid, filled from your scores: anime, manga,
  or characters. Drag to swap, tap to change, shuffle, share.
- **A crown.** Share card, My favourite: for the one that wins.
- **Tier lists.** As many as you want, on your profile, next to your 3x3. They
  start from your scores; drag to change them, or tap, tap, tap. The tiers are
  yours: up to ten, any name, any order, or a whole scale at once, like 10 to 1.
  Empty one and start over, with an undo. Only show 2026, a genre, or movies,
  and it says so on the picture. Save or share it.
- **Pick for me.** The dice on your plan-to-watch list. It spins, it stops, you
  watch.
- **A star on your list** shows only the scores you want, or what you haven't
  scored yet.
- **Share a link to Hiemal** from any app and it opens: AniList and MyAnimeList,
  or just a title to search for. To open tapped links too, see User Preferences.
- **Trailers on hold.** Turn it on in User Preferences, then hold a poster.
- **Your own widget.** Settings, Your widget: one show, on its poster, on your own
  picture or on snow. It joins Next Up and Watching on the home screen.
- Any page of your year can be saved or shared, not only the last one.
- `HANABI` replaces `BLIZZARD` next to the version, in letters of its own.
- Fireworks, once, in the first days of January.
- **Wrong finish dates.** Settings, Accounts & sync: finds the dates sync made up
  and takes them out, on both sites. Try it on one first.
- A few things nobody will tell you about.

### Changed

- Going from one account to the other keeps your tab, and shows the page once it
  is loaded.
- Monthly stats go back years, month by month, from the dates on your list. A `~`
  means it was worked out that way. AniList has them now too.
- Home starts closer to the bar on top.
- With only AniList, tags, priority and rewatch value are not asked for anymore:
  AniList can't keep them.

### Fixed

- **A title that is only on AniList** could change a different one, because the two
  sites count on their own. It now changes the right one, and has a page.
- **Sync no longer invents finish dates.** AniList writes down today when it is
  told something is completed and not when. Hiemal copied that to MyAnimeList as
  if it were true. Dates nobody knows now stay unknown, on both sides.
- Search suggests while you type in every section, also after you delete the
  last search with the keyboard.
- Pictures go to the share sheet from your gallery, so apps that open them later
  can still read them.
- A background picture is kept when you pick it, is bright enough to see, and is
  behind every tab.
- Friend profiles: a real page with a way back, a list whose tabs agree with
  what they show, real counts, and their picture.
- The share cards have a bigger poster and text you can read.
- Changing tab on a profile folded the header and left a big hole.
- Videos play in the app again. YouTube had started to refuse them.
- Alerts could stay behind after a local list had nothing left to watch.

## 0.1.6-alpha - 2026-12-25

Still BLIZZARD. The things that annoyed you in 0.1.5, plus new widgets.

### Changed

- **New home-screen widgets.** Next Up shows when the next episode airs, on its
  own poster. Watching is a row of posters with your progress, more of them the
  wider you make it. Both follow light and dark.
- **Onboarding starts frozen.** Touch it anywhere and the ice shatters into the
  app. Three short steps after that, and one tap to sign in.
- The anime/manga switch slides, stretches and can be dragged.
- What's new is one small card, and new users don't get it at all.
- Empty lists come with a shuttlecock.
- Adaptations are proper cards, with titles you can read.
- The support popup now says that the ice wants to be tapped.

### Fixed

- Settings was slow on some phones, going in, out and around.
- Profile scrolled at twice the speed of your finger until the header folded.
- The anime/manga switch got squished on smaller screens.
- One gap between the profile cards was three times the others.

## 0.1.5-alpha - 2026-12-25

The BLIZZARD one. Mostly about how the app feels.

### Added

- **Hiemal updates itself.** Tap once, it downloads and installs. Android asks
  you to allow it the first time. Coming from 0.1.4 you still install this one
  by hand; after that it's one tap. Your lists and logins stay put.
- **New anime calendar.** Your week in a strip at the top, the next episode with
  a countdown, and everything else on a timeline. Tap a day to jump to it.
- **New Settings.** Every tile has a small drawing that moves when you hold it.
  The version card is iced over: wipe it.
- **What's new** sheet, once after setup and once after each update.
- Finish a series and a snow crystal grows over its card.
- Tap the tab you're on to go back to the top.
- `BLIZZARD` replaces `SUPER` next to the version.

### Changed

- Animations are slower and easier to see. Tabs blur and slide, pages open into
  focus, the white pill in the nav stretches as it moves.
- Setup starts with a wipe too, and its steps slide the way you're going.
- The support popup: someone is stuck in the ice.
- New sign-in screen. No more MAL logo.
- Smaller header on the detail page, with the artwork behind the poster.
- The episode bar fills instead of jumping. Search results show up faster.

### Fixed

- The detail page kept throwing you back to the first tab while it loaded.
- The Profile tab showed an error when you weren't signed in. Now it lets you
  sign in.
- The first visit to a tab skipped its animation.
- Overflow stripes under the people cards on Explore.
- The profile chart kept spinning with reduced motion or Potato Mode on.

## 0.1.4-alpha - 2026-12-21

### Added

- **AniList support**: sign in with AniList alongside MyAnimeList, with
  separate tokens. Lists, profile stats, search/detail adapters, OAuth
  sign-in and profile links follow the active provider.
- **Two-account sync**: edit and delete on both services, merge one-sided
  entries with the newest-wins rule, auto-resume interrupted merges, and
  quick-switch between profiles. Merges still wait for explicit confirmation.
- **Profile stats share card**: open Profile -> Stats and tap the share icon
  for a live 1080px preview. Toggle profile, totals, status split, formats,
  score chart, genres, studios/authors, sources, "I liked it, they hated it"
  and monthly activity; save PNG/JPG or open the Android share sheet.
- **Potato Mode**: flat background, no blur/snow animation, shorter
  transitions and smaller image decodes for older or low-RAM phones.
- **One-time support prompt**: after five minutes of use, a single dialog
  offers to star the repo or report a bug. Dismissing it retires the prompt.
  The same dialog can be opened manually from **Settings → Support**.
- **SUPER 0.1.4-alpha**: an animated rainbow pixel `SUPER` sits above the
  version in Settings and About.
- **Frost-wipe profile switching**: switching between AniList and
  MyAnimeList shows the target service name under a frost sheet, then reveals
  the new profile without a full app restart flash.

### Changed

- **Profile header**: the pinned name row and tab strip now read as one
  opaque frosted header; scrolled charts no longer show through it.
- **Profile switch**: provider changes now rebuild the app root in place
  underneath the transition instead of calling Phoenix.
- **Version**: app version is now `0.1.4-alpha` (build +5).
- **Stat cards**: the MAL monthly card now has the same side margins as the
  other profile stat cards.
- **Stats share button**: the profile-stats share action now uses a picture
  icon, distinct from the open-profile/browser icon.
- **SUPER in Potato Mode**: the static fallback is aligned like the animated
  badge and its ticker stops under reduced motion.

### Fixed

- "I liked it, they hated it" cards no longer overflow the rail by 69px.
- AniList profile Source and Studio Distribution charts now have data.
- Manga author distribution now requests the author names from MyAnimeList
  and maps AniList staff entries.
- Concurrent AniList list reads (profile stats + list page) now share one
  request; list refreshes after an edit no longer duplicate the download.
- The support prompt buttons wrap on narrow screens instead of overflowing.
- Switching from MyAnimeList to AniList no longer leaves the old profile
  visible. Profile reads now track provider/token/revision and cached
  AniList profile data is dropped on switch; concurrent switches are guarded.
- Profile switching now guards against overlapping taps while the new root is
  built and revealed under the frost sheet.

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
