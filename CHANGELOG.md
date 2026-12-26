# Changelog – Sailwave

Package: `harbour-sailwave-radio` · License GPL-3.0-or-later

## 1.2.2-1 – Car screen (Sailplay) and reliable playback (December 2026)

### New
- Sailplay (wireless CarPlay for Sailfish OS, so far tried in one car, with wireless CarPlay): Favorites (with their groups), Station history and a search are offered on the car screen; tapping a station plays it, and the car can start Sailwave. The Jolla Store build has it too: Sailwave needs no extra sandbox profile for it. Based on a pull request by Boris Solodki.

### Changed
- Station info has a new layout: name and country as the title, logo with format, tags, homepage, play button and star next to each other; votes and details under "More". Rows without a value are left out.
- Station info: the play button is round, as in the player bar.
- Track history: a station closed or opened by hand starts normally again after its tracks were deleted.
- Station logos that take long to load (weak network) show the letters meanwhile instead of an empty space.
- Track history: tapping a track no longer moves the station to the top and no longer scrolls; the playing station is marked.
- Search on the start page: the most popular stations first among the names that start with (or contain) the text.
- Settings with icons and short summaries, "About Sailwave" with the version as an entry of its own.
- Backup and sync: "Sync now", the time of the last sync and "Remove account".
- "Popular genres" no longer lists countries, regions and languages.
- The expanded player bar shows the country instead of the title that is listed right below.
- Sharper logos for stations without one of their own, and plain arrows on all sections that fold.
- The track history is always sorted and at the top when it is opened.
- Titles of earlier days show the day in the short track lists, and the time stays readable next to a long artist.
- The station's own announcements ("Livestream") are no longer recorded as tracks.

### Fixed
- Play on the lock screen or the headset key starts the station at once while Sailwave is reconnecting.
- Player bar: letters such as g and j are no longer cut off, and the country is also shown for a station started from the track history.
- Track history: covers no longer touch each other.
- Landscape: the player column no longer covers the right margin of the pages.
- After a change of title, the cover of the previous song is no longer shown.
- A long title in the player bar no longer runs out of the bar after a short one.
- WebDAV servers that send no ETag no longer ask about a conflict at every change.
- After a phone call or an announcement of the car, Sailfish resumed the paused stream, which had gone stale: playback failed with "Internal data stream error". Any resume now joins the live stream again, as if the station had just been opened.
- Reconnects did not reconnect: setting the same stream address again kept the broken player, so the three attempts failed the same way. They now open the stream anew, after 2, 4 and 6 seconds.
- A paused stream that fails (paused by the user, a call or another player such as a podcast app) no longer starts playing again behind the other player.
- A station that ends because its server closes the connection is reconnected; before, it just went silent.
- Stations that play but report a stalled stream all the time (e.g. ORF Ö3) are no longer reconnected again and again and then stopped.
- A stream that goes silent although the player still reports "playing" is noticed after 10 to 15 seconds and opened anew.
- Tapping the station that is paused or has failed opens the stream anew; a new stream address from radio-browser.info is kept for reconnects and resumes.
- The sleep timer also works when it ends during a phone call: the radio stays off afterwards.
- A reconnect no longer pauses another player that was started in the meantime.
- WebDAV sync: a change made during a running upload is uploaded as well. A server that redirects to another address is reported instead of showing a success without an upload, and the password is no longer sent to the other address. Closing the app while restoring or merging can no longer lead to the server file being overwritten without asking.
- Changes made while WebDAV or its automatic sync is off are uploaded when it is switched on.
- "Merge both" checks the server file like every other backup.
- When favorites cannot be saved on the device while restoring or merging, a message says so and the server file is no longer overwritten without asking.
- After a reinstallation the favorites file in Documents/Sailwave is kept as a saved backup instead of being overwritten by the first new favorite.
- Nextcloud sign-in in the browser works for installations in a subfolder.
- Search and "Top stations for you" get the most popular matching stations from the server, not the first ones in the alphabet.
- The heart saves all details of a station; those missing (e.g. for a station started from a history) are loaded from radio-browser.info.
- Station names, track titles and homepages are shown as plain text; only web addresses open in the browser.
- While Sailwave is reconnecting, the play buttons in the app show "pause": a tap ends the attempts (before, it started the station at once).
- Deleting several favorites saves a backup state first, as deleting a group with its favorites does.
- A group name exists only once: "New group" with an existing name opens that group (groups with the same name were merged when a backup was restored).
- If the saved WebDAV password cannot be read, nothing is sent to the server with an empty password; the changes are uploaded later.
- Restoring no longer waits forever for an answer from radio-browser.info, and the Nextcloud sign-in no longer stops when a request gets no answer.
- "Delete tracks of this station" no longer deletes the tracks of another station with the same name.
- Logos that could not be loaded without a network are tried again when it is back, also on the lock screen.
- Advanced search: "100+" when there are more results than shown, and no outdated language suggestions after changing the country.
- Backup and restore pages: rows grow with a large system font.
- Privacy texts corrected (Sailplay, track history in saved backups).
- Log lines `[Stream]` (debug level) describe pauses, reconnects and station changes (never a stream address).

## 1.2.1-1 – Bugfix (November 2026)

### Fixed
- No sound after resuming: after several hours with many pauses the app could show the station as playing without any sound until it was restarted. Resuming now connects to the stream again (reported on GitHub for 1.1).
- Favorites repair a dead logo: when the saved logo no longer loads, the current logo and homepage from radio-browser.info are taken over. Before, a favorite kept the logo address from the day it was saved, even when it no longer worked.
- The current station gets the refreshed logo too, without playing it again.
- A station whose own logo fails late (e.g. ROCK RADIO SI) no longer shows an empty light tile in the lists.
- Manage favorites shows the country names in the app language.
- The page for a sync conflict with the WebDAV server opens again (it could not be loaded in 1.2).

### New
- Hint under the WebDAV address when it uses plain http (password and backups can be read on the way).

## 1.2-1 – Usability and unified design (November 2026)

### Usability and unified design
- Same controls as in Sailcast and Sailfeed: one button style, subtle arrows on rows that open a page, unified hint texts and messages (several messages stack, a tap hides them).
- Clear settings: short main page with summaries and sub-pages Playback, Discover, Backup and sync, Privacy. Redesigned About page.
- Neighbour pages are named under the page title. The page title stays visible and no longer jumps.
- Calmer lists: the playing station is highlighted, logos on a faint plate, cleaner names and tags.
- Player bar: larger icons, swipe up/down to open and close. Sleep timer 5 to 60 minutes or an own time.
- Station info with tiles for votes, plays and format.

### New
- Nextcloud: sign in in the browser, no typing of user name and password; the app gets its own app password.
- Backups: they contain the track history, show their reason and can be deleted one by one (the 10 newest manual ones are kept). When restoring, stations that are gone from the station database are looked up again.
- Advanced search: "Advanced" chip, result count while typing and after a tap on a filter chip ("100+"), filters as chips, "Clear filters".
- Start page: "Last heard" row, faster top stations.
- Favorites: choose the stations when creating a group; fold handles as in Sailcast.
- Track history: "Play" and "Show station" in the menu, recording can be switched off per station, text-only stations are not recorded.
- Starting a station pauses other players that are playing, e.g. a podcast.

### Fixed
- A pause is no longer undone by a pending reconnect.
- The WebDAV password is no longer lost after a restart.
- Empty rows on the start page right after the start.
- The search keyboard no longer closes while typing.
- Backups are written safely and checked before restoring; favorites are not all marked as missing after an empty server answer.
- Station logos look the same everywhere and work on every ambience and album cover: transparent logos (e.g. Radio Aktual) sit on a light tile (a dark one for very bright logos), logos that fill their square (e.g. SRF) get the same rounded corners; the badge on the album cover and on the lock screen image uses the same tile.

## 1.1.1-1 – Bug fix (November 2026)

- Fix: with a large system font, lists, headings, the player bar and the favorite tiles no longer overlap – they grow with the font size.
- Advanced search: long selections (genres, countries) start at the left and fade out.
- Refined app icon with more depth.
- English plural forms ("1 favorite", "2 favorites").

## 1.1-1 – October 2026

- New package name harbour-sailwave-radio – favorites and settings are kept.
- Landscape: player panel on the right with large previous/play/next buttons.
- Favorite tiles: large tiles as an extra page left of the start page – always or only in landscape.
- Lock screen, headset and car controls: the package installs Amber.Mpris, which was missing on some devices.
- Next and previous also work while paused and only appear when there is another favorite.
- Setting renamed to "Stay within favorite group"; its value is kept after a restart.

## 1.0.1-1

- Next and previous favorite on the lock screen (and headset/car), setting to stay within the favorite group.
- WebDAV: the bare server address of a Nextcloud is enough.

## 1.0-1

First public release.
