// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0

Rectangle {
    id: playerBar
    width: parent.width

    // Takes all touches on the bar that no control inside handles (e.g. the
    // title preview with fewer than 3 titles, which does not scroll) - they
    // must not reach the page behind the bar and scroll it.
    // A clearly vertical swipe opens (up) or closes (down) the expanded area,
    // in addition to the button (as in Sailcast). Left/right swipes are not
    // touched (they page through the ring); controls keep their own touches.
    property bool _swiped: false
    function swipeEnded(dx, dy) {
        if (_swiped) {
            return
        }
        // long enough, and steeper than about 50 degrees
        if (Math.abs(dy) < Theme.paddingLarge * 2 || Math.abs(dy) < 1.2 * Math.abs(dx)) {
            return
        }
        if (dy < 0 && !expanded) {
            expanded = true
            _swiped = true
        } else if (dy > 0 && expanded) {
            expanded = false
            _swiped = true
        }
    }

    MouseArea {
        anchors.fill: parent
        preventStealing: true
        property real _x0: 0
        property real _y0: 0
        onPressed: {
            _x0 = mouse.x; _y0 = mouse.y; playerBar._swiped = false
        }
        // acts while the finger moves (a release outside may never arrive)
        onPositionChanged: playerBar.swipeEnded(mouse.x - _x0, mouse.y - _y0)
        onReleased: playerBar.swipeEnded(mouse.x - _x0, mouse.y - _y0)
        onWheel: wheel.accepted = true
    }

    // Pages without a PlayerBar: Settings and its sub-pages, About, the country picker, the
    // homepage dialog and the favourites management (editing pages)
    readonly property bool isHiddenPage: {
        var page = pageStack.currentPage
        return page && (page.objectName === "settingsPage"
                        || page.objectName === "settingsPlaybackPage"
                        || page.objectName === "settingsDiscoverPage"
                        || page.objectName === "settingsBackupPage"
                        || page.objectName === "settingsPrivacyPage"
                        || page.objectName === "aboutPage"
                        || page.objectName === "countryPickerPage"
                        || page.objectName === "homepageDialog"
                        || page.objectName === "favoritesPage"
                        || page.objectName === "groupNameDialog"
                        || page.objectName === "groupStationsDialog"
                        || page.objectName === "restorePage"
                        || page.objectName === "backupPage"
                        || page.objectName === "restoreConfirmDialog"
                        // Sailfish pickers (file picker for restoring)
                        || page.selectedContentProperties !== undefined
                        || page.objectName === "syncConflictPage")
    }

    // Smooth fade in/out via opacity and a Y offset
    opacity: isHiddenPage ? 0 : 1
    enabled: !isHiddenPage

    transform: Translate {
        y: isHiddenPage ? playerBar.height : 0
        Behavior on y { NumberAnimation { duration: 250; easing.type: Easing.InOutQuad } }
    }

    Behavior on opacity {
        NumberAnimation { duration: 200; easing.type: Easing.InOutQuad }
    }

    // Background: adaptive colour from the ambience. Hue of the highlight colour, saturation capped (no
    // garish bar with very saturated accents), fixed lightness (the bar
    // stands out the same way with dark or pale accents), then the contrast
    // to the highlight-coloured icons (heart, moon, arrow) is ensured
    // (>= 3:1, pushing the lightness further away if needed). Opaque on
    // purpose: the bar lies on top of scrolling lists. Re-evaluated
    // automatically when the ambience changes.
    color: adaptiveBarColor(Theme.highlightColor, Theme.colorScheme === Theme.LightOnDark)

    readonly property real barMaxSaturation: 0.45
    readonly property real barLightnessDark: 0.17
    readonly property real barLightnessLight: 0.88
    readonly property real barMinIconContrast: 3.0

    function adaptiveBarColor(accent, dark) {
        // RGB (0..1) -> HSL
        var r = accent.r, g = accent.g, b = accent.b
        var max = Math.max(r, g, b), min = Math.min(r, g, b)
        var h = 0, sat = 0, d = max - min
        if (d > 0) {
            var l0 = (max + min) / 2
            sat = l0 > 0.5 ? d / (2 - max - min) : d / (max + min)
            h = max === r ? (g - b) / d + (g < b ? 6 : 0)
              : max === g ? (b - r) / d + 2
              : (r - g) / d + 4
            h /= 6
        }
        sat = Math.min(sat, barMaxSaturation)

        var light = dark ? barLightnessDark : barLightnessLight
        var color = hslToRgb(h, sat, light)
        for (var step = 0; step < 12 && contrast(color, [r, g, b]) < barMinIconContrast; step++) {
            light = dark ? Math.max(0.05, light - 0.02) : Math.min(0.97, light + 0.02)
            color = hslToRgb(h, sat, light)
        }
        return Qt.rgba(color[0], color[1], color[2], 1.0)
    }

    function hslToRgb(h, s, l) {
        if (s === 0) {
            return [l, l, l]
        }
        function channel(p, q, t) {
            if (t < 0) t += 1
            if (t > 1) t -= 1
            if (t < 1 / 6) return p + (q - p) * 6 * t
            if (t < 1 / 2) return q
            if (t < 2 / 3) return p + (q - p) * (2 / 3 - t) * 6
            return p
        }
        var q = l < 0.5 ? l * (1 + s) : l + s - l * s
        var p = 2 * l - q
        return [channel(p, q, h + 1 / 3), channel(p, q, h), channel(p, q, h - 1 / 3)]
    }

    // Contrast ratio of two RGB colours (WCAG relative luminance)
    function contrast(a, b) {
        function luminance(c) {
            var lin = c.map(function(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) })
            return 0.2126 * lin[0] + 0.7152 * lin[1] + 0.0722 * lin[2]
        }
        var x = luminance(a), y = luminance(b)
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
    }

    // Expanded state (kept when switching pages)
    property bool expanded: false

    // The expanded bar shows the latest titles of the current station and
    // "Open track history" (the same block as on the station info page).
    // The station history is not shown here: it is on the start page.
    // Titles loaded for the scrollable preview (3 visible, see TrackPreview)
    readonly property int previewCount: 30

    // The song that is playing is the first one in the list below the expanded
    // bar: the second line then shows the country instead of repeating it
    property bool currentTrackListed: false

    // The preview is only rebuilt while it can be seen: expanded and the
    // app in the foreground. Changes in between just mark it as outdated.
    readonly property bool listsOnScreen: expanded && Qt.application.state === Qt.ApplicationActive
    property bool trackListDirty: true

    onListsOnScreenChanged: refreshListsIfNeeded()

    function refreshListsIfNeeded() {
        if (!listsOnScreen || !trackListDirty) {
            return
        }
        trackListDirty = false
        currentTrackListed = false
        historyModel.clear()
        if (!appWindow || !appWindow.currentStation || !appWindow.currentStation.name) {
            return
        }
        var history = appWindow.persistentState.getTrackHistoryForStation(appWindow.currentStation.name, previewCount)
        for (var i = 0; i < history.length; i++) {
            historyModel.append(history[i])
        }
        currentTrackListed = history.length > 0 && history[0].title === appWindow.currentTrackTitle
    }

    ListModel { id: historyModel }

    Connections {
        target: appWindow ? appWindow : null
        ignoreUnknownSignals: true
        // A new title is stored right after this (then compared again); after
        // a reconnect the same title comes back without being stored
        onCurrentTrackTitleChanged: playerBar.currentTrackListed = historyModel.count > 0
            && historyModel.get(0).title === appWindow.currentTrackTitle
        onTrackHistoryUpdated: {
            playerBar.trackListDirty = true
            playerBar.refreshListsIfNeeded()
        }
    }

    function openTrackHistory() {
        if (!appWindow || !appWindow.currentStation) {
            return
        }
        expanded = false
        pageStack.push(Qt.resolvedUrl("pages/TrackHistoryPage.qml"), {
            targetStationKey: appWindow.currentStation.stationuuid || appWindow.currentStation.name || ""
        })
    }

    // Sleep timer: the moon button opens a row of durations above the bar
    property bool sleepSelectorOpen: false

    // Collapsing the bar also closes the duration row
    onExpandedChanged: {
        if (!expanded) {
            sleepSelectorOpen = false
        }
    }
    readonly property real sleepRowHeight: Theme.itemSizeSmall
    readonly property var sleepOptions: [5, 10, 20, 30, 45, 60]   // as in Sailcast

    // Height of the collapsed bar (the sleep row only exists while expanded)
    // Grows with the text (large system font): station name + title line
    // (same fonts as the labels in the bar), never below itemSizeLarge
    readonly property real collapsedHeight: Math.max(Theme.itemSizeLarge,
        nameMetrics.height + trackMetrics.height + 2 * Theme.paddingMedium)
    FontMetrics { id: trackMetrics; font.pixelSize: Theme.fontSizeTiny }
    FontMetrics { id: nameMetrics; font.pixelSize: Theme.fontSizeSmall; font.bold: true }

    height: {
        var sleep = sleepSelectorOpen ? sleepRowHeight : 0
        if (!expanded) return sleep + collapsedHeight
        return sleep + collapsedHeight + expandedColumn.height
    }

    Behavior on height {
        NumberAnimation { duration: 200; easing.type: Easing.OutQuad }
    }

    visible: appWindow !== null

    function checkIsFavorite() {
        if (!appWindow || !appWindow.currentStation || !appWindow.currentStation.url) {
            return false
        }
        if (!appWindow.favoritesStore || typeof appWindow.favoritesStore.isFavorite !== "function") {
            return false
        }
        return appWindow.favoritesStore.isFavorite(appWindow.currentStation.url)
    }

    property bool isCurrentFavorite: checkIsFavorite()

    Connections {
        target: (appWindow && appWindow.favoritesStore) ? appWindow.favoritesStore : null
        ignoreUnknownSignals: true
        onFavoritesChanged: {
            playerBar.isCurrentFavorite = playerBar.checkIsFavorite()
        }
    }

    Connections {
        target: appWindow ? appWindow : null
        ignoreUnknownSignals: true
        onCurrentStationChanged: {
            playerBar.isCurrentFavorite = playerBar.checkIsFavorite()
            playerBar.trackListDirty = true
            playerBar.refreshListsIfNeeded()
        }
    }

    Connections {
        target: appWindow ? appWindow.sleepTimer : null
        ignoreUnknownSignals: true
        onExpired: playerBar.sleepSelectorOpen = false
    }

    Separator {
        anchors.top: parent.top
        width: parent.width
        color: Theme.highlightColor
    }

    // --- Sleep timer durations (shown above the main bar) ---
    Item {
        id: sleepRow
        width: parent.width
        anchors.top: parent.top
        height: playerBar.sleepSelectorOpen ? playerBar.sleepRowHeight : 0
        clip: true
        opacity: playerBar.sleepSelectorOpen ? 1.0 : 0.0

        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
        Behavior on opacity { FadeAnimation { duration: 150 } }

        readonly property real cellWidth: (width - 2 * Theme.horizontalPageMargin) / (playerBar.sleepOptions.length + 2)

        Row {
            x: Theme.horizontalPageMargin
            height: playerBar.sleepRowHeight

            Repeater {
                model: playerBar.sleepOptions

                BackgroundItem {
                    id: sleepOption
                    width: sleepRow.cellWidth
                    height: parent.height
                    // Highlight the running duration
                    readonly property bool current: appWindow.sleepTimer.active
                                                    && modelData === appWindow.appSettings.sleepTimerMinutes

                    Label {
                        anchors.centerIn: parent
                        text: modelData
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: sleepOption.current
                        color: (sleepOption.current || sleepOption.highlighted) ? Theme.highlightColor : Theme.primaryColor
                    }

                    onClicked: {
                        // Remembered as the last used duration
                        appWindow.appSettings.sleepTimerMinutes = modelData
                        appWindow.sleepTimer.start(modelData)
                        playerBar.sleepSelectorOpen = false
                    }
                }
            }

            // Own duration (as in Sailcast): hours and minutes
            BackgroundItem {
                id: otherOption
                width: sleepRow.cellWidth
                height: parent.height
                readonly property bool current: appWindow.sleepTimer.active
                                                && playerBar.sleepOptions.indexOf(appWindow.appSettings.sleepTimerMinutes) < 0

                Label {
                    anchors.centerIn: parent
                    text: "…"
                    font.pixelSize: Theme.fontSizeSmall
                    font.bold: otherOption.current
                    color: (otherOption.current || otherOption.highlighted) ? Theme.highlightColor : Theme.primaryColor
                }

                onClicked: {
                    playerBar.sleepSelectorOpen = false
                    appWindow.chooseSleepTime()
                }
            }

            // Last cell: unit label, or a stop button while the timer runs
            Item {
                width: sleepRow.cellWidth
                height: parent.height

                Label {
                    anchors.centerIn: parent
                    visible: !appWindow.sleepTimer.active
                    text: qsTr("min")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                }

                IconButton {
                    anchors.centerIn: parent
                    visible: appWindow.sleepTimer.active
                    icon.source: "image://theme/icon-m-clear"
                    onClicked: {
                        appWindow.sleepTimer.cancel()
                        playerBar.sleepSelectorOpen = false
                    }
                }
            }
        }
    }

    // --- Main bar (compact view) ---
    Item {
        id: mainBar
        width: parent.width
        height: playerBar.collapsedHeight
        anchors.top: sleepRow.bottom

        Row {
            anchors.fill: parent
            anchors.leftMargin: Theme.horizontalPageMargin
            anchors.rightMargin: Theme.horizontalPageMargin
            spacing: Theme.paddingMedium

            BackgroundItem {
                width: parent.width - (sleepButton.visible ? sleepButton.width + parent.spacing : 0)
                       - expandIcon.width - favoriteButton.width - playGap.width - playButton.width - (parent.spacing * 4)
                height: parent.height
                anchors.verticalCenter: parent.verticalCenter
                enabled: appWindow && appWindow.currentStation && (appWindow.currentStation.name || appWindow.currentStation.stationuuid)

                // This area covers most of the bar and takes the touches
                // before the MouseArea under the controls sees them, so the
                // swipe has to be watched here as well (as in Sailcast)
                property real _x0: 0
                property real _y0: 0
                onPressed: {
                    _x0 = mouse.x; _y0 = mouse.y; playerBar._swiped = false
                }
                onPositionChanged: playerBar.swipeEnded(mouse.x - _x0, mouse.y - _y0)
                onReleased: playerBar.swipeEnded(mouse.x - _x0, mouse.y - _y0)

                // a swipe that began here is no tap
                onClicked: {
                    if (!playerBar._swiped && appWindow && appWindow.currentStation) {
                        appWindow.openStationInfo(appWindow.currentStation)
                    }
                }

                Row {
                    anchors.fill: parent
                    spacing: Theme.paddingMedium

                    Item {
                        id: artBox
                        width: Theme.iconSizeMedium
                        height: Theme.iconSizeMedium
                        anchors.verticalCenter: parent.verticalCenter

                        property string albumUrl: (appWindow && appWindow.currentTrackArtUrl) ? appWindow.currentTrackArtUrl : ""
                        property string shownAlbumUrl: ""
                        property bool hasAlbum: false

                        onAlbumUrlChanged: {
                            if (albumUrl.length === 0) {
                                hasAlbum = false
                            } else if (albumUrl === shownAlbumUrl && albumImage.status === Image.Ready) {
                                hasAlbum = true
                            } else {
                                shownAlbumUrl = albumUrl
                            }
                        }

                        Image {
                            id: albumImage
                            anchors.fill: parent
                            source: artBox.shownAlbumUrl
                            onStatusChanged: {
                                if (status === Image.Ready) {
                                    artBox.hasAlbum = artBox.albumUrl.length > 0
                                } else if (status === Image.Error) {
                                    artBox.hasAlbum = false
                                }
                            }
                            sourceSize.width: width * 2
                            sourceSize.height: height * 2
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            smooth: true
                            visible: opacity > 0
                            opacity: artBox.hasAlbum ? 1.0 : 0.0
                            Behavior on opacity { FadeAnimation { duration: 400 } }
                        }

                        Rectangle {
                            id: logoBadge
                            property real t: artBox.hasAlbum ? 1.0 : 0.0
                            Behavior on t { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }

                            readonly property real badgeFactor: 0.46
                            readonly property real overhang: t * Theme.paddingSmall / 2

                            width: artBox.width * (1.0 - t * (1.0 - badgeFactor))
                            height: width
                            x: artBox.width - width + overhang
                            y: artBox.height - height + overhang
                            radius: width * 0.22 * t
                            // The tile comes from StationIcon itself
                            color: "transparent"

                            StationIcon {
                                id: favicon
                                shadow: artBox.hasAlbum
                                anchors.centerIn: parent
                                iconSize: Theme.iconSizeMedium
                                scale: (logoBadge.width * (1.0 - logoBadge.t * 0.22)) / Theme.iconSizeMedium
                                faviconUrl: (appWindow && appWindow.currentStation && appWindow.currentStation.favicon) ? appWindow.currentStation.favicon : ""
                                homepageUrl: (appWindow && appWindow.currentStation && appWindow.currentStation.homepage) ? appWindow.currentStation.homepage : ""
                                stationName: (appWindow && appWindow.currentStation && appWindow.currentStation.name) ? appWindow.currentStation.name : ""
                                stationuuid: (appWindow && appWindow.currentStation && appWindow.currentStation.stationuuid) ? appWindow.currentStation.stationuuid : ""
                            }
                        }

                        SleepBadge {
                            compact: true
                            x: -Theme.paddingSmall / 2
                            y: -Theme.paddingSmall / 2
                            z: 2
                        }
                    }

                    Column {
                        width: parent.width - artBox.width - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true

                        Label {
                            textFormat: Text.PlainText
                            text: (appWindow && appWindow.currentStation && (appWindow.currentStation.name || appWindow.currentStation.stationuuid)) ? appWindow.currentStation.name : qsTr("No station selected")
                            width: parent.width
                            truncationMode: TruncationMode.Fade
                            color: (appWindow && appWindow.currentStation && (appWindow.currentStation.name || appWindow.currentStation.stationuuid)) ? Theme.primaryColor : Theme.secondaryColor
                            font.pixelSize: Theme.fontSizeSmall
                            font.bold: true
                        }

                        Item {
                            id: marqueeContainer
                            width: parent.width
                            height: scrollingLabel.height
                            clip: true

                            readonly property string trackText: !appWindow ? ""
                                : appWindow.currentTrackDisplay.length > 0
                                  && !(playerBar.expanded && playerBar.currentTrackListed
                                       && appWindow.currentCountry.length > 0)
                                ? appWindow.currentTrackDisplay : appWindow.currentCountry

                            readonly property bool tooLong: scrollingLabel.width > width
                            // Paused while the app is in the background
                            readonly property bool scrolls: tooLong && !!appWindow && appWindow.isPlaying
                                && Qt.application.state === Qt.ApplicationActive

                            // Every change starts again from the beginning. The
                            // animation only takes over a new target when it is
                            // started, and only once the widths are settled: a
                            // long title after a short one ran to the right
                            function restartScrolling() {
                                bounceAnimation.stop()
                                scrollingLabel.x = 0
                                scrollTimer.restart()
                            }
                            onScrollsChanged: restartScrolling()
                            onWidthChanged: restartScrolling()

                            Timer {
                                id: scrollTimer
                                interval: 100
                                onTriggered: if (marqueeContainer.scrolls) bounceAnimation.start()
                            }

                            // Not moving (paused, app in the background): from
                            // the start, faded out at the edge
                            Label {
                                width: parent.width
                                visible: marqueeContainer.tooLong && !bounceAnimation.running
                                textFormat: Text.PlainText
                                text: marqueeContainer.trackText
                                color: Theme.secondaryColor
                                font.pixelSize: Theme.fontSizeTiny
                                truncationMode: TruncationMode.Fade
                            }

                            Label {
                                id: scrollingLabel
                                visible: !marqueeContainer.tooLong || bounceAnimation.running
                                textFormat: Text.PlainText
                                text: marqueeContainer.trackText
                                color: Theme.secondaryColor
                                font.pixelSize: Theme.fontSizeTiny
                                x: 0

                                NumberAnimation {
                                    id: bounceAnimation
                                    target: scrollingLabel
                                    property: "x"
                                    from: 0
                                    to: -(scrollingLabel.width - marqueeContainer.width + Theme.paddingMedium)
                                    duration: Math.max(3000, (scrollingLabel.width * 30))
                                    loops: Animation.Infinite
                                    easing.type: Easing.InOutQuad
                                }

                                onTextChanged: marqueeContainer.restartScrolling()
                                onWidthChanged: marqueeContainer.restartScrolling()
                            }
                        }
                    }
                }
            }

            // Sleep timer button: a moon, highlighted while the timer runs.
            // Drawn like the SleepBadge (light circle + offset circle in the
            // bar colour), so it needs no extra icon file.
            // Only shown while the bar is expanded - in the compact bar the
            // space is needed for the song title.
            MouseArea {
                id: sleepButton
                visible: playerBar.expanded
                // Touch area of a regular IconButton; the moon itself stays small
                width: Theme.itemSizeSmall
                height: Theme.itemSizeSmall
                anchors.verticalCenter: parent.verticalCenter
                enabled: appWindow && appWindow.currentStation && (appWindow.currentStation.name || appWindow.currentStation.stationuuid)
                opacity: enabled ? 1.0 : 0.4
                onClicked: playerBar.sleepSelectorOpen = !playerBar.sleepSelectorOpen

                readonly property color moonColor: (pressed || playerBar.sleepSelectorOpen || appWindow.sleepTimer.active)
                                                   ? Theme.highlightColor : Theme.primaryColor

                Item {
                    anchors.centerIn: parent
                    width: Math.round(Theme.iconSizeSmall * 0.85)
                    height: width
                    clip: true

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: sleepButton.moonColor
                    }
                    Rectangle {
                        width: parent.width
                        height: parent.height
                        radius: width / 2
                        color: playerBar.color
                        x: parent.width * 0.38
                        y: -parent.height * 0.22
                    }
                }
            }

            IconButton {
                id: expandIcon
                anchors.verticalCenter: parent.verticalCenter
                icon.source: playerBar.expanded ? "image://theme/icon-m-down" : "image://theme/icon-m-up"
                icon.color: playerBar.expanded ? Theme.highlightColor : Theme.secondaryColor
                enabled: appWindow && appWindow.currentStation && (appWindow.currentStation.name || appWindow.currentStation.stationuuid)
                opacity: enabled ? 1.0 : 0.4
                onClicked: playerBar.expanded = !playerBar.expanded
            }

            IconButton {
                id: favoriteButton
                anchors.verticalCenter: parent.verticalCenter
                icon.source: playerBar.isCurrentFavorite ? "image://theme/icon-m-favorite-selected" : "image://theme/icon-m-favorite"
                icon.color: playerBar.isCurrentFavorite ? Theme.highlightColor : Theme.primaryColor
                // As the "next" button of the Sailcast player bar: smaller and
                // dimmer, so play stays the one large button; the highlight
                // colour of a favourite still shows
                scale: 0.8
                enabled: appWindow && appWindow.currentStation && (appWindow.currentStation.url || appWindow.currentStation.stationuuid)
                opacity: !enabled ? 0.4 : (playerBar.isCurrentFavorite ? 1.0 : 0.75)

                onClicked: {
                    if (appWindow && appWindow.currentStation && appWindow.favoritesStore) {
                        appWindow.toggleCurrentFavorite()
                        playerBar.isCurrentFavorite = playerBar.checkIsFavorite()
                    }
                }
            }

            // Gap before the large play button (as Sailcast)
            Item {
                id: playGap
                width: Theme.paddingLarge
                height: 1
            }

            // Large, the same symbol as in Sailcast
            IconButton {
                id: playButton
                anchors.verticalCenter: parent.verticalCenter
                icon.source: (appWindow && appWindow.playbackWanted) ? "image://theme/icon-l-pause" : "image://theme/icon-l-play"
                icon.color: Theme.primaryColor
                enabled: appWindow && appWindow.currentStation && (appWindow.currentStation.name || appWindow.currentStation.stationuuid)
                opacity: enabled ? 1.0 : 0.4

                onClicked: {
                    if (appWindow && typeof appWindow.togglePlayback === "function") {
                        appWindow.togglePlayback("player bar")
                    }
                }
            }
        }
    }

    // --- Expandable area ---
    Item {
        id: expandedContent
        width: parent.width
        anchors.top: mainBar.bottom
        anchors.bottom: parent.bottom
        visible: opacity > 0
        opacity: playerBar.expanded ? 1.0 : 0.0
        clip: true

        Behavior on opacity {
            FadeAnimation { duration: 150 }
        }

        Column {
            id: expandedColumn
            width: parent.width

            Separator {
                width: parent.width
                color: Theme.highlightColor
                horizontalAlignment: Qt.AlignHCenter
            }

            SectionHeader {
                text: qsTr("Track history")
            }

            TrackPreview {
                width: parent.width
                visible: historyModel.count > 0
                model: historyModel
                onOpenClicked: playerBar.openTrackHistory()
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: Theme.itemSizeSmall
                visible: historyModel.count === 0
                verticalAlignment: Text.AlignVCenter
                text: qsTr("No tracks for this station")
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeSmall
                truncationMode: TruncationMode.Fade
            }
        }
    }
}
