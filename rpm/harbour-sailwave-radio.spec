# SPDX-License-Identifier: GPL-3.0-or-later
# Package name since 1.1: harbour-sailwave was already taken (Jolla Store).
# Up to 1.0.1 the package was harbour-sailwave; OpenRepos users move over
# with the transitional package in migration/ (see there).
Name:       harbour-sailwave-radio

Summary:    Internet radio player for Sailfish OS
Version:    1.2.2
Release:    1
License:    GPL-3.0-or-later
URL:        https://github.com/t-sappl/harbour-sailwave/
Source0:    %{name}-%{version}.tar.bz2

# Unversioned on purpose: Harbour only allows unversioned Requires
Requires:   sailfishsilica-qt5
Requires:   qt5-qtmultimedia
# QML module QtMultimedia (Audio element for playback)
Requires:   qt5-qtdeclarative-import-multimedia
# Lock screen, headset and car controls (MPRIS). The module is not
# installed on every device, so the package pulls it in. Harbour allows
# "qml(Amber.Mpris)" as an unversioned Requires (allowed_requires.conf of
# the Harbour RPM validator) - only "Recommends:" is rejected. Depend on the
# QML module itself (the virtual capability RPM generates for every package
# shipping it) rather than on a package name. The app still loads the
# module through a Loader (qml/harbour-sailwave.qml), so it would keep
# running without it.
Requires:   qml(Amber.Mpris)
BuildRequires:  pkgconfig(sailfishapp) >= 1.0.2
BuildRequires:  pkgconfig(Qt5Core)
BuildRequires:  pkgconfig(Qt5DBus)
BuildRequires:  pkgconfig(Qt5Qml)
BuildRequires:  pkgconfig(Qt5Quick)
BuildRequires:  pkgconfig(Qt5Multimedia)
BuildRequires:  pkgconfig(Qt5Network)
BuildRequires:  pkgconfig(sailfishsecrets)
BuildRequires:  desktop-file-utils
# lrelease for the translations (CONFIG += sailfishapp_i18n) - the SDK has
# it, a clean OBS/Chum build environment only with this
BuildRequires:  qt5-qttools-linguist

%description
Sailwave brings thousands of internet radio stations to Sailfish OS - from
the community database radio-browser.info, in a native Silica interface:
top stations matched to your listening, advanced search, favorites with
groups, track history with album covers, sleep timer, lock screen controls,
backups and optional WebDAV sync. A stream that drops out or goes silent is
opened anew. With Sailplay (wireless CarPlay) favorites and station history
also appear on the car screen. No account, no tracking, no ads.

%if 0%{?_chum}
Title: Sailwave
Type: desktop-application
DeveloperName: Thomas Sappl
Categories:
 - Audio
 - AudioVideo
 - Player
Custom:
  Repo: https://github.com/t-sappl/harbour-sailwave
PackageIcon: https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/icons/172x172/harbour-sailwave-radio.png
Screenshots:
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/start-page.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/player.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/station-info.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/track-history.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/advanced-search.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/settings.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/cover.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/lock-screen.png
 - https://raw.githubusercontent.com/t-sappl/harbour-sailwave/main/screenshots/backup.png
Links:
  Homepage: https://github.com/t-sappl/harbour-sailwave
  Bugtracker: https://github.com/t-sappl/harbour-sailwave/issues
AIRating: V
AINote: Developed by Thomas Sappl together with Claude (Anthropic) - analysis, design, code, reviews and tests.
%endif

%prep
%setup -q -n %{name}-%{version}

%build
%qmake5
make %{?_smp_mflags}

%install
rm -rf %{buildroot}
%qmake5_install

desktop-file-install --delete-original \
  --dir %{buildroot}%{_datadir}/applications \
   %{buildroot}%{_datadir}/applications/*.desktop

%files
%defattr(-,root,root,-)
%{_bindir}/%{name}
%{_datadir}/%{name}
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png

%changelog
* Fri Dec 25 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.2.2-1
- Sailplay (wireless CarPlay for Sailfish OS): favorites,
  station history and a search on the car screen.
- Any resume, also after a phone call, joins the live stream again.
- Reconnects open the stream anew, after 2, 4 and 6 seconds; a station
  whose server closes the connection is reconnected.
- A paused stream that fails no longer starts playing behind another player.
- The sleep timer also works when it ends during a phone call.
- WebDAV sync: changes made during a running upload are uploaded as well,
  and a redirect to another address is reported.
- A restore that cannot be saved is reported and never overwrites the
  server file.
- New layout of the station info, settings and backup pages; "Sync now" and
  "Remove account".
- Nextcloud sign-in works for installations in a subfolder.
- Search and "Top stations for you" get the most popular matching stations.
- Stations that report a stalled stream but play (e.g. ORF Oe3) are no
  longer reconnected and stopped; a silent stream is opened anew.

* Sat Nov 14 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.2.1-1
- Resuming after a pause connects to the stream again: after several
  hours with many pauses the app could report playing without any sound
  until it was restarted.
- Favorites repair a dead logo with the current logo and homepage from
  radio-browser.info.
- The sync conflict page opens again (could not be loaded in 1.2).
- No empty light logo tile in lists when a station's own logo fails late.
- Manage favorites shows the country names in the app language.
- Hint under the WebDAV address when it uses plain http.

* Sat Nov 07 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.2-1
- Usability update and unified design (details in CHANGELOG.md).
- Same controls as in Sailcast and Sailfeed: one button style, subtle
  arrows on rows that open a page, unified hint texts and messages
  (several messages stack, a tap hides them).
- Clear settings: short main page with summaries and sub-pages Playback,
  Discover, Backup and sync, Privacy. Redesigned About page.
- Neighbour pages are named under the page title. The page title stays
  visible and no longer jumps.
- Calmer lists: the playing station is highlighted, logos on a faint
  plate, cleaner names and tags.
- Player bar: larger icons, swipe up/down to open and close. Sleep timer 5
  to 60 minutes or an own time.
- Station info with tiles for votes, plays and format.
- Nextcloud: sign in in the browser, no typing of user name and password;
  the app gets its own app password.
- Backups: they contain the track history, show their reason and can be
  deleted one by one (the 10 newest manual ones are kept). When restoring,
  stations that are gone from the station database are looked up again.
- Advanced search: "Advanced" chip, result count while typing and after a
  tap on a filter chip ("100+"), filters as chips, "Clear filters".
- Start page: "Last heard" row, faster top stations.
- Favorites: choose the stations when creating a group; fold handles as in
  Sailcast.
- Track history: "Play" and "Show station" in the menu, recording can be
  switched off per station, text-only stations are not recorded.
- Starting a station pauses other players that are playing, e.g. a
  podcast.
- A pause is no longer undone by a pending reconnect.
- The WebDAV password is no longer lost after a restart.
- Empty rows on the start page right after the start.
- The search keyboard no longer closes while typing.
- Backups are written safely and checked before restoring; favorites are
  not all marked as missing after an empty server answer.
- Station logos look the same everywhere and work on every ambience and
  cover: a light tile (dark for very bright logos) behind transparent logos,
  rounded corners for the others; the same tile on album covers and on the
  lock screen image.

* Wed Nov 04 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.1.1-1
- Fix: rows, headings, the player bar and the favorite tiles now grow with
  the system font size (no more overlapping text with a large font).
- Advanced search: long filter selections start at the left and fade out.
- Refined app icon with more depth.
- English plural forms ("1 favorite", "2 favorites").

* Fri Oct 16 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.1-1
- New package name harbour-sailwave-radio (harbour-sailwave was taken).
  Favorites, histories and settings are kept; OpenRepos users get the new
  package through a last update of harbour-sailwave.
- Landscape: player panel on the right with large previous/play/next
  buttons, the pages next to it.
- Favorite tiles: large favorite tiles as an extra page left of the start
  page - always, or only in landscape; optionally opened when turning the
  phone (e.g. in the car).
- Lock screen, headset and car controls: the package now installs the
  system module Amber.Mpris, which was missing on some devices.
- Next and previous also work while paused, and only appear when there is
  another favorite to switch to.
- Setting renamed to "Stay within favorite group"; its value is now kept
  after a restart.
- WebDAV: a bare server address (e.g. https://cloud.example.com) is
  completed to the Nextcloud WebDAV folder of the user.
* Sun Oct 11 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.0.1-1
- New Feature: Added Next and Previous control buttons on the lock screen and cover page.
- New Setting: Added option to restrict Next and Previous media actions to the current favorite group instead of cycling through all favorites.
* Sat Oct 03 2026 Thomas Sappl <thomas.sappl@gmail.com> - 1.0-1
- First public release.
