# Sailwave – Privacy Policy

Last updated: 25 December 2026

Sailwave is an internet radio app for Sailfish OS. This policy explains which data the app stores on your device and which online services it contacts.

## Summary

- No account, no registration.
- No tracking, no analytics, no advertising.
- The developer does not run any server and does **not** receive any data from the app.
- Your favorites, histories and settings stay on your device – unless you set up your own WebDAV server for backups or sync.
- To work, the app contacts the online services listed below directly from your device. Like every internet connection, each of them sees your device's IP address.

## Data stored on your device

| Data | Purpose | How to delete |
|---|---|---|
| Favorites and favorite groups | Your station list | In the app (favorites page) or by uninstalling |
| Station history and track history | "Station history" on the start page, track history with song titles | In the app ("Clear station history", "Clear track history", single entries via "Remove from history"); saving the track history can be turned off in the settings ("Save track history") |
| Settings | Your choices in the app | Uninstalling the app |
| Station logos and album covers (cache) | Faster display, less data traffic | Settings → "Clear cache" |
| Favorites backups (`Documents/Sailwave`) | Automatic backup, manual backup (also with the last track-history entries), M3U export | With a file manager; they are **not** removed when uninstalling |
| WebDAV password (only if a WebDAV server is set up) | Sign-in to your WebDAV server; with "Sign in with Nextcloud" your Nextcloud hands Sailwave an app password after you confirmed in the browser (Login Flow v2) – Sailwave only talks to the server address you entered | Stored encrypted in the system's secure storage (Sailfish Secrets), not in the app's database; removed when you clear the password field |

## Online services the app contacts

Every request includes your IP address. Requests of the app's own code carry the identifier `harbour-sailwave/<version>` as User-Agent where the system allows it; images (logos, covers) and the audio stream itself are loaded by the system's components and may carry a generic identifier instead. The services process this data under their own privacy policies.

### radio-browser.info (station database)
- **When:** loading top stations, searching, station info, checking whether favorites still work.
- **What:** your search terms and filters; the IDs of your favorite stations (when the app starts and then every six hours, to see whether they are still listed, and when restoring a backup – for stations that are no longer listed under their ID, the stream address and then the exact name with the country code are sent to look for the same station); when you **play** a station, or skip to another favorite, a "click" for that station is counted (station ID only); when you **vote** for a station – manually, or automatically when you save a favorite (setting "Vote when saving a favorite", on by default) – a vote for that station is sent.
- Website: https://www.radio-browser.info

### The radio stations
- **When:** you play a station.
- **What:** the audio stream is loaded directly from the station's server (or its streaming provider), which sees your IP address like any listener's.

### Station logos
- **When:** a station is shown in a list or on the station info page.
- **What:** the logo is loaded from the address stored for the station in radio-browser.info, usually the station's own website.
- **Fallback via Google – optional:** if a station has no usable logo, the domain of the station's homepage (e.g. `example-radio.com`) is sent to Google's favicon service (`www.google.com/s2/favicons`) to get the website's icon. This is on by default and can be turned off in the settings ("Load missing logos via Google"); a letter is then shown instead. Privacy policy: https://policies.google.com/privacy

### Car screen (Sailplay)
- **When:** you use Sailplay (wireless CarPlay / Android Auto for Sailfish OS) with your car.
- **What:** Sailwave hands Sailplay, on your phone, the list of your favorites (with groups), your station history, the name of the station playing and the current track title, so that the car screen can show them and start a station. Nothing is sent to the internet by Sailwave for this. The data travels over the phone's session D-Bus, like the player information for the lock screen (MPRIS). Sailplay loads the station logos from the addresses stored for the stations (see "Station logos") and passes everything on to the car; for its own data handling see Sailplay's documentation: https://github.com/0312birdzhang/harbour-sailplay
- **Without Sailplay:** the interface is there whenever Sailwave runs, whether Sailplay is installed or not. Other apps on the phone that have access to the session D-Bus could read these lists there and start a station. Nothing leaves the phone this way by itself.

### iTunes Search API (Apple) – optional
- **When:** only if "Song details from iTunes" is turned on (on by default; can be turned off in the settings).
- **What:** the text the station sends as the current title (normally "artist - title"; some stations send slogans or news in the same field, and such text is sent as well), and the store country derived from your device's language settings, are sent to Apple to look up the album cover, album name and genre. The cover image is then loaded from Apple's servers.
- Privacy policy: https://www.apple.com/legal/privacy/

### Country detection – only if no home country is set
- **When:** the home country is set to "automatic" (default) – used to suggest stations from your country.
- **What:** a request to ipapi.co (fallback: api.country.is) returns the country for your IP address. No other data is sent. Set your home country in the settings to avoid this.
- Websites: https://ipapi.co · https://country.is

### Your WebDAV server – optional
- **When:** only if you set up a WebDAV server in the settings – when you back up to or restore from the server, and after every change if "Sync automatically" is on.
- **What:** your favorites file (`Sailwave/sailwave-favorites.json`, or the playlist `sailwave-favorites.m3u` if you back up a playlist there) and your user name and password are sent to the server **you** entered (e.g. your own Nextcloud). A backup made by hand ("Back up favorites") also contains the last track-history entries; the automatic sync does not. Nobody else receives them; redirects to another address are not followed.

### Links you open
Tapping a station's homepage (or other links) opens your web browser; from then on the browser and the website's own privacy policy apply.

## Permissions

Sailwave runs in the Sailfish OS sandbox (Sailjail) and only asks for: Internet, Audio (playback, lock screen controls, and pausing other players that are playing – Sailwave asks them to pause when it starts, it does not read what they play), Documents (backups in `Documents/Sailwave`), Downloads (choosing a backup file from Downloads) and Secrets (encrypted storage of the WebDAV password).

## Your rights

As the developer receives no personal data, there is no data about you to look up, correct or delete on our side. For data processed by the services listed above, please contact them directly. Data on your device can be deleted at any time as described above.

## Changes

If the app's handling of data changes, this policy will be updated; the date at the top shows the latest version. The history of changes is visible in the repository.

## Contact

Responsible for this app (developer): Thomas Sappl
E-mail: thomas.sappl@gmail.com
Questions and bug reports can also be posted publicly as an issue: https://github.com/t-sappl/harbour-sailwave/issues

Source code: https://github.com/t-sappl/harbour-sailwave/
