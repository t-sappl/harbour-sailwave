<p align="center">
  <img src="icons/172x172/harbour-sailwave-radio.png" width="120" alt="Sailwave icon">
</p>

# Sailwave

**Internet radio for Sailfish OS** – thousands of stations from the community database [radio-browser.info](https://www.radio-browser.info), in a native Silica interface.

![Sailfish OS](https://img.shields.io/badge/Sailfish%20OS-5.x-blue) ![License](https://img.shields.io/badge/license-GPL--3.0--or--later-green) ![Qt](https://img.shields.io/badge/Qt-5.6-41cd52)

<p align="center">
  <img src="screenshots/start-page.png" width="19%" alt="Start page">
  <img src="screenshots/player.png" width="19%" alt="Player bar with sleep timer and track history">
  <img src="screenshots/track-history.png" width="19%" alt="Track history">
  <img src="screenshots/advanced-search.png" width="19%" alt="Advanced search">
  <img src="screenshots/settings.png" width="19%" alt="Settings">
</p>

More: [station info](screenshots/station-info.png) · [app cover](screenshots/cover.png) · [lock screen](screenshots/lock-screen.png) · [restoring a backup](screenshots/backup.png) · [landscape mode with favorite tiles](screenshots/landscape-tiles.png)

## Features

- **Discover** – top stations scored by your listening profile (favorites, history, current station, home country), station history, quick search
- **Advanced search** – free text plus genre, language and country filters that expand right on the page, audio quality and sorting
- **Favorites** – user-named groups, reorder by drag and drop (also across groups), a dedicated management page, reachability check with "Find alternative" for streams that stopped working
- **Backup and sync** – automatic JSON backup in `Documents/Sailwave` with the last five states; manual backups with date and time (JSON or M3U playlist) on the device, shared via the system's share menu or on a WebDAV server (e.g. Nextcloud); restore from the JSON backups (replace or add missing; M3U is export only); optional automatic sync via WebDAV with conflict handling
- **Track history** – grouped by station, searchable, with album covers, album and genre from the iTunes Search API (optional)
- **Station info** – details, votes and clicks, homepage correction, similar stations (by tags, or by the genres a station plays)
- **Landscape and car** – in landscape the player moves into a panel on the right with large previous/play/next buttons; optional favorite tiles with large station logos (always, or only in landscape)
- **Car screen** – with [Sailplay](https://github.com/0312birdzhang/harbour-sailplay) (wireless CarPlay / Android Auto) the car lists your favorites (with groups) and station history, can search them and starts a station; so far tried in one car, with wireless CarPlay
- **Keeps playing** – a stream that drops out, ends or goes silent is opened anew; after a phone call the radio joins the live stream again
- **Player** – global player bar with sleep timer (fade out), app cover with actions (play/pause, next favorite in the same group), lock screen / MPRIS with cover art and next/previous favorite (also from a headset or car)
- **Sailfish native** – Silica components, adaptive colors following the ambience, pulley menus, remorse countdowns for every delete action
- **Languages** – English, German, French, Spanish

## Installation
The package is called `harbour-sailwave-radio` since version 1.1 (up to 1.0.1: `harbour-sailwave`). Installed from OpenRepos, the old package updates to the new one by itself; favorites and settings are kept.

- **OpenRepos**: [Sailwave on OpenRepos](https://openrepos.net/content/tsappl/sailwave)

You can also use [Harpoon](https://github.com/JuhaniLehtimaeki/Harpoon), which
installs apps straight from their releases and keeps them up to date. In
Harpoon, choose "Add app" and scan this code, or enter
`https://github.com/t-sappl/harbour-sailwave`.

<img src="screenshots/add-to-harpoon.png" alt="QR code to add Sailwave to Harpoon" width="180">

Take updates from one place only, OpenRepos or Harpoon, so the two do not replace
each other's package.

Planned:
- **Jolla Store**

## Permissions

Sailwave runs sandboxed (Sailjail) and only asks for:

| Permission | Why |
|---|---|
| Internet | Station data, streams, album covers |
| Audio | Playback, lock screen controls (MPRIS) |
| Documents | Favorites backup and M3U export in `Documents/Sailwave` |
| Downloads | Choosing a backup file from Downloads when restoring (e.g. one received by mail) |
| Secrets | Storing the WebDAV password encrypted in the system's secure storage (Sailfish Secrets) |

## Privacy

Sailwave has no account, no tracking and no ads, and the developer runs no server – no data from the app reaches the developer. The app contacts these services directly from your device:

- **radio-browser.info** – station data; a click is counted when a station is played, and votes are sent when you vote (or automatically when saving a favorite, if enabled).
- **The radio stations** – streams and station logos are loaded from the stations' own servers.
- **Google favicon service** – only for stations without a usable logo: the domain of the station's homepage is sent to get its icon (can be turned off in the settings).
- **iTunes Search API (Apple)** – if "Song details from iTunes" is enabled, the title and artist of the current song are sent to look up the cover, album and genre.
- **ipapi.co / api.country.is** – to detect your home country from your IP address, unless you set it in the settings.
- **Your WebDAV server** – only if you set one up (manual backups and optional automatic sync; for Nextcloud you can sign in in the browser, Login Flow v2, and the server hands the app its own app password). The password is kept encrypted in the system's secure storage (Sailfish Secrets), not in the app's database.
- **Sailplay (car screen)** – no online service: Sailwave offers your favorites, station history and the current title on the phone's session D-Bus while it runs; Sailplay shows them in the car.

Album covers and station logos are cached on the device; "Clear cache" in the settings removes them. Details: [`PRIVACY.md`](PRIVACY.md).

## Building

Requirements: [Sailfish SDK](https://docs.sailfishos.org/Tools/Sailfish_SDK/) with Qt Creator.

1. Open `harbour-sailwave-radio.pro` in Qt Creator.
2. Choose a Sailfish OS build target (e.g. aarch64 or armv7hl).
3. Build and deploy as RPM to a device or the emulator.

Notes:
- After adding or changing C++ classes, run "Clean" and qmake.
- Starting the app from Qt Creator bypasses Sailjail; for sandbox tests start it from the app grid.
- Runtime dependency for lock screen, headset and car controls: `qml(Amber.Mpris)` (installed with the package; the app would also run without it).

## Project documents

- [`TODO.md`](TODO.md) – roadmap and known issues
- [`DESIGN.md`](DESIGN.md) – architecture, conventions and design decisions, including what was tried and rejected

## Translations

Translation files are in `translations/` (Qt Linguist `.ts`). Source strings are English. Contributions for further languages are welcome.

## Development and AI assistance

Sailwave is developed with the assistance of an AI model (Claude by Anthropic). All changes are reviewed by the author, tested on real Sailfish OS devices and maintained by the author. Design decisions and their reasons are documented in `DESIGN.md`.

## Credits

- Station data: [radio-browser.info](https://www.radio-browser.info) community database
- Album covers and song details: iTunes Search API
- Sailfish OS and Silica by Jolla

## License

GPL-3.0-or-later. See [`LICENSE`](LICENSE).
