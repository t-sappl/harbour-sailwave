# Sailwave – Roadmap

Open items and plans. Architecture and design decisions are in [`DESIGN.md`](DESIGN.md), tests in [`TEST-PROTOCOL.md`](TEST-PROTOCOL.md).

## Version 1.1 – released (October 2026)

- [x] **Package name `harbour-sailwave-radio`** with a transitional `harbour-sailwave` for OpenRepos users (see DESIGN 10b)
- [x] **Screenshot** `landscape-tiles.png` (tiles + player panel in landscape) for README, Jolla Store, OpenRepos
- [x] **Lock screen / car controls:** `Requires: qml(Amber.Mpris)`, next/previous also while paused
- [x] **Landscape:** support landscape on all pages (1.0 is portrait only; requested by users, e.g. for use in the car) – player panel on the right (see DESIGN 5a), tested
- [x] **Favorite tiles:** large favourite tiles as an extra ring page, setting off / always / only in landscape + open when turning (see DESIGN 5b), tested

## Version 1.1.1 – bugfix (November 2026, included in 1.2)

- [x] **Large system font:** rows, headings, the player bar and the favorite tiles grow with the font size (forum report: overlapping rows with a large font) – see DESIGN 10c
- [x] **Advanced search:** long filter values (genres, countries) start at the left and fade out instead of losing their beginning
- [x] **App icon:** more depth, no rim (see DESIGN 10)
- [x] **English plural forms:** new `translations/harbour-sailwave-radio-en.ts` ("1 favorite / 2 favorites"); the other languages already had them since 1.0

## Sailplay car screen and stream fixes (PR #2 by Boris Solodki, test build – not released)

- [x] Car screen with Sailplay: Favorites (with groups), Station history, search; tap plays (`src/sailplaybridge.*`, `sailplay-sdk/`, DESIGN 10f)
- [x] Stream fixes from the PR: resume by the system (call, car announcement) joins the live stream again; reconnects reopen the stream after 2/4/6 s; a paused stream that fails does not start playing again (DESIGN 9)
- [x] SDK files replaced by the unchanged ones from Sailplay (23 Dec 2026) with `setBroadcastSignals(true)`
- [x] Test build: PRIVACY section, README line, test cases in TEST-PROTOCOL section 51
- [x] Car search finds stations of the station history by tag too (tags are stored with the history, DESIGN 10f)
- [x] Fixes of the full code review of 25 Dec 2026 (sync, reconnect, search order, privacy texts, plain text; DESIGN 9 "Review fixes")
- [x] Second review (only these fixes): call and sleep timer, pending changes with the sync off, needless conflict pages, retries after early stream ends
- [x] Known small issues from the reviews (reconnect can be cancelled, "playing" mark in the car by address, timeouts for the Nextcloud poll and for restoring, unreadable WebDAV password, backup state before deleting several favorites, unique group names, complete data for new favorites, advanced search, tracks by station id, row heights, logos after being offline, dead code)
- [x] **Third 1.2.2 test build** (review of the second build and UI review): lock screen "play" during a reconnect, logos after flight mode, merge with a waiting backup, fold arrows, quick search by popularity, track history without jumping, player bar, "Popular genres", station info layout, settings, backup and about pages, sharper logos. Device tests: section 54
- [x] **Review of the third build** (2 medium, 7 low): fixed in the fourth 1.2.2 test build, tests 54.20–54.24 (servers without ETag only partly, see below)
- [x] **Fifth 1.2.2 test build** (review of the fourth build, UI review round 4): "Remove account" at once also during a sync, servers without ETag, older titles from a merge, track history sorted and at the top before it is opened, player panel in landscape, station announcements, station info (arrows, star, "More" with a large font), day of older titles, no cover of the previous song, "latin". Device tests: 54.20, 54.21, 54.24 to 54.35
- [x] **Review of the fifth build** (8 findings, 2 of them new in the track history): fixed in the sixth 1.2.2 test build, tests 54.36–54.39
- [x] **Review and screenshots of the sixth build** (9 points): fixed for the seventh 1.2.2 test build, tests 54.34, 54.38, 54.40 to 54.43
- Not planned: false conflict when the request right after an upload fails on a server without ETag (rare, nothing is lost)
- [x] **Eighth 1.2.2 test build:** playback watchdog (sound gone while the player reports "playing", DESIGN 9) and round play button on the station info page. Device tests: section 56
- [x] **Ninth 1.2.2 test build:** streams that stay "Stalled" but play are no longer reconnected (ORF Ö3, DESIGN 9); letters while a logo loads slowly. Device tests: 56.18 and section 57
- [ ] Nothing on the screen shows that a stream is buffering or being reconnected (`isBuffering` is not used anywhere): decide whether the play button gets a busy indicator
- [x] **Review of the seventh build** (2 minor findings), fixed in the tenth 1.2.2 test build:
  - Track history: the choice "opened/closed by hand" is forgotten where the station disappears (deleted, cleared, or gone and back while the page is not visible)
  - "Merge both" on a server that names no version: uploads are no longer blocked after an error while adding the stations
- [x] **Review of the ninth build:** earlier hangs no longer count after 30 s of good playback. Tests of the tenth build: 57.10, 57.11 and section 58
- [x] **Eleventh 1.2.2 test build:** after a database error while restoring or merging, the server file is no longer replaced without asking, and a message is shown. Tests 58.6 to 58.10
- [ ] Chum: spec block (with AI rating) and `_service` are prepared, screenshots renewed. Still open: trial build in the own OBS project after the 1.2.2 tag, submit to `chum:testing`, line in the README after acceptance
- [ ] Idea for a later version: when the listed logo of a favorite is too small (e.g. 32 px), look for a larger one on the station's website (`apple-touch-icon`, `icon` with sizes) and store the result. Contacts the station's website directly: update PRIVACY.md, README and "Data sources". Not Google for all small logos: it only knows the domain, so stations of a broadcaster would get the broadcaster's logo
- [ ] Later, low: favorites page rebuilt during a drag; answers arriving after the restore/backup page was closed; duplicate servers in `ServerPool`; D-Bus polling while idle
- [ ] **Tests on the device** (sections 51 to 54 and 56 to 58: stream scenarios first, then Sailplay on the phone with the SDK client, then a car if one is available)
- [x] **Decision (26 Dec 2026):** the car screen ships without the "experimental" label. 51.1–51.25 are still wanted before the release; the car tests 51.26–51.31 are not required
- [ ] PR answered on 26 Dec 2026; test build to its author for a test in the car
- [ ] Release as 1.2.2 (version set in the test build of 25 Dec 2026): the commits of the PR stay as they are, own changes on top, so the PR shows as merged
- [ ] Later: the car list shows the stored favicon of a favourite; a dead one gives the initial (see "refresh favicon" idea in 1.2.1)

## Version 1.2.1 – bugfix – released (15 Nov 2026)

- [x] **No sound after resuming** (GitHub report on 1.1: after several hours with many pauses the app showed "playing" without sound until a restart): resuming now reconnects the stream (see DESIGN 9). Tests: section 50. Ask the reporter whether 1.2.1 fixes it.
- [x] **Favorites repair a dead logo** with the current logo and homepage from radio-browser.info – only when the stored logo does not load (dead favicon of ORF Radio Kärnten). Tests: section 50.
- [x] **Also refreshed: the current / last played station** (build 130) – gets the new logo data without being played again.
- [x] **Sync conflict page did not open** (missing import since 1.2, "Could not load page"; build 131).
- [x] **Empty light logo tile** in the start page rows for ROCK RADIO SI (dead favicon, Google fallback works in "Last heard", player bar, station info). Log of 131: logic right, the layer for the rounded corners kept an old frame; build 132 rebuilds the layer when the logo changes (test 50.23 OK). Diagnosis removed in build 133.
- [x] **Favorites page: localized country names** (the row lacked the `countrycode` role, the English name of radio-browser was shown). Role pattern of 127b checked on the favorites page and the track history: otherwise fine.
- [x] **Hint for WebDAV over http** under the URL (password and backups readable on the way).
- [x] **Release** (15 Nov 2026)
- [ ] Answer the GitHub report about the missing sound, if not done yet
- [x] Watchdog "playing but position does not advance" (the problem came back; 1.2.2, see below)

## Version 1.2 – released (13 Nov 2026)

OpenRepos, GitHub release `v1.2`, Jolla Store submitted. Tests: TEST-PROTOCOL sections 35–49, all OK; open only 33.11 (Storeman after publishing).

### Built since 1.1.1 (all done, see DESIGN and CHANGELOG)

- [x] **Usability update** (blind test of 7 Nov, v116–v120): neighbour line, Settings start page, Backup and sync page, "Advanced ›" chip, playing station marked, hints, texts (details below)
- [x] **Code review fixes** (v122, REVIEW-121.md): pause is not undone by a reconnect, backup states are not overwritten, no "missing" marks after an empty answer, partial search results are not cached, safe backup writing and checked restore
- [x] **Pausing other players** over `Nemo.DBus` (v127, code of Sailcast 292). The earlier `MprisOthers.qml` (`MprisManager`) never loaded on the device, so this is the first time it really exists
- [x] **Header repair** on the ring pages (v125e: strict check after each activation; v125f: scroll formula via `headerItem.y`). Root cause not understood
- [x] **Backup and restore:** reasons shown, single backups deletable, manual backups limited to 10, track history inside saved backups, lost stations found by stream URL or name + country
- [x] **Sleep timer** as in Sailcast (5, 10, 20, 30, 45, 60 min) plus "…" for a manual time
- [x] **New group:** Accept active at once, then a picker for the stations (All/None, "now in X")
- [x] **Advanced search:** result bar with count ("100+"), also after a chip tap; filters hidden while typing; "Clear filters"; limits and language/country fixes
- [x] **Track history:** station menu (Play, Show station, Do not record / record again, Delete tracks of this station); text-only stations (SRF4) are not recorded
- [x] **Player bar:** swipe up/down to open and close
- [x] **Start page:** rows with a fixed role set (empty rows after the start), top-station tag weights computed once

### Done for the release (kept for reference)

- [x] **Built in 128: Nextcloud sign-in in the browser (Login Flow v2)** for WebDAV (`src/nextcloudlogin.*`, button in Settings → Backup and sync). Tests: section 46 (all passed on the device, 128c).
- [x] **Built in 128d: start page header without a jump** (header grows after the start, `_topPinned`). Tests: section 47 (passed on the device).
- [x] **Built in 128e: design alignment with Sailcast 293** (ActionPill instead of Button, Nextcloud wait state, MessageBanner, RingHint backing). Tests: section 48.
- [x] **Built in 128h: station logos as tiles that work on every ambience and cover** (list, cover badge, lock screen). Tests: section 49.
- [x] **Device tests** 41.1–41.13 (history in the backup, lost stations).
- [x] **Harbour check (11 Nov, build 128d, all three architectures OK):** `Secrets` permission, `Sailfish.Share`, `Nemo.DBus` (spec has no `Requires` for it, as in Sailcast)
- [x] **README screenshot** `screenshots/landscape-tiles.png`
- [x] **STORE.md, README, PRIVACY** brought up to the state of build 128d (11 Nov); the sentence about the headset key was removed (untested, Sailfish routes the key).
- [x] **Final check:** version 1.2 in spec and `appVersion` (equal), translations de/es/fr complete, CHANGELOG and `%changelog` complete
- [x] **Release** (13 Nov 2026)
- [ ] (optional, device) mini-player marquee start; second blind round with screenshots (broken favourite with "Find alternative", first start without favourites, running sleep timer, selected filter chip, bottom of Settings, backup dialog, info page with tags)
- [ ] **Watch:** header fault (root cause unknown; if it comes back: what was done just before, `journalctl -b | grep "Sailwave scroll"`); empty rows after the start (cause not confirmed, test 45; `FavoritesPage` and `TrackHistoryPage` checked in 1.2.1)

### Postponed (after 1.2)

- [ ] **Headset key with two active players:** Sailfish routes the key to one "current" player (seen 11 Nov: key went to Sailcast while Sailwave was playing; Sailcast then paused Sailwave by its own rule). Same behaviour is possible with any MPRIS app; decide later whether Sailwave needs its own rule.

- [ ] Create the track history and advanced search pages only at the first swipe (about 210 ms less at start-up); only after the header fault stays away
- [ ] Rest of the performance list: large radio-browser responses (parsing up to ~100 ms on the UI thread: request fewer fields/rows), the extra scoring run triggered by `onOrderFrozenChanged`, measure start-up before/after (QML profiler, test 21.6)
- [ ] Advanced search: review the search logic from experience – how genre, language and country filters are combined, "All genres/languages must match", sorting (needs observations from daily use)
- [ ] Corrections to radio-browser.info (station data such as homepage, logo): first find out why Shortwave removed this feature and how to confirm and check the data
- [ ] Start page: station history lists favourites too (a favourite can show up in its group and in the history) – decide after some use; the sections (groups, history, top stations) look alike
- [ ] Play stations directly on the favourites page (needs another way to show playback there)
- [ ] From the code review, on purpose not done: request timeouts for searches (no timer in the JS library), scrolling when a filter section collapses, the low-priority list in REVIEW-121.md

### Usability update 1.2 – details

- [x] **Usability update 1.2 (from the blind test of 7 Nov 2026, build 115)** – done in v116, to be tested on the device (TEST-PROTOCOL 35). Sources: usability audit, a blind reviewer, Gemini (two runs), Sailcast as a pattern library:
  1. [x] Neighbour line under the title of the four ring pages ("‹ Name" / "Name ›", tappable, as Sailcast)
  2. [x] Settings: short start page with four entries and live summaries (Playback, Discover, Backup and sync, Privacy), About + version at the bottom
  3. [x] Own "Backup and sync" page: "Back up now", "Back up and share …", "Restore …", last backup, WebDAV moved there
  4. [x] Advanced search: "Filters" chip (as "More options" in Sailcast; the funnel icon was tried in v116–v118 and dropped in v119: too big and bright); explaining text before the first search
  5. [x] Playing station marked in lists (accent colour + background band)
  6. [x] Manage favorites: visible "New group" entry; one-time hint "Press and hold a station for more options"
  7. [x] Texts: "Top stations for you", "plays" instead of "clicks"; landscape: previous/next 20 % larger
  - [x] Polish after the second review (7 Nov, v117, not built yet): quieter (i), tag filter, faint logo plate (variant 2; variant 3 = plate only for transparent logos, if it looks bad), station info like the Sailcast podcast page (tiles, vote button), Sailcast-like player bar buttons, About like Sailcast, landscape heading margin
  - [x] Advanced search active filters as chips + "Clear all"; start page "Last heard" row (v117)
  - [x] About: copyright once, richer text, "Thanks"; Settings: section headers and shorter texts (v118, not built)
  - [x] Track history headings left-aligned next to the logo (v118, not built); placeholders for missing covers rejected
  - [x] Filter field in the open filter named per kind ("Filter genres" ...; a merge with the station search is not possible: it narrows the chips, the top field searches stations); note under "Popular in this country"; message when a favourite is added (v118, not built)
  - Already existing, not changed: remaining sleep-timer time (SleepBadge; missing in the screenshots only because no timer was running), single track-history entries can be deleted, German translation exists
  - "Select" on Manage favorites stays "Select" (it is multi-select-delete, not move)
  - Later done: "Clear filters" (v126). Checked, nothing to do: the note under "Popular in this country" and the message naming where a favorite went exist already. Open: check of the mini-player marquee start (the cut title in the screenshot was the marquee mid-scroll)
  - **For a second blind round** (screenshots missing): broken favourite with "Find alternative", first start without favourites, running sleep timer, selected filter chip, bottom of Settings, backup dialog, info page with tags

## Later / ideas

- [ ] See "Postponed" above

## Known issues

- Headset buttons with two media apps (e.g. Sailcast) running: after a pause, the play button may start the other app – Sailfish OS decides which player gets the buttons. Keep watching.
- Headset "next" occasionally went to the previous favorite in a test (cover and lock screen were correct) – probably the earbud gesture (triple instead of double tap). Keep watching.

- Favourites page: dragging the bottom favourite occasionally fails the first time (not reliably reproducible).

