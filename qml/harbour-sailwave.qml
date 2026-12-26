// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import QtMultimedia 5.6
import Sailfish.Silica 1.0
import "pages"
import "cover"
import "RadioApi.js" as RadioApi
import "TrackText.js" as TrackText
import "CountryData.js" as CountryData

ApplicationWindow {
    id: appWindow

    property var currentStation: null
    property bool isPlaying: player.playbackState === MediaPlayer.PlayingState
    // Paused (not stopped): comes from the user (button, headset, MPRIS, sleep
    // timer). Internal restarts (reconnect, station change) use stop().
    readonly property bool isPausedByUser: player.playbackState === MediaPlayer.PausedState
    property bool isBuffering: player.status === MediaPlayer.Buffering || player.status === MediaPlayer.Stalled

    // Current song title from the stream's ICY metadata (empty if the station sends none)
    property string currentTrackTitle: ""

    // Artist and title of the current song as written by iTunes - only set
    // when they match the stream text (see CoverArtCache), e.g. for streams
    // that send everything in CAPITALS. currentTrackDisplay is what the
    // PlayerBar, the app cover and the lock screen (MPRIS) show.
    property string currentItunesArtist: ""
    property string currentItunesTitle: ""
    // Always one line (the stream text may contain a line break, see TrackText.clean)
    readonly property string currentTrackDisplay: currentItunesArtist.length > 0 && currentItunesTitle.length > 0
                                                  ? currentItunesArtist + " - " + currentItunesTitle
                                                  : TrackText.oneLine(currentTrackTitle)
    onCurrentTrackTitleChanged: {
        currentItunesArtist = ""
        currentItunesTitle = ""
    }

    // Country of the current station as in the lists (short, translated)
    readonly property string currentCountry: currentStation
        ? CountryData.displayName(currentStation.countrycode, currentStation.country) : ""

    signal trackHistoryUpdated()
    signal stationHistoryUpdated()
    signal homepageOverridesUpdated()

    property alias favoritesStore: favoritesStore
    property alias persistentState: persistentState
    property alias appSettings: appSettingsInstance
    property alias sleepTimer: sleepTimerInstance

    AppSettings {
        id: appSettingsInstance
    }

    // Remembers, for the current app session, which icon URLs failed to load
    // (many favicon fields on radio-browser.info are broken or outdated).
    // Without this, every recycled list row would try the same broken link
    // over the network again - wasted loading time and choppy scrolling.
    property var brokenIconUrls: ({})
    // Raised whenever a URL is marked broken. Changing a key inside the
    // object above sends no change signal, so bindings that call
    // isIconUrlBroken() (StationIcon) would never notice - a logo that had
    // just failed kept its letter avatar in the lists, while places created
    // later (PlayerBar, lock screen) already showed the Google fallback.
    // Reading this counter in isIconUrlBroken() makes every such binding
    // re-evaluate.
    property int brokenIconRevision: 0

    // (v128l) Look of a station logo, analysed once per URL by StationIcon
    // (16x16 pixel check): { tile: bool, dark: bool }. Missing entry = not
    // analysed yet -> StationIcon shows the safe default (light tile).
    property var logoLooks: ({})
    property int logoLookRevision: 0

    function logoLook(url) {
        return logoLookRevision >= 0 && url.length > 0 ? logoLooks[url] : undefined
    }

    function setLogoLook(url, look) {
        if (url.length > 0) {
            logoLooks[url] = look
            logoLookRevision++
        }
    }

    function isIconUrlBroken(url) {
        return brokenIconRevision >= 0 && url.length > 0 && brokenIconUrls[url] === true
    }

    // Logos that could not be loaded, with the time: without a network every
    // logo fails. Once radio-browser.info answers again they get another try.
    property var _iconLoadErrors: ({})

    function iconLoadFailed(url) {
        if (!isIconUrlBroken(url)) {
            _iconLoadErrors[url] = Date.now()
            markIconUrlBroken(url)
        }
    }

    // lastOnline: time of the last answer before the network was gone
    function _retryIcons(lastOnline) {
        var changed = false
        for (var url in _iconLoadErrors) {
            if (_iconLoadErrors[url] >= lastOnline) {
                delete brokenIconUrls[url]
                changed = true
            }
        }
        _iconLoadErrors = {}
        if (changed) {
            brokenIconRevision++
            // The logo for the lock screen is not bound to the counter
            coverArtCache.refreshLogo()
        }
    }

    function markIconUrlBroken(url) {
        if (url.length > 0 && brokenIconUrls[url] !== true) {
            brokenIconUrls[url] = true
            brokenIconRevision++
        }
    }

    // App version number (for "About Sailwave" and the User-Agent).
    // Bump it with every release, together with the version in the .spec/.yaml.
    readonly property string appVersion: "1.2.2"

    // radio-browser.info API etiquette: our own User-Agent instead of the Qt default
    property string apiUserAgent: "harbour-sailwave/" + appVersion

    // Reconnect logic against dropouts on unstable connections
    property int reconnectAttempts: 0
    property int maxReconnectAttempts: 3

    // --- Ring navigation ---
    // The three main pages exist exactly once and live for the whole
    // session (scroll position, filters and search text are preserved).
    // Pages pushed as objects rather than URLs are not destroyed by the
    // PageStack when they are removed.
    property Page ringTopStationsPage: TopStationsPage { ringMember: true; objectName: "ringTopStations" }
    property Page ringTrackHistoryPage: TrackHistoryPage { ringMember: true; objectName: "ringTrackHistory" }
    property Page ringAdvancedSearchPage: AdvancedSearchPage { ringMember: true; objectName: "ringAdvancedSearch" }

    // Favorite tiles (1.1): a fourth ring page left of the start page,
    // depending on the setting "Favorite tiles" - always, or only while the
    // phone is in landscape. Created on first use (most people never
    // switch it on).
    property Page ringFavoriteTilesPage: null
    readonly property bool tilesInRing: appSettingsInstance.tileView === "always"
                                        || (appSettingsInstance.tileView === "landscape" && landscapeLayout)

    Component {
        id: favoriteTilesComponent
        FavoriteTilesPage { ringMember: true; objectName: "ringFavoriteTiles" }
    }

    function favoriteTilesPage() {
        if (!ringFavoriteTilesPage) {
            ringFavoriteTilesPage = favoriteTilesComponent.createObject(appWindow)
        }
        return ringFavoriteTilesPage
    }

    // No initialPage: Silica warns when it is given an existing page object
    // instead of a Component ("sub-optimal"). The ring needs the fixed
    // instance, so the start page is pushed in Component.onCompleted instead.
    cover: CoverPage {}
    // Portrait and landscape (1.1). defaultAllowedOrientations means
    // portrait only on phones, and the pages take their orientations from
    // _defaultPageOrientations - both are needed (same as Sailfeed).
    allowedOrientations: Orientation.All
    _defaultPageOrientations: Orientation.All

    FavoritesStore {
        id: favoritesStore
    }

    // Feedback when a station is added: new favourites land in "Other
    // favorites" once groups exist, and where they went was not visible
    Connections {
        target: favoritesStore
        onFavoriteAdded: {
            appWindow.showMessage(favoritesStore.groups.length > 0
                                  ? qsTr("Added to Other favorites. Press and hold the station to move it.")
                                  : qsTr("Added to favorites"))
        }
    }

    // Favourites backup, restore, M3U export and WebDAV sync (I3-I5)
    property alias favoritesBackup: favoritesBackupInstance
    FavoritesBackup {
        id: favoritesBackupInstance
        store: favoritesStore
        settings: appSettingsInstance
        onSyncConflict: {
            var top = pageStack.currentPage
            if (!top || top.objectName !== "syncConflictPage") {
                pageStack.push(Qt.resolvedUrl("pages/SyncConflictPage.qml"))
            }
        }
    }

    PersistentState {
        id: persistentState
        trackHistoryLimit: appSettingsInstance.trackHistoryLimit
    }

    // Sailplay (car screen, see src/sailplaybridge.h): the car browses a
    // copy of the favourites and the station history; a station chosen
    // there plays here. The car's player itself goes through MPRIS.
    Connections {
        target: favoritesStore
        onFavoritesChanged: appWindow._sailplayFavorites()
        onGroupsChanged: appWindow._sailplayFavorites()
    }
    Connections {
        target: appWindow
        onStationHistoryUpdated: appWindow._sailplayHistory()
        onCurrentStationChanged: appWindow._sailplayPlayback()
        onCurrentTrackDisplayChanged: appWindow._sailplayPlayback()
        onIsPlayingChanged: appWindow._sailplayPlayback()
    }
    Connections {
        target: sailplay
        onPlayRequested: {
            // Choosing the station that is playing does not restart it
            if (appWindow.currentStation && appWindow.isPlaying
                    && appWindow.currentStation.url === station.url) {
                return
            }
            appWindow.playStation(station, "car screen")
        }
    }
    function _sailplayFavorites() {
        sailplay.setFavorites(favoritesStore.favorites, favoritesStore.groups)
    }
    function _sailplayHistory() {
        sailplay.setHistory(persistentState.getStationHistory(0, true))
    }
    function _sailplayPlayback() {
        sailplay.setPlayback(currentStation ? currentStation.name : "", currentTrackDisplay, isPlaying,
                             currentStation ? (currentStation.url || "") : "")
    }

    // Sleep timer: pauses playback at the end (the station stays selected)
    SleepTimer {
        id: sleepTimerInstance
        mediaPlayer: player
        fadeOut: appSettingsInstance.sleepFadeOut
        onExpired: {
            if (appWindow.isPlaying || stallTimer.running) {
                console.log("[Stream] pause requested from sleep timer")
                stallTimer.stop()
                reconnectDelay.stop()
                player.pause()
            } else if (appWindow.reconnectPending) {
                // The stream is down and a reconnect is waiting: the timer
                // ends it, nothing may start playing again afterwards
                appWindow.cancelReconnect("sleep timer")
            } else {
                // Paused by the system (call): do not resume afterwards
                appWindow.keepPaused()
            }
        }
    }

    // --- Home country ---
    // Central place for all pages: country chosen manually in Settings,
    // otherwise detected by IP, otherwise taken from the system locale
    // (de_AT -> AT). Detection runs only once per session.
    property string detectedCountry: ""
    readonly property string userCountry: appSettingsInstance.homeCountry.length > 0
                                          ? appSettingsInstance.homeCountry : detectedCountry
    property var _countryCallbacks: []
    property bool _countryDetecting: false

    function localeCountry() {
        var parts = Qt.locale().name.split("_")
        return (parts.length > 1 && /^[A-Z]{2}$/.test(parts[1])) ? parts[1] : ""
    }

    // callback(code) - code is an ISO code or "" (then no country preference)
    function resolveUserCountry(callback) {
        appSettingsInstance.ensureLoaded()
        if (appSettingsInstance.homeCountry.length > 0) {
            callback(appSettingsInstance.homeCountry)
            return
        }
        if (detectedCountry.length > 0) {
            callback(detectedCountry)
            return
        }
        _countryCallbacks.push(callback)
        if (_countryDetecting) {
            return
        }
        _countryDetecting = true
        // Never let the pages wait forever (their busy indicators depend on
        // this): without an answer, fall back to the system locale
        countryTimeout.restart()
        RadioApi.fetchUserCountry(function(code) {
            _finishCountryDetection(code || localeCountry())
        }, apiUserAgent)
    }

    function _finishCountryDetection(code) {
        if (!_countryDetecting) {
            return   // already finished (answer came after the timeout)
        }
        countryTimeout.stop()
        detectedCountry = code
        _countryDetecting = false
        var cbs = _countryCallbacks
        _countryCallbacks = []
        for (var i = 0; i < cbs.length; i++) {
            cbs[i](userCountry)
        }
    }

    Timer {
        id: countryTimeout
        interval: 6000
        onTriggered: appWindow._finishCountryDetection(appWindow.localeCountry())
    }

    // Included via a Loader instead of a direct type reference: if the
    // Amber.Mpris QML plugin is missing on the device (import fails), the
    // Loader just sets status to Loader.Error - the app keeps running, only
    // without lock screen integration. A direct reference would prevent the
    // whole app from loading when the plugin is missing.
    Loader {
        id: mprisLoader
        source: "MprisIntegration.qml"
        asynchronous: false
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("MPRIS integration not available (qml(Amber.Mpris) missing) - app keeps running normally")
            }
        }
    }

    // Pauses other MPRIS players (e.g. a podcast) when Sailwave starts
    // playing - Sailfish has no audio focus. Optional, like the Loader above.
    Loader {
        id: mprisOthersLoader
        source: "MprisOthers.qml"
        asynchronous: false
        onStatusChanged: {
            if (status === Loader.Error) {
                console.warn("MprisOthers not available - other players are not paused")
            }
        }
    }

    // Pauses other playing MPRIS players; returns how many (0 if the
    // MprisOthers module is not available).
    function pauseOtherPlayers() {
        return mprisOthersLoader.item ? mprisOthersLoader.item.pauseOthers() : 0
    }

    // Standalone, NOT inside MprisIntegration/MprisPlayer (see the
    // comment in CoverArtCache.qml for why this matters).
    CoverArtCache {
        id: coverArtCache

        // Store a found album cover (and its album name and genre) permanently
        // with the title in the track history
        onTrackArtResolved: {
            if (rawTitle === appWindow.currentTrackTitle && cleanArtist.length > 0 && cleanTitle.length > 0) {
                appWindow.currentItunesArtist = cleanArtist
                appWindow.currentItunesTitle = cleanTitle
            }
            if (appWindow.currentStation && appSettingsInstance.trackHistoryEnabled) {
                persistentState.setTrackDetails(rawTitle, appWindow.currentStation.name, artUrl, albumName, genre,
                                                cleanArtist, cleanTitle)
                appWindow.trackHistoryUpdated()
            }
        }
    }

    // Image for MPRIS / the lock screen: the PNG composed by ArtComposer once it
    // matches the current station and song; until then (a moment while the
    // images download) the image URL directly.
    readonly property string currentCoverArtUrl: coverArtCache.cachedArtFresh
                                                  ? "file://" + coverArtCache.cachedArtPath
                                                  : coverArtCache.directArtUrl
    readonly property string currentTrackArtUrl: coverArtCache.trackArtUrl

    // Height of the global PlayerBar, for the bottom margin of page content.
    // 0 while no station is selected (the bar then shows no content anyway).
    readonly property real playerBarHeight: (currentStation && !landscapeLayout) ? playerBar.height : 0

    // --- Landscape (1.1): the PlayerBar becomes a player panel on the right ---
    // In landscape the height is short and a bar at the bottom would take a
    // large part of it, so the player is a column on the right instead
    // (PlayerPanel.qml) and the pages end left of it (anchors.rightMargin:
    // playerPanelWidth on their views). The ring swiping stays on the left.
    readonly property bool landscapeLayout: uiLayer.width > uiLayer.height
    // Width the panel takes (0 in portrait, without a station and on the
    // pages that hide the player, e.g. settings)
    readonly property real playerPanelWidth: (landscapeLayout && currentStation && !playerBar.isHiddenPage)
                                             ? playerPanelFullWidth : 0
    readonly property real playerPanelFullWidth: Math.round(uiLayer.width * 0.38)

    // Lists and flickables end above the *collapsed* PlayerBar (their view is
    // shortened by playerBarBaseHeight via anchors.bottomMargin). Then
    // Silica's own logic keeps an opened context menu inside the visible
    // area, like in the Mail app - an earlier helper that scrolled the list
    // while the menu opened fought Silica's scrolling and could trigger a
    // menu entry under the finger. The collapsed height is used on purpose:
    // otherwise the list would shrink whenever the bar is expanded.
    readonly property real playerBarBaseHeight: (currentStation && !landscapeLayout) ? playerBar.collapsedHeight : 0
    // The part of the (expanded) bar that lies on top of such a view - the
    // footers add this much space so the last rows can still be scrolled
    // above the expanded bar. 0 while the bar is collapsed.
    readonly property real playerBarOverlap: Math.max(0, playerBarHeight - playerBarBaseHeight)
    MediaPlayer {
        id: player
        autoPlay: false

        onError: {
            console.warn("[Stream] Player error: " + errorString)
            // A paused stream (by the user, a call or another player such as
            // a podcast app) goes stale and fails after a while. That is no
            // reason to start playing again behind the other player: the next
            // play request reopens the live stream anyway.
            if (_lastPlaybackState === MediaPlayer.PausedState || _wasPausedBeforeError) {
                console.log("[Stream] error while paused: no reconnect")
                _wasPausedBeforeError = false
                return
            }
            attemptReconnect()
        }

        // A pause (button, headset, MPRIS, sleep timer) must not be undone by a
        // pending stall reconnect (it would call play() again)
        onPlaybackStateChanged: {
            console.log("[Stream] playbackState " + _stateName(_lastPlaybackState)
                        + " -> " + _stateName(playbackState))
            _wasPausedBeforeError = (playbackState === MediaPlayer.StoppedState
                                     && _lastPlaybackState === MediaPlayer.PausedState)
            if (playbackState === MediaPlayer.PausedState) {
                stallTimer.stop()
                reconnectDelay.stop()
                _pausedAt = Date.now()
            } else if (playbackState === MediaPlayer.PlayingState
                       && _lastPlaybackState === MediaPlayer.PausedState
                       && !_reopening) {
                // Resumed without togglePlayback: Sailfish gives the audio back
                // after a call or an announcement of the car. The paused live
                // stream is stale (the server closed it, or the audio route
                // changed): GStreamer then fails with "Internal data stream
                // error". Join the live stream again instead.
                console.log("[Stream] resumed by the system after "
                            + Math.round((Date.now() - _pausedAt) / 1000) + " s pause: reopening")
                // Not from inside the state change handler (Qt 5.6: no Qt.callLater)
                systemResumeTimer.restart()
            }
            _lastPlaybackState = playbackState
        }

        onStatusChanged: {
            console.log("[Stream] status " + status)
            if (status === MediaPlayer.Buffered) {
                // Stream is stable again - reset the reconnect counter
                reconnectAttempts = 0
                stallTimer.stop()
                // Recovered on its own while a reopen was waiting: no need
                reconnectDelay.stop()
            } else if (status === MediaPlayer.Stalled) {
                // Only reconnect after a few seconds of stalling;
                // short dropouts should be allowed to recover on their own
                console.log("[Stream] stalled, position " + position + " ms")
                _stallPosition = position
                _playingStalled = false
                stallTimer.restart()
            } else if (status === MediaPlayer.EndOfMedia) {
                // A live stream has no end: the server closed it (restart).
                // Ended right after opening several times in a row (e.g. only
                // a short announcement): give up instead of repeating it
                // forever ("Buffered" resets reconnectAttempts each time).
                _earlyEnds = Date.now() - _lastReopenAt < 20000 ? _earlyEnds + 1 : 0
                if (_earlyEnds >= maxReconnectAttempts) {
                    console.warn("[Stream] ended right after opening, " + _earlyEnds + " times")
                    giveUp()
                } else {
                    attemptReconnect()
                }
            }
        }
    }

    // Evaluate the ICY metadata (StreamTitle) of the current station. Instead
    // of an onMetaDataChanged handler (which this MediaPlayer type does not
    // have), use a declarative binding that re-evaluates automatically
    // whenever player.metaData.title changes.
    // Tidied up right away (TrackText.clean: line breaks are kept, spaces,
    // tabs and empty lines cleaned). Places with room for one line only use
    // TrackText.oneLine (currentTrackDisplay, iTunes search, previews).
    property string rawTrackTitle: TrackText.clean(player.metaData ? (player.metaData.title || "") : "")

    // Last title written to the history (station + title): a short restart
    // (reconnect, source swap) empties and refills the metadata, which must
    // not create the same entry again; the station name itself (jingle,
    // "no title") is no track either
    property string lastLoggedTrack: ""

    // "SRF 4 News" == "srf4news" == "SRF 4 News!": the same text apart from
    // case, spaces and punctuation
    function sameAsStationName(title, name) {
        function plain(s) {
            return String(s || "").toLowerCase().replace(/[^a-z0-9\u00c0-\uffff]+/g, "")
        }
        var t = plain(title)
        return t.length > 0 && (t === plain(name) || t === plain(RadioApi.cleanName(name)))
    }

    // "HITRADIO Ö3 - Livestream" or "… - Nachrichten" on "ORF Hitradio Ö3": the
    // station names itself, no track and nothing to look up
    function isStationAnnouncement(title, name) {
        function plain(s) {
            return String(s || "").toLowerCase().replace(/[^a-z0-9\u00c0-\uffff]+/g, "")
        }
        var parts = String(title || "").split(/\s[-\u2013\u2014]\s/)
        if (parts.length !== 2) {
            return false
        }
        var who = plain(parts[0])
        return who.length > 1 && plain(name).indexOf(who) >= 0
               && /^(livestream|live|news|nachrichten|weather|wetter|traffic|verkehr|and|und)+$/.test(plain(parts[1]))
    }

    // Stations that only send text (news, talk) are not recorded: a title is
    // taken into the history only when it looks like music
    // ("Artist - Title"); the cover search needs the same form. The history
    // can also be switched off per station (info page, history menu).

    function looksLikeTrack(title) {
        return /\s[-\u2013\u2014]\s/.test(String(title || ""))
    }

    function stationRecordKey(station) {
        return station ? (station.stationuuid || station.url || "") : ""
    }

    function isRecordingOff(station) {
        var key = stationRecordKey(station)
        return key.length > 0
               && ("\n" + appSettingsInstance.noRecordStations + "\n").indexOf("\n" + key + "\n") >= 0
    }

    function setRecordingOff(station, off) {
        var key = stationRecordKey(station)
        if (key.length === 0) {
            return
        }
        var list = appSettingsInstance.noRecordStations.split("\n").filter(function(k) {
            return k.length > 0 && k !== key
        })
        if (off) {
            list.push(key)
        }
        // the newest 300 are enough (the list stays small)
        appSettingsInstance.noRecordStations = list.slice(-300).join("\n")
    }

    function logTrackTitle(title, trackKey) {
        lastLoggedTrack = trackKey
        persistentState.addTrackTitle(title, currentStation.name,
                                       currentStation.stationuuid || "", currentStation.favicon || "",
                                       currentStation.url || "", currentStation.url_resolved || "",
                                       currentStation.homepage || "")
        trackHistoryUpdated()
    }

    onRawTrackTitleChanged: {
        if (rawTrackTitle.length > 0 && rawTrackTitle !== currentTrackTitle) {
            currentTrackTitle = rawTrackTitle
            var trackKey = currentStation
                           ? ((currentStation.stationuuid || currentStation.url || "") + "|" + rawTrackTitle)
                           : ""
            var isStationName = currentStation && sameAsStationName(rawTrackTitle, currentStation.name)
            if (currentStation && appSettingsInstance.trackHistoryEnabled
                    && trackKey !== lastLoggedTrack && !isStationName
                    && !isRecordingOff(currentStation)) {
                if (looksLikeTrack(rawTrackTitle)
                        && !isStationAnnouncement(rawTrackTitle, currentStation.name)) {
                    logTrackTitle(rawTrackTitle, trackKey)
                }
            }
        } else if (rawTrackTitle.length === 0) {
            currentTrackTitle = ""
        }
    }

    // Some streams report Stalled right after opening and never Buffered,
    // although they play: only a position that stops is a real stall. As no
    // further status change may come, the check goes on until the status is
    // Buffered, or playback is paused, stopped or opened anew.
    Timer {
        id: stallTimer
        interval: 8000
        repeat: true
        onTriggered: checkStall()
    }

    property int _stallPosition: 0        // at the last check
    property bool _playingStalled: false  // status Stalled, but it plays

    function checkStall() {
        var position = player.position
        // Smaller than before: counted from the start again
        var progress = position < _stallPosition ? position : position - _stallPosition
        _stallPosition = position
        // At first less is enough (the sound may start late), but more than
        // the rest of the buffer that is still played after a real stall
        if (isPlaying && progress >= (_playingStalled ? 4000 : 2000)) {
            if (!_playingStalled) {
                _playingStalled = true
                console.log("[Stream] status stalled, but playing (position " + position + " ms)")
            }
            return
        }
        console.log("[Stream] still stalled, position " + position + " ms")
        reconnectHung()
    }

    // No sound although the player reports no error. "Buffered" resets
    // reconnectAttempts after every opening, so hangs soon after opening are
    // counted here as well: given up after maxReconnectAttempts reconnects
    function reconnectHung() {
        if (reconnectDelay.running) {
            return
        }
        _earlyHangs = Date.now() - _lastReopenAt < 30000 ? _earlyHangs + 1 : 0
        if (_earlyHangs > maxReconnectAttempts) {
            console.warn("[Stream] hung soon after opening, " + _earlyHangs + " times")
            giveUp()
        } else {
            attemptReconnect()
        }
    }

    // Watchdog: the pipeline can hang without Stalled, an error or any other
    // status change - the player reports "playing" but there is no sound.
    // Only the position shows it: unchanged for two ticks = hung.
    // Every second until the position is known to advance, so that a hang
    // soon after opening is noticed too.
    Timer {
        id: positionWatchdog
        interval: _positionAdvanced ? 5000 : 1000
        repeat: true
        running: player.playbackState === MediaPlayer.PlayingState
        onRunningChanged: resetWatchdog()
        onTriggered: checkPosition()
    }

    property int _watchedPosition: -1     // -1: not read yet since opening
    property int _positionRises: 0
    readonly property bool _positionAdvanced: _positionRises >= 2
    property int _stuckTicks: 0
    property int _earlyHangs: 0

    function resetWatchdog() {
        _watchedPosition = -1
        _positionRises = 0
        _stuckTicks = 0
    }

    function checkPosition() {
        var position = player.position
        if (position !== _watchedPosition) {
            // The first value after opening is only the start for comparing.
            // Two rises: a single jump to a constant value is no progress
            if (!_positionAdvanced && _watchedPosition >= 0 && position > _watchedPosition) {
                _positionRises += 1
                if (_positionAdvanced) {
                    console.log("[Stream] position advancing")
                }
            }
            _watchedPosition = position
            _stuckTicks = 0
            // Plays for a while: the attempts count anew, also for a stream
            // that never gets to Buffered
            if (_positionAdvanced && !reconnectDelay.running && Date.now() - _lastReopenAt >= 30000) {
                reconnectAttempts = 0
                _earlyHangs = 0
            }
            return
        }
        // Never advanced since opening: this stream or device may have no
        // usable position, a reconnect would only repeat itself.
        // Otherwise checkStall() or a waiting reconnect deals with it.
        if (!_positionAdvanced || _stayPaused || stallTimer.running || reconnectDelay.running) {
            _stuckTicks = 0
            return
        }
        _stuckTicks += 1
        if (_stuckTicks < 2) {
            return
        }
        _stuckTicks = 0
        console.log("[Stream] position stuck at " + position + " ms, status " + player.status)
        reconnectHung()
    }

    function attemptReconnect() {
        if (!currentStation) {
            return
        }
        // The sleep timer ended during a call and the resumed stream failed
        // right away: stay off
        if (_stayPaused) {
            stallTimer.stop()
            player.stop()
            return
        }
        // Paused by the user: no reconnect (it would start playback again)
        if (player.playbackState === MediaPlayer.PausedState) {
            stallTimer.stop()
            return
        }
        // One is waiting already: several errors of one failure count once
        if (reconnectDelay.running) {
            return
        }
        // The stream had been stable: earlier early ends do not count any more
        if (Date.now() - _lastReopenAt >= 20000) {
            _earlyEnds = 0
        }
        if (reconnectAttempts >= maxReconnectAttempts) {
            console.warn("[Stream] Reconnect aborted after " + maxReconnectAttempts + " attempts")
            giveUp()
            return
        }
        reconnectAttempts += 1
        // Maybe the network is gone: the next answer of radio-browser.info
        // then gives the logos that failed meanwhile another try
        RadioApi.noteAnswer(false)
        // A short, growing delay: an immediate retry fails the same way while
        // the network or the audio route is still changing
        console.log("[Stream] reconnect " + reconnectAttempts + "/" + maxReconnectAttempts
                    + " in " + (reconnectAttempts * 2) + " s")
        // The stall timer must not count a second attempt while this one waits
        stallTimer.stop()
        reconnectDelay.interval = reconnectAttempts * 2000
        reconnectDelay.restart()
    }

    // Give up visibly: stop, so the play button shows "play" again, and tell
    // the user how to recover
    function giveUp() {
        stallTimer.stop()
        reconnectDelay.stop()
        player.stop()
        showMessage(qsTr("Station not reachable. Check your connection and tap play to try again."))
    }

    // A reconnect is waiting (the player is stopped in the meantime, so
    // isPlaying is false): pause requests from MPRIS and the sleep timer
    // have to cancel it, or the station starts again behind the user's back
    readonly property bool reconnectPending: reconnectDelay.running

    // For the play buttons: "pause" also while a reconnect is waiting (a tap
    // then ends it)
    readonly property bool playbackWanted: isPlaying || reconnectPending

    function cancelReconnect(source) {
        console.log("[Stream] reconnect cancelled from " + (source || "unknown"))
        stallTimer.stop()
        reconnectDelay.stop()
    }

    // The sleep timer ended while the system has paused the player (a call):
    // Sailfish would resume it afterwards, see systemResumeTimer
    property bool _stayPaused: false

    function keepPaused() {
        if (player.playbackState === MediaPlayer.PausedState) {
            _stayPaused = true
        }
    }

    Timer {
        id: systemResumeTimer
        interval: 1
        onTriggered: {
            if (_stayPaused) {
                if (player.playbackState === MediaPlayer.PlayingState) {
                    console.log("[Stream] pause requested meanwhile: staying paused")
                    player.pause()
                }
                return
            }
            // Paused again in the meantime, or opened anew just now (e.g. the
            // play button): nothing to do
            if (currentStation && player.playbackState === MediaPlayer.PlayingState
                    && Date.now() - _lastReopenAt > 1500) {
                reopenStream("system resume")
            }
        }
    }

    Timer {
        id: reconnectDelay
        onTriggered: {
            // Not running any more from here on (attemptReconnect checks it)
            stop()
            if (!currentStation || player.playbackState === MediaPlayer.PausedState) {
                return
            }
            var others = mprisOthersLoader.item
            if (others && others.othersPlaying()) {
                // Started by the user while the stream was down
                console.log("[Stream] another player is playing: no reconnect")
                stallTimer.stop()
                player.stop()
                return
            }
            if (others) {
                others.internalRestart()
            }
            reopenStream("reconnect " + reconnectAttempts)
        }
    }

    property int _lastPlaybackState: MediaPlayer.StoppedState
    property double _pausedAt: 0
    property bool _reopening: false
    property double _lastReopenAt: 0
    property int _earlyEnds: 0
    property bool _wasPausedBeforeError: false

    function _stateName(state) {
        return state === MediaPlayer.PlayingState ? "playing"
             : state === MediaPlayer.PausedState ? "paused" : "stopped"
    }

    // Joins the live stream again, as if the station had just been opened.
    // The source is emptied first: MediaPlayer ignores setting the same URL
    // again and would keep the broken pipeline.
    function reopenStream(reason) {
        if (!currentStation) {
            return
        }
        console.log("[Stream] reopen (" + reason + ")")
        _lastReopenAt = Date.now()
        _stayPaused = false
        _reopening = true
        resetWatchdog()
        player.stop()
        // A stall of the old pipeline says nothing about the new one
        stallTimer.stop()
        player.source = ""
        player.source = currentStation.url_resolved && currentStation.url_resolved.length > 0
                         ? currentStation.url_resolved
                         : currentStation.url
        player.play()
        // stop() from Paused set the flag; a deliberate open is not a pause
        _wasPausedBeforeError = false
        _reopening = false
    }

    // A station started from the track history has no country, codec or tags:
    // taken over from the favourites or the station history (the player bar
    // shows the country, and the station history is written from it)
    function _completeStation(station) {
        var fields = ["country", "countrycode", "language", "tags", "codec", "bitrate", "homepage", "favicon"]
        if (station.countrycode && station.codec) {
            return
        }
        var known = (favoritesStore.favorites || []).concat(persistentState.getStationHistory(0, true))
        for (var i = 0; i < known.length; i++) {
            var k = known[i]
            var same = station.stationuuid ? k.stationuuid === station.stationuuid
                                           : (!!station.url && k.url === station.url)
            if (!same) {
                continue
            }
            for (var f = 0; f < fields.length; f++) {
                if (!station[fields[f]] && k[fields[f]]) {
                    station[fields[f]] = k[fields[f]]
                }
            }
        }
    }

    // source: who asked for it, only for the log
    function playStation(station, source) {
        // PlayerBar, app cover, lock screen and histories show this name
        station.name = RadioApi.cleanName(station.name)
        console.log("[Stream] station change from " + (source || "unknown") + ": " + station.name)
        _completeStation(station)
        currentStation = station
        currentTrackTitle = ""
        reconnectAttempts = 0
        _earlyEnds = 0
        _earlyHangs = 0
        stallTimer.stop()
        reconnectDelay.stop()
        // Also for the station that is paused or has failed (tapped again)
        reopenStream("station chosen")
        persistentState.saveLastStation(station)
        persistentState.recordStationHistory(station)
        stationHistoryUpdated()
        registerClick(station)
    }

    // Reports a click on the station to the API (for popularity stats/top lists)
    // and uses the response as a freshly resolved stream URL in case something
    // changed since the list was loaded. radio-browser.info counts the click only
    // once per station and IP per 24h anyway - playback still starts immediately
    // with the already known url_resolved, so there is no waiting time.
    // Compares stream URLs without being fooled by percent-encoding, upper
    // case host names or a trailing slash (QUrl.toString() decodes them)
    function normalizedUrl(u) {
        var s = String(u || "")
        try {
            s = decodeURI(s)
        } catch (e) {
        }
        s = s.toLowerCase()
        while (s.length > 0 && s.charAt(s.length - 1) === "/") {
            s = s.substring(0, s.length - 1)
        }
        return s
    }

    property int clickRequestId: 0

    function registerClick(station) {
        if (!station.stationuuid) {
            return
        }
        var myClickId = ++clickRequestId
        RadioApi.requestJson(RadioApi.apiUrl("url/" + station.stationuuid), apiUserAgent, function(response) {
            if (response) {
                try {
                    var freshUrl = response.url
                    // Only if this is still the latest request and the station
                    // is still current
                    var stillCurrent = myClickId === clickRequestId
                                        && currentStation
                                        && currentStation.stationuuid === station.stationuuid
                    var knownUrl = normalizedUrl(player.source.toString())
                    if (response.ok === true && freshUrl && stillCurrent
                        && /^(https?|rtsp|mms):\/\//i.test(String(freshUrl))
                        && normalizedUrl(freshUrl) !== knownUrl
                        && normalizedUrl(freshUrl) !== normalizedUrl(station.url_resolved)
                        && normalizedUrl(freshUrl) !== normalizedUrl(station.url)) {
                        // Kept with the station: a waiting reconnect and
                        // later resumes use it too
                        var copy = {}
                        for (var k in currentStation) {
                            copy[k] = currentStation[k]
                        }
                        copy.url_resolved = String(freshUrl)
                        currentStation = copy
                        persistentState.saveLastStation(copy)
                        // A late reply must not restart a paused or stopped player
                        if (player.playbackState === MediaPlayer.PlayingState) {
                            reconnectDelay.stop()
                            reopenStream("fresh address")
                        }
                    }
                } catch (e) {
                    console.warn("Could not read click response: " + e)
                }
            }
        })
    }

    // --- Voting ---
    // radio-browser accepts one vote per station and IP every 10 minutes.
    // Sailwave adds its own fair rule: one vote per station per day
    // (voteIntervalMs). While a vote request is running, the station counts
    // as voted (no second tap that would only run into the API limit).
    readonly property double voteIntervalMs: 24 * 60 * 60 * 1000
    property var _votesPending: ({})

    // silent: automatic vote when saving a favourite - no banner
    signal voteStarted(string stationuuid)
    signal voteRegistered(bool ok, string message, string stationuuid, bool silent)

    onVoteRegistered: {
        if (!silent) {
            showMessage(ok ? qsTr("Vote counted, thank you!")
                           : message === "timeout" || message === "Network error"
                             ? qsTr("Vote not possible, no connection")
                             : qsTr("Vote not possible (already voted?)"))
        }
    }

    function isVotePending(stationuuid) {
        return _votesPending[stationuuid] !== undefined
    }

    // Offline the request may get no answer at all - after 10 s the vote
    // counts as failed: the heart is empty again, message "no connection"
    readonly property int voteTimeoutMs: 10000
    Timer {
        id: voteTimeoutCheck
        interval: 1000
        repeat: true
        onTriggered: {
            var now = Date.now()
            var anyLeft = false
            for (var uuid in appWindow._votesPending) {
                var pending = appWindow._votesPending[uuid]
                if (now - pending.time >= appWindow.voteTimeoutMs) {
                    delete appWindow._votesPending[uuid]
                    appWindow.voteRegistered(false, "timeout", uuid, pending.silent)
                } else {
                    anyLeft = true
                }
            }
            if (!anyLeft) stop()
        }
    }

    function votedRecently(stationuuid) {
        var last = persistentState.lastVoteTime(stationuuid)
        return last > 0 && Date.now() - last < voteIntervalMs
    }

    // Returns false if no vote was sent (already voted today, or running)
    function voteForStation(stationuuid, silent) {
        if (!stationuuid || isVotePending(stationuuid) || votedRecently(stationuuid)) {
            return false
        }
        _votesPending[stationuuid] = { time: Date.now(), silent: silent === true }
        voteTimeoutCheck.start()
        voteStarted(stationuuid)
        RadioApi.requestJson(RadioApi.apiUrl("vote/" + stationuuid), apiUserAgent, function(response) {
            // Already given up (timeout): ignore the late answer
            if (!appWindow._votesPending[stationuuid]) {
                return
            }
            delete appWindow._votesPending[stationuuid]
            if (response) {
                if (response.ok === true) {
                    persistentState.markVoted(stationuuid)
                }
                voteRegistered(response.ok === true, response.message || "", stationuuid, silent === true)
            } else {
                voteRegistered(false, "Network error", stationuuid, silent === true)
            }
        })
        return true
    }

    // Saving a favourite also votes for it, if enabled in Settings
    Connections {
        target: favoritesStore
        onFavoriteAdded: {
            if (appSettingsInstance.autoVoteOnFavorite && station && station.stationuuid) {
                appWindow.voteForStation(station.stationuuid, true)
            }
        }
    }

    // Opens the advanced search with a search text (e.g. "Find alternative"
    // for a favourite that is no longer reachable). The ring is rebuilt with
    // the search page on top; the ring logic then adds its neighbours.
    function searchStationsFor(text) {
        var target = ringAdvancedSearchPage
        target.searchFor(text)
        if (pageStack.currentPage === target) {
            return
        }
        _rebuildRing(prevRingPage(target), target, false)
    }

    // Ring order, left to right; the last page's right-hand neighbour is the
    // first one. With the favorite tiles: tiles -> start page -> track
    // history -> advanced search -> tiles.
    function ringPages() {
        var pages = [ringTopStationsPage, ringTrackHistoryPage, ringAdvancedSearchPage]
        if (tilesInRing) {
            pages.unshift(favoriteTilesPage())
        }
        return pages
    }

    // Title of a ring page as shown in its header (for the neighbour line)
    function ringPageTitle(page) {
        if (!page) return ""
        switch (page.objectName) {
        case "ringFavoriteTiles": return qsTr("Favorites")
        case "ringTopStations": return qsTr("Sailwave")
        case "ringTrackHistory": return qsTr("Track history")
        case "ringAdvancedSearch": return qsTr("Advanced search")
        }
        return ""
    }

    // Every page has exactly one right-hand neighbour.
    function nextRingPage(page) {
        var pages = ringPages()
        var i = pages.indexOf(page)
        return i < 0 ? null : pages[(i + 1) % pages.length]
    }

    // Left-hand neighbour in the ring (inverse of nextRingPage).
    function prevRingPage(page) {
        var pages = ringPages()
        var i = pages.indexOf(page)
        return i < 0 ? null : pages[(i - 1 + pages.length) % pages.length]
    }

    // Shows a ring page directly (rebuilds the stack around it, without
    // animation); the ring logic then attaches its right-hand neighbour.
    function showRingPage(target) {
        if (pageStack.currentPage === target) {
            return
        }
        _rebuildRing(prevRingPage(target), target, true)
    }

    // Puts the stack together as [prev][page] (the ring logic then attaches
    // the right-hand neighbour). Guarded: if the stack could not be emptied
    // (Silica still busy) or a page is already on top, nothing is pushed on
    // top of it - pushing the same page instance twice in a row makes Silica
    // fail with "two consecutive entries of the same page instance" (seen
    // while turning the phone with "only in landscape"). The ring check then
    // simply tries again.
    function _rebuildRing(prev, page, immediate) {
        _ringAttachedTo = null
        _ringAttachedNext = null
        pageStack.clear()
        if (pageStack.depth > 0) {
            console.warn("[Ring] Page stack not cleared, trying again")
            ringPageActivated(pageStack.currentPage)
            return
        }
        pageStack.push(prev, {}, PageStackAction.Immediate)
        if (pageStack.currentPage !== page) {
            pageStack.push(page, {}, immediate ? PageStackAction.Immediate : PageStackAction.Animated)
        }
    }

    // The ring changed (tiles switched on/off, or "only in landscape" and
    // the phone was turned): fix the neighbours, leave the tiles if they are
    // no longer part of it. Delayed, so the rotation can finish first.
    onTilesInRingChanged: ringChangeTimer.restart()

    // Turned to landscape: open the tiles if wanted (only from a ring page -
    // a station info or settings page stays where it is)
    onLandscapeLayoutChanged: {
        // The bar is not used in landscape: collapse it, so its track
        // preview is not refreshed in the background and portrait starts
        // compact
        if (landscapeLayout) {
            playerBar.expanded = false
        }
        if (landscapeLayout && appSettingsInstance.tileView !== "off" && appSettingsInstance.tileViewAutoOpen) {
            tilesAutoOpenPending = true
            ringChangeTimer.restart()
        }
    }
    property bool tilesAutoOpenPending: false

    Timer {
        id: ringChangeTimer
        interval: 400
        property int _waits: 0
        onTriggered: {
            var page = pageStack.currentPage
            // Wait until the rotation and any page transition are over
            if ((pageStack.busy || (page && page.status !== PageStatus.Active)) && _waits < 25) {
                _waits += 1
                restart()
                return
            }
            _waits = 0
            var openTiles = appWindow.tilesAutoOpenPending
            appWindow.tilesAutoOpenPending = false
            if (!page || !page.ringMember) {
                return
            }
            if (openTiles && appWindow.tilesInRing) {
                appWindow.showRingPage(appWindow.favoriteTilesPage())
            } else if (appWindow.ringPages().indexOf(page) < 0) {
                appWindow.showRingPage(ringTopStationsPage)
            } else {
                appWindow.ringPageActivated(page)
            }
        }
    }

    // The ring logic is triggered not only by the page's status change but
    // also by the PageStack itself (page change, animation finished). That
    // way no trigger gets lost - e.g. when the start page becomes active
    // before the UI has been fully built.
    function ringPageActivated(page) {
        _ringRetries = 0
        ringTimer.restart()
    }

    Connections {
        target: pageStack
        onCurrentPageChanged: appWindow.ringPageActivated(pageStack.currentPage)
        onBusyChanged: {
            if (!pageStack.busy) {
                appWindow.ringPageActivated(pageStack.currentPage)
            }
        }
    }

    property int _ringRetries: 0
    // Which ring page has which right-hand neighbour attached (see
    // _applyRingNavigation)
    property var _ringAttachedTo: null
    property var _ringAttachedNext: null

    Timer {
        id: ringTimer
        interval: 50
        onTriggered: appWindow._applyRingNavigation()
    }

    function _applyRingNavigation() {
        var page = pageStack.currentPage
        if (!page || !page.ringMember) {
            return
        }
        // The ring is changing (tiles in/out while turning the phone): the
        // delayed ringChangeTimer handles it - never two places rebuilding
        // the stack at the same time
        if (ringChangeTimer.running) {
            return
        }

        // Still in the middle of an animation or the page is not fully active:
        // try again shortly (limited, so nothing loops forever).
        if (pageStack.busy || page.status !== PageStatus.Active) {
            if (_ringRetries < 40) {
                _ringRetries += 1
                ringTimer.restart()
            } else {
                console.warn("[Ring] Giving up: busy=" + pageStack.busy + " status=" + page.status)
            }
            return
        }

        // The tiles are no longer part of the ring (e.g. back from a station
        // info after turning to portrait with "only in landscape")
        if (ringPages().indexOf(page) < 0) {
            showRingPage(ringTopStationsPage)
            return
        }

        var wantedPrev = prevRingPage(page)
        var prev = pageStack.previousPage(page)
        var prevIsBase = prev && !pageStack.previousPage(prev)

        if (prev !== wantedPrev || !prevIsBase) {
            _rebuildRing(wantedPrev, page, true)
            return
        }

        // Attach the right-hand neighbour. Which page is attached is
        // remembered here: PageStack.nextPage() does not report an attached
        // page that has not been entered, and comparing with it attached the
        // same page again on every check - while turning the phone Silica then
        // failed with "two consecutive entries of the same page instance".
        var next = nextRingPage(page)
        if (!page.canNavigateForward) {
            pageStack.pushAttached(next)
            _ringAttachedTo = page
            _ringAttachedNext = next
        } else if (_ringAttachedTo === page && _ringAttachedNext !== next) {
            // The ring changed (tiles switched on/off or turned): rebuild the
            // stack around the page, the next check attaches the new
            // neighbour (no attaching over an existing attached page)
            _rebuildRing(wantedPrev, page, true)
        }
    }

    // "today, 10:18" / "yesterday, 10:18" / short date, for backups and sync
    function dateText(ms) {
        if (!(ms > 0)) {
            return qsTr("never")
        }
        var date = new Date(ms)
        var now = new Date()
        // Midnights from the calendar: a day can have 23 or 25 hours
        var today = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
        var yesterday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - 1).getTime()
        if (ms >= yesterday) {
            return (ms >= today ? qsTr("today, %1") : qsTr("yesterday, %1"))
                    .arg(Qt.formatTime(date, Qt.DefaultLocaleShortDate))
        }
        return Qt.formatDate(date, Qt.DefaultLocaleShortDate)
    }

    // For the short track lists: only the time for today's titles, otherwise
    // with the day ("yesterday, 17:35", older: the date)
    function trackTimeText(ms) {
        if (!(ms > 0)) {
            return ""
        }
        var date = new Date(ms)
        return date.toDateString() === new Date().toDateString()
               ? Qt.formatTime(date, Qt.DefaultLocaleShortDate) : dateText(ms)
    }

    // source: as for playStation()
    function togglePlayback(source) {
        if (isPlaying) {
            console.log("[Stream] pause requested from " + (source || "unknown"))
            player.pause()
        } else if (reconnectPending) {
            cancelReconnect(source)
        } else {
            startPlayback(source)
        }
    }

    function startPlayback(source) {
        if (currentStation && !isPlaying) {
            console.log("[Stream] play requested from " + (source || "unknown") + ": " + currentStation.name)
            // A manual start gets the full set of reconnect attempts again
            reconnectAttempts = 0
            _earlyEnds = 0
            _earlyHangs = 0
            stallTimer.stop()
            // Resume = connect to the stream again instead of continuing the
            // paused pipeline: after a longer pause the server may have
            // closed the connection, or the audio output was taken by another
            // app - the player then reported "playing" without any sound
            // until the app was restarted (user report on 1.1). For a live
            // station this is right anyway: continuing would first play the
            // audio buffered before the pause.
            // The source is emptied first: MediaPlayer ignores setting the
            // same URL again, and only new media gives a fresh pipeline.
            reconnectDelay.stop()
            reopenStream("play requested")
        }
    }

    // Heart in the player bar and panel: with all fields of the station
    // (stream address, tags, language, country code)
    function toggleCurrentFavorite() {
        if (!currentStation) {
            return
        }
        var copy = {}
        for (var k in currentStation) {
            copy[k] = currentStation[k]
        }
        copy.url = copy.url || copy.url_resolved || ""
        if (copy.url.length > 0) {
            favoritesStore.toggle(copy)
        }
    }

    // Opens the info page of a station - but never twice for the same station:
    // if it is already shown, nothing happens; if it is further down the page
    // stack (e.g. info A -> similar B -> info B -> similar A), the app goes
    // back to that page instead of stacking a second copy.
    function stationKey(st) {
        return st ? (st.stationuuid || st.url || st.name || "") : ""
    }

    // The favourites took over a new favicon/homepage from radio-browser
    // (FavoritesStore.updateLogoData): the current station - e.g. the one
    // restored at start-up - is a copy made before that, so it gets the new
    // values too and is saved again as the last station. Same station key,
    // so CoverArtCache keeps the album cover (see there).
    function refreshCurrentStationLogo(uuid, favicon, homepage) {
        var st = currentStation
        if (!st || !uuid || st.stationuuid !== uuid) {
            return
        }
        if ((st.favicon || "") === favicon && (st.homepage || "") === homepage) {
            return
        }
        var copy = {}
        for (var k in st) {
            copy[k] = st[k]
        }
        copy.favicon = favicon
        copy.homepage = homepage
        currentStation = copy
        persistentState.saveLastStation(copy)
    }

    // replaceCurrent: used for the "Similar stations" of an info page. The new
    // info page then replaces the current one instead of stacking on top of
    // it (like the Jolla Maps app), so browsing from station to station does
    // not build an ever deeper page stack.
    function openStationInfo(st, replaceCurrent) {
        if (!st) {
            return
        }
        playerBarHint.dismiss()
        var key = stationKey(st)
        var top = pageStack.currentPage
        if (top && top.objectName === "stationInfoPage" && stationKey(top.station) === key) {
            return
        }
        var existing = pageStack.find(function(p) {
            return p.objectName === "stationInfoPage" && stationKey(p.station) === key
        })
        if (existing) {
            pageStack.pop(existing)
            return
        }
        if (replaceCurrent && top && top.objectName === "stationInfoPage") {
            pageStack.replace(Qt.resolvedUrl("pages/StationInfoPage.qml"), { station: st })
        } else {
            pageStack.push(Qt.resolvedUrl("pages/StationInfoPage.qml"), { station: st })
        }
    }

    // --- Cover action / MPRIS "next/previous favourite" ---
    // With groups (I1) and the setting "Stay within favorite group" on
    // (default): the favourites of the playing station's group (groups are
    // usually thematic, e.g. news / music). If the setting is off, the
    // station is not a favourite, has no group, or is alone in its group:
    // through all favourites. Order = order on the start page.
    function nextFavoriteCandidates() {
        var favs = favoritesStore.favorites
        if (!currentStation) {
            return favs
        }
        if (appSettingsInstance.loopWithinFavGroup) {
            var groupId = 0
            for (var i = 0; i < favs.length; i++) {
                if (favs[i].url === currentStation.url) {
                    groupId = favs[i].groupId
                    break
                }
            }
            if (groupId > 0) {
                var inGroup = favoritesStore.favoritesOfGroup(groupId)
                if (inGroup.length > 1) {
                    return inGroup
                }
            }
        }
        return favs
    }

    // True if next/previous would change the station: used by the cover
    // (second action) and by MPRIS (canGoNext/canGoPrevious - the lock
    // screen then only shows the buttons when they do something).
    readonly property bool canPlayNextFavorite: {
        var favs = favoritesStore.favorites
        if (favs.length === 0) {
            return false
        }
        if (favs.length > 1) {
            return true
        }
        return !currentStation || favs[0].url !== currentStation.url
    }

    // step = +1 (next) or -1 (previous), wrapping around. If no station is
    // playing or it is not in the list: next starts with the first,
    // previous with the last entry. Also starts playback when paused.
    function playFavoriteByStep(step, source) {
        var list = nextFavoriteCandidates()
        if (list.length === 0) {
            return
        }
        var index = -1
        if (currentStation) {
            for (var i = 0; i < list.length; i++) {
                if (list[i].url === currentStation.url) {
                    index = i
                    break
                }
            }
        }
        var target
        if (index === -1) {
            target = step > 0 ? 0 : list.length - 1
        } else {
            target = (index + step + list.length) % list.length
        }
        playStation(list[target], (step > 0 ? "next" : "previous") + " favorite, " + (source || "unknown"))
    }

    function playNextFavorite(source) {
        playFavoriteByStep(1, source)
    }

    function playPrevFavorite(source) {
        playFavoriteByStep(-1, source)
    }

    // Short message at the bottom of the screen (see MessageBanner.qml)
    // "…" in the sleep timer row: any duration (hours and minutes), as in
    // Sailcast; the last chosen one is remembered
    function chooseSleepTime() {
        var last = appSettingsInstance.sleepTimerMinutes
        if (isNaN(last) || last <= 0) {
            last = 30
        }
        var dialog = pageStack.push("Sailfish.Silica.TimePickerDialog", {
                                        hourMode: DateTime.TwentyFourHours,
                                        hour: Math.floor(last / 60),
                                        minute: last % 60
                                    })
        dialog.accepted.connect(function() {
            var minutes = dialog.hour * 60 + dialog.minute
            if (minutes <= 0) {
                return
            }
            appSettingsInstance.sleepTimerMinutes = minutes
            sleepTimerInstance.start(minutes)
            showMessage(qsTr("Sleep timer: %n min", "", minutes))
        })
    }

    function showMessage(text) {
        messageBanner.show(text)
    }

    function stopPlayback(source) {
        console.log("[Stream] stop requested from " + (source || "unknown"))
        player.stop()
        stallTimer.stop()
        reconnectDelay.stop()
        // A running sleep timer belongs to the stopped station
        sleepTimerInstance.cancel()
        currentStation = null
        currentTrackTitle = ""
        persistentState.clearLastStation()
    }

    Component.onCompleted: {
        RadioApi.setOnlineListener(_retryIcons)
        // Sailplay: the lists for the car (favourites may already be loaded)
        _sailplayFavorites()
        _sailplayHistory()
        pageStack.push(ringTopStationsPage, {}, PageStackAction.Immediate)
        ringPageActivated(pageStack.currentPage)
        appSettingsInstance.ensureLoaded()
        if (!appSettingsInstance.ringHintShown) {
            ringHintTimer.start()
        }
        var last = persistentState.loadLastStation()
        if (last) {
            restoreLastStation(last)
            // Only if enabled in Settings - otherwise deliberately no autostart
            if (appSettingsInstance.autoplayLastStation) {
                console.log("[Stream] play requested from app start: " + last.name)
                player.play()
            }
        }
    }

    function restoreLastStation(station) {
        station.name = RadioApi.cleanName(station.name)
        _completeStation(station)
        currentStation = station
        currentTrackTitle = ""
        player.stop()
        player.source = station.url_resolved && station.url_resolved.length > 0
                         ? station.url_resolved
                         : station.url
    }

    // --- Window-level UI (player bar/panel, hints, message banner) ---
    // Items of the window itself do not turn with the pages (Silica rotates
    // each page): this layer copies the current page's size and rotation,
    // so everything in it follows the orientation (same solution as
    // Sailfeed). Without it the PlayerBar stayed upright across the screen
    // in landscape.
    Item {
        id: uiLayer
        readonly property Item page: pageStack.currentPage
        anchors.centerIn: parent
        // In landscape Silica moves the page by half the camera cutout
        anchors.verticalCenterOffset: page ? page.anchors.verticalCenterOffset : 0
        width: page ? page.width : parent.width
        height: page ? page.height : parent.height
        rotation: page ? page.rotation : 0
        z: 100

        PlayerBar {
            id: playerBar
            anchors.bottom: parent.bottom
            width: parent.width
            z: 100
            // Replaced by the PlayerPanel in landscape
            visible: !appWindow.landscapeLayout
        }

        PlayerPanel {
            id: playerPanel
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: appWindow.playerPanelFullWidth
            z: 100
            barColor: playerBar.color
            shown: appWindow.landscapeLayout && appWindow.currentStation !== null && !playerBar.isHiddenPage
        }

        // --- One-time hints above the PlayerBar, one after the other:
        // 1. the station name opens the station info (the pulley entry for it
        //    was removed), 2. the arrow expands the bar (recent tracks, sleep
        //    timer - the moon only exists in the expanded bar).
        // Each appears 1.5 s after the PlayerBar is there (the second one 1.5 s
        // after the first is gone), disappears on tap or after 8 s - and never
        // comes back. The first also goes when the station info is opened, the
        // second when the bar is expanded (also if that happens before it was
        // ever shown).
        InteractionHintLabel {
            id: playerBarHint
            anchors.bottom: playerBar.top
            width: parent.width
            z: 101
            text: qsTr("Tap the station name for station info")
            property bool shown: false
            opacity: shown && !playerBar.isHiddenPage ? 1.0 : 0.0
            visible: opacity > 0
            Behavior on opacity { FadeAnimation { duration: 400 } }

            MouseArea {
                anchors.fill: parent
                onClicked: playerBarHint.dismiss()
            }

            function dismiss() {
                if (shown) {
                    shown = false
                    playerBarHintHideTimer.stop()
                    appSettingsInstance.playerBarHintShown = true
                    // Next one in the chain
                    if (!appSettingsInstance.playerBarExpandHintShown) {
                        playerBarHintTimer.restart()
                    }
                }
            }
        }

        InteractionHintLabel {
            id: playerBarExpandHint
            anchors.bottom: playerBar.top
            width: parent.width
            z: 101
            text: qsTr("Tap the arrow for recent tracks and the sleep timer")
            property bool shown: false
            opacity: shown && !playerBar.isHiddenPage ? 1.0 : 0.0
            visible: opacity > 0
            Behavior on opacity { FadeAnimation { duration: 400 } }

            MouseArea {
                anchors.fill: parent
                onClicked: playerBarExpandHint.dismiss()
            }

            function dismiss() {
                if (shown) {
                    shown = false
                    playerBarExpandHintHideTimer.stop()
                }
                appSettingsInstance.playerBarExpandHintShown = true
            }
        }

        readonly property bool playerBarHintsPending: !appSettingsInstance.playerBarHintShown
                                                      || !appSettingsInstance.playerBarExpandHintShown

        Timer {
            id: playerBarHintTimer
            interval: 1500
            onTriggered: {
                // Never two hints at the same time: wait for the swipe hint
                if (ringHint.active) {
                    restart()
                    return
                }
                // The hints point at the PlayerBar - not shown in landscape
                // (they come later in portrait, the flags stay unset)
                if (!appWindow.currentStation || playerBar.isHiddenPage || appWindow.landscapeLayout) {
                    return
                }
                if (!appSettingsInstance.playerBarHintShown) {
                    playerBarHint.shown = true
                    playerBarHintHideTimer.start()
                } else if (!appSettingsInstance.playerBarExpandHintShown && !playerBar.expanded) {
                    playerBarExpandHint.shown = true
                    playerBarExpandHintHideTimer.start()
                }
            }
        }

        Timer {
            id: playerBarHintHideTimer
            interval: 8000
            onTriggered: playerBarHint.dismiss()
        }

        Timer {
            id: playerBarExpandHintHideTimer
            interval: 8000
            onTriggered: playerBarExpandHint.dismiss()
        }

        Connections {
            target: appWindow
            onCurrentStationChanged: {
                if (appWindow.playerBarHintsPending && appWindow.currentStation
                        && !playerBarHint.shown && !playerBarExpandHint.shown) {
                    playerBarHintTimer.restart()
                }
            }
        }

        Connections {
            target: playerBar
            onExpandedChanged: {
                if (playerBar.expanded) {
                    playerBarExpandHint.dismiss()
                }
            }
        }

        // --- One-time hint on the first start: swiping between the ring pages.
        // Starts 1 s after the start, only on the start page; ends after its
        // last run or on any page change - and never comes back.
        RingHint {
            id: ringHint
            anchors.fill: parent
            anchors.rightMargin: appWindow.playerPanelWidth
            bottomMargin: appWindow.playerBarHeight
            z: 101
            onFinished: appSettingsInstance.ringHintShown = true
        }

        Timer {
            id: ringHintTimer
            interval: 1000
            onTriggered: {
                if (appSettingsInstance.ringHintShown) return
                if (pageStack.currentPage === ringTopStationsPage) {
                    ringHint.start()
                } else if (pageStack.currentPage && pageStack.currentPage.ringMember) {
                    // Already swiped by themselves - no hint needed
                    appSettingsInstance.ringHintShown = true
                }
            }
        }

        Connections {
            target: pageStack
            onCurrentPageChanged: ringHint.stop()
        }

        MessageBanner {
            id: messageBanner
            // Centred over the page area (left of the player panel in landscape)
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: -appWindow.playerPanelWidth / 2
            width: parent.width - appWindow.playerPanelWidth - 2 * Theme.horizontalPageMargin
            anchors.bottom: appWindow.landscapeLayout ? parent.bottom : playerBar.top
            anchors.bottomMargin: Theme.paddingLarge
            z: 101
        }
    }
}
