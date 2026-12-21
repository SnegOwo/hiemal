# AniList + dual-account test plan

Quick, repeatable manual checks for the AniList and dual-account work. Use
your own MAL and AniList accounts; live edits hit both accounts, so restore
any test entry afterwards.

## 0. Automated checks (5-8 min)

Run from the repository root:

```powershell
flutter analyze            # expect 0 errors (warnings/infos are pre-existing)
flutter test --concurrency=1   # expect all pass, 1 skipped (opt-in live test)
flutter build apk --debug
```

Optional live adapter check (public AniList data, no login):

```powershell
$env:ANILIST_LIVE_TEST='1'; flutter test test\anilist_live_test.dart
```

Pass: 0 errors, full suite green, APK builds. The opt-in live test maps a real
public profile/list and checks sorting, status filtering and trending.

## 1. Install / migration (2 min)

- Install over the old debug build (`adb install -r ...`). Already signed in to
  AniList from the previous build → app must open signed in (legacy token
  migration), list intact.
- Settings → Accounts & sync shows MyAnimeList (not connected) and AniList
  (connected, active).
- Toggle **Keep both lists in sync** off/on; restart the app; the toggle
  persists.

## 2. Single-account regression — AniList active (5 min)

- [ ] Profile opens without restart; top-only tab "Profile" is left-aligned.
- [ ] Profile stats show the list-derived hero numbers; change one entry's
      score and confirm the mean updates **without restarting**.
- [ ] Open-in-browser in the profile stats header opens
      `https://anilist.co/user/<name>` (NOT a MAL URL).
- [ ] MAL-only profile tabs/sidebar entries are hidden (Friends, Clubs, About,
      Favorites, History); monthly/history card hidden.
- [ ] Add/edit anime and manga from the detail sheet; verify on AniList; verify
      status, score, progress, volumes, notes, dates, rewatch/repeat, delete.
- [ ] List counts and filters update; restart keeps everything.
- [ ] Search/detail pages still load (MAL/Tenrai content pipeline).

## 3. Single-account regression — MAL active (5 min)

- [ ] Sign in with MAL (disconnect AniList or add MAL then Set active).
- [ ] List, add/edit/delete, detail status and tier-2 pages behave as before.
- [ ] Profile stats hero has a little more space around the monthly card and
      charts than before; monthly card appears when MAL history exists.
- [ ] Open-in-browser on the profile → `https://myanimelist.net/profile/<name>`.
- [ ] MAL-only tabs (Friends/Clubs/About/Favorites/History) are visible again.

## 4. Dual-account core (15-20 min)

- [ ] Connect the second account from Settings → Accounts & sync **without
      logging out the first**. Browser consent returns to the app.
- [ ] After the second account connects, a **Merge both lists?** dialog
      appears. "Not now" must leave both lists unchanged; "Merge lists" starts
      the two-way merge. Turning sync on and pressing **Sync now** should show
      the same confirmation.
- [ ] Both cards show connected; one shows active; "Keep both lists in sync" is
      ON by default.
- [ ] First merge runs (or press **Sync now**):
  - entry present only on MAL → appears on AniList;
  - entry present only on AniList → appears on MAL;
  - same MAL id on both with different fields → field set with the newer
    `updated_at` wins (test both directions by editing one side's entry later).
  - progress text finishes. Entries with no accessible AniList match (missing
    or adult) are reported as skipped; the sync should not stay dirty for
    them. A large merge can take minutes: it should pause for AniList's
    Retry-After and continue by itself. Force-close the app mid-merge and
    reopen it: the already-confirmed merge should resume without another popup.
- [ ] Top-bar switch pill (`MAL`/`AniList` + swap icon) and profile-header
      **Switch** pill appear only with both accounts connected.
- [ ] Tap switch (top bar, profile pill, Settings → Set active):
  - visible list/profile changes to the other account;
  - token stays connected for both;
  - restart remembers the active profile.
- [ ] Dual write: while active MAL, edit an entry's status/progress/score;
      check the same entry on AniList. Repeat while active AniList and check
      MAL. Both sides match field-for-field.
- [ ] Delete an entry while both are connected → gone from both.
- [ ] Set "Keep both lists in sync" OFF: an edit changes only the active
      account; switch still works; no writes to the other side.
- [ ] "Show quick switch buttons" OFF: top-bar and profile pills disappear;
      Settings → Accounts & sync controls still switch/connect/sync.
- [ ] Failure/repair: edit while the phone is offline (or one service is
      blocked), then reconnect and wait for the next app start / press Sync now.
      The missed side catches up from the newer timestamp.
- [ ] Log out while both are connected → only the active account disconnects;
      the other becomes active. Log out again → onboarding/signed-out.

## 5. Profile links & polish (3 min)

- [ ] AniList active: profile open-in-browser dialog text shows an
      `anilist.co/user/...` URL; MAL edit/gender buttons are not shown.
- [ ] User list/page and full user profile open-in-browser follow the active
      provider too.
- [ ] Settings → Accounts & sync: cards, sync toggle, switch-button toggle,
      progress text and back arrow look right at 320-400dp width and in tablet
      split layout (no overflow).
- [ ] Settings → Performance: Potato mode switch + back arrow; no overflow.
- [ ] Dark and light themes: new cards/buttons readable, no hard-coded bright
      surfaces on the wrong theme.

## 6. Potato Mode (5 min)

- [ ] Toggle ON in Settings → Performance → app restarts.
- [ ] Background is flat (no decoded background image/grain); blur/snow
      animation and long transitions are gone/shortened; images are softer but
      not unusable; app stays signed in and lists work.
- [ ] Toggle OFF → normal background/animations return.
- [ ] Low-RAM suggestion: on a low-RAM Android device or an emulator reporting
      `ActivityManager.isLowRamDevice == true`, the first Home visit shows
      "Enable Potato Mode?" once; "Not now" is remembered.
- [ ] Restart/token/login flows still work in potato mode.

## 7. Performance comparison (10-15 min, optional)

Measure **before** turning potato on and again with it on, same build, same
network/account state:

```powershell
adb shell am force-stop com.sneg.hiemal
adb shell am start -W -n com.sneg.hiemal/.MainActivity     # cold start ms
adb shell dumpsys gfxinfo com.sneg.hiemal reset            # scroll script, then:
adb shell dumpsys gfxinfo com.sneg.hiemal                   # jank/frames
adb shell dumpsys meminfo com.sneg.hiemal                   # PSS after the same flow
```

Use one fixed script: cold start → list scroll ×5 → open detail → back →
profile → switch profile ×2 → open anime list. Record p50/janky frames, cold
start and PSS in `work/anilist-perf-<date>.md`. Treat the emulator as a
relative/directional signal, not phone numbers.

## 7. 0.1.4-alpha feedback pass (10 min)

- [ ] Profile -> Stats -> share icon: preview is live; every available chip
      toggles its section. Save produces a full-height 1080px PNG in
      `Pictures/Hiemal`; Share opens the Android share sheet.
- [ ] Manga stats now include Authors (MAL author names and AniList staff);
      anime stats no longer show empty Source/Studio Distribution graphs.
- [ ] "I liked it, they hated it" rail shows titles/genres without the yellow
      bottom-overflow stripe.
- [ ] Pinned profile header stays one opaque frost surface while scrolling;
      charts no longer show through the name/tab rows.
- [ ] Switch profile from the top bar: the frost sheet names the target
      service, lands on the new profile's list, and there is no Phoenix
      restart flash.
- [ ] Settings version card: `SUPER` sits above `0.1.4-alpha`, in a pixel
      font with a visibly moving rainbow wave; About shows the same badge.
- [ ] Star/bug prompt: appears once after five minutes, buttons fit on a
      narrow screen, Star opens the GitHub repo, Report opens the Tally form,
      and a restart after dismiss does not show it again.
- [ ] Add an AniList entry, return to the list: no long blank skeleton; the
      list reload shares its fetch with profile stats and does not download
      the full list twice.

## 8. Known limits to expect (do not report as regressions)

- AniList entries without `idMal` cannot be written through the MAL-id path.
- A large first merge into AniList takes minutes: AniList media ids are
  batch-resolved, then entries are paced at ~1 s each and 429 waits for
  Retry-After. AniList may not expose adult-flagged entries to the
  authenticated lookup (e.g. Yosuga no Sora); MAL entries missing from
  AniList or adult-only are skipped and reported. Imported AniList entries
  carry fresh timestamps, so newest-wins can write them back to MAL on a
  later merge and refresh MAL timestamps.
- A deletion made *outside* the app is re-added by the next merge (one-sided
  entries are added, not deleted).
- Manga "Days Read" is always `?` (AniList has no reading time).
- MAL custom tags/priority/rewatch value are not mapped to AniList.
- `POINT_100` scores can round when shown as MAL 0-10 ints.
- Profile hero numbers refresh from list data when AniList statistics are
  empty; an external edit may need a profile reopen/restart to re-fetch.

## Order / ETA for a tester

1. Automated checks + install: 10 min
2. Sections 2 + 3: 10 min
3. Dual-account core: 20 min
4. Polish + Potato: 10 min
5. Optional perf comparison: 15 min

Total ≈ 45-60 min for a full pass, ~20 min for a smoke pass (sections 0, 2,
4 first half, 5).
