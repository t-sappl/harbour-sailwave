// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import "../"
import "../RadioApi.js" as RadioApi
import "../CountryData.js" as CountryData

Page {
    id: page
    objectName: "stationInfoPage"

    property var station: appWindow.currentStation
    property var stationInfo: null
    property string homepageOverride: ""
    property bool loading: false

    // Voting: the own last vote (ms, 0 = never); voted within the last day
    // (Sailwave's rule: one vote per station per day, see voteForStation);
    // a vote request running right now
    property bool hasVoted: false
    property double lastVote: 0
    property bool votePending: false

    // Reachability from radio-browser's own stream check: "broken" (last
    // check failed) or "missing" (no longer listed) - see loadInfo
    property string streamHealth: ""

    // The track history section shows only the latest few titles; the full
    // list is one tap away ("Open track history")
    // Titles loaded for the scrollable preview (3 visible, see TrackPreview)
    readonly property int historyPreviewCount: 30

    property bool historyCollapsed: false
    property bool similarCollapsed: false

    // "More: votes and details" is open
    property bool showMore: false

    readonly property string countryName: CountryData.displayName(currentVal("countrycode"), currentVal("country"))
    readonly property var allTags: RadioApi.splitList(currentVal("tags"), false)
    readonly property var shownTags: RadioApi.displayTags(currentVal("tags"), 3)
    // "MP3 · 128 kbps", as far as it is known
    readonly property string formatText: {
        var parts = []
        var codec = String(currentVal("codec") || "").toUpperCase()
        var bitrate = Number(currentVal("bitrate")) || 0
        if (codec.length > 0 && codec !== "UNKNOWN") parts.push(codec)
        if (bitrate > 0) parts.push(bitrate + " kbps")
        return parts.join(" · ")
    }
    // The homepage without "https://" and trailing slash
    readonly property string homepageText: effectiveHomepage.replace(/^https?:\/\//i, "").replace(/\/$/, "")
    readonly property string homepageAddress: RadioApi.homepageAddress(effectiveHomepage)

    readonly property bool isThisStationActive: {
        var current = appWindow.currentStation
        if (!current) return false
        var uuid = currentVal("stationuuid")
        if (uuid !== "") return current.stationuuid === uuid
        return currentVal("url") !== "" && current.url === currentVal("url")
    }

    function togglePlay() {
        var targetStation = stationInfo ? stationInfo : station
        if (!targetStation) return
        if (isThisStationActive) {
            appWindow.togglePlayback("station info")
        } else {
            appWindow.playStation(targetStation, "station info")
        }
    }

    // "Similar stations ›": opens the section and scrolls to it. Shortly
    // after: an opened section is laid out only then
    function scrollToSimilar() {
        similarCollapsed = false
        scrollTimer.restart()
    }

    Timer {
        id: scrollTimer
        interval: 60
        onTriggered: {
            var target = similarHeader.mapToItem(contentColumn, 0, 0).y
            var lowest = Math.max(0, flickable.contentHeight - flickable.height)
            scrollAnimation.to = Math.max(0, Math.min(target, lowest))
            scrollAnimation.restart()
        }
    }

    NumberAnimation {
        id: scrollAnimation
        target: flickable
        property: "contentY"
        duration: 300
        easing.type: Easing.InOutQuad
    }

    // Helper function to fetch data from either stationInfo or station
    function currentVal(key) {
        // The name as shown everywhere else (whitespace tidied up)
        if (key === "name") {
            return RadioApi.cleanName(rawVal("name"))
        }
        return rawVal(key)
    }

    function rawVal(key) {
        if (stationInfo && stationInfo[key] !== undefined && stationInfo[key] !== null && stationInfo[key] !== "") {
            return stationInfo[key]
        }
        if (station && station[key] !== undefined && station[key] !== null) {
            return station[key]
        }
        return ""
    }

    // Manually corrected homepage wins over the one from radio-browser.info
    readonly property string effectiveHomepage: homepageOverride.length > 0 ? homepageOverride : currentVal("homepage")

    onStationChanged: {
        if (station) {
            stationInfo = null
            loadHomepageOverride()
            loadSectionStates()
            refreshVoteStatus()
            refreshTrackHistory()
            loadInfo()
        }
    }

    SilicaFlickable {
        id: flickable
        anchors.fill: parent
        // Ends above the collapsed PlayerBar (see appWindow.playerBarBaseHeight);
        // the content only adds room for the expanded part of the bar
        anchors.bottomMargin: appWindow.playerBarBaseHeight
        // In landscape left of the player panel
        anchors.rightMargin: appWindow.playerPanelWidth
        contentHeight: contentColumn.height + appWindow.playerBarOverlap + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("Refresh")
                enabled: station !== null
                onClicked: loadInfo()
            }
        }

        Column {
            id: contentColumn
            width: parent.width

            PageHeader {
                id: pageHeader
                // Text from radio-browser.info
                title: station ? RadioApi.noMarkup(currentVal("name")) : qsTr("Station info")
                description: station ? RadioApi.noMarkup(page.countryName) : ""
            }

            InfoLabel {
                visible: !station
                text: qsTr("No station selected")
            }
            Label {
                visible: !station
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
                text: qsTr("Select a station from the list or start playing one.")
            }

            // Main container, visible once a station is available
            Column {
                width: parent.width
                visible: station !== null
                spacing: 0

                // Logo on the left, the essentials next to it (as the podcast
                // page of Sailcast)
                Row {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    spacing: Theme.paddingLarge

                    StationIcon {
                        id: logo
                        faviconUrl: currentVal("favicon")
                        homepageUrl: effectiveHomepage
                        stationuuid: currentVal("stationuuid")
                        stationName: currentVal("name")
                        iconSize: Theme.itemSizeExtraLarge
                    }

                    Column {
                        id: headColumn
                        width: parent.width - logo.width - parent.spacing
                        spacing: Theme.paddingSmall / 2

                        Label {
                            width: parent.width
                            visible: text.length > 0
                            textFormat: Text.PlainText
                            text: page.formatText
                            wrapMode: Text.Wrap
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.highlightColor
                        }

                        Label {
                            width: parent.width
                            visible: text.length > 0
                            textFormat: Text.PlainText
                            text: page.shownTags.join(", ")
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryHighlightColor
                        }

                        // Only a web address becomes a link. A corrected
                        // homepage is shown in italics
                        BackgroundItem {
                            id: homepageItem
                            width: parent.width
                            height: homepageLabel.height + 2 * Theme.paddingSmall
                            visible: page.homepageAddress.length > 0
                            onClicked: Qt.openUrlExternally(page.homepageAddress)

                            Label {
                                id: homepageLabel
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, homepageItem.width - homepageArrow.width)
                                textFormat: Text.PlainText
                                text: page.homepageText
                                truncationMode: TruncationMode.Fade
                                font.pixelSize: Theme.fontSizeExtraSmall
                                font.italic: page.homepageOverride.length > 0
                                color: homepageItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                            }
                            Label {
                                id: homepageArrow
                                anchors.left: homepageLabel.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: " ›"
                                font.pixelSize: Theme.fontSizeExtraSmall
                                color: homepageLabel.color
                            }
                        }

                        Row {
                            spacing: Theme.paddingMedium

                            // The round button of the player bar, a little smaller
                            IconButton {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Theme.itemSizeSmall
                                height: Theme.itemSizeSmall
                                icon.width: Theme.itemSizeSmall
                                icon.height: Theme.itemSizeSmall
                                icon.sourceSize.width: Theme.itemSizeSmall
                                icon.sourceSize.height: Theme.itemSizeSmall
                                icon.source: page.isThisStationActive && appWindow.playbackWanted
                                             ? "image://theme/icon-l-pause" : "image://theme/icon-l-play"
                                icon.color: Theme.primaryColor
                                onClicked: page.togglePlay()
                            }

                            IconButton {
                                id: favoriteButton
                                anchors.verticalCenter: parent.verticalCenter
                                readonly property string targetUrl: currentVal("url")
                                visible: targetUrl.length > 0
                                width: Theme.itemSizeSmall
                                height: Theme.itemSizeExtraSmall
                                icon.source: appWindow.favoritesStore.isFavorite(targetUrl)
                                             ? "image://theme/icon-m-favorite-selected"
                                             : "image://theme/icon-m-favorite"
                                icon.color: appWindow.favoritesStore.isFavorite(targetUrl)
                                            ? Theme.highlightColor : Theme.primaryColor
                                onClicked: appWindow.favoritesStore.toggle({
                                    name: currentVal("name"),
                                    url: currentVal("url"),
                                    url_resolved: currentVal("url_resolved"),
                                    country: currentVal("country"),
                                    codec: currentVal("codec"),
                                    bitrate: currentVal("bitrate"),
                                    stationuuid: currentVal("stationuuid"),
                                    favicon: currentVal("favicon"),
                                    homepage: currentVal("homepage"),
                                    tags: currentVal("tags"),
                                    language: currentVal("language"),
                                    countrycode: currentVal("countrycode")
                                })
                            }

                            // Loading the full details: the page already shows
                            // the data known from the list. Its place is kept,
                            // so nothing moves when it stops
                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: loadIndicator.width
                                height: Theme.itemSizeExtraSmall
                                BusyIndicator {
                                    id: loadIndicator
                                    anchors.verticalCenter: parent.verticalCenter
                                    size: BusyIndicatorSize.Small
                                    running: page.loading
                                }
                            }
                        }
                    }
                }

                // A problem is always visible, with the way out next to it
                Column {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    visible: page.streamHealth.length > 0

                    Item { width: 1; height: Theme.paddingMedium }
                    Flow {
                        width: parent.width
                        spacing: Theme.paddingMedium

                        Label {
                            width: Math.min(implicitWidth, parent.width)
                            height: Math.max(implicitHeight, Theme.itemSizeExtraSmall)
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.Wrap
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.errorColor
                            text: page.streamHealth === "broken" ? qsTr("Not reachable at the moment")
                                                                 : qsTr("No longer listed at radio-browser.info")
                        }
                        ActionPill {
                            text: qsTr("Find alternative")
                            onClicked: appWindow.searchStationsFor(currentVal("name"))
                        }
                    }
                }

                // "Similar stations ›" on the left, "More" / "Less" on the
                // right. Large font: only "More" without the explanation; one
                // below the other on the left if even that does not fit
                Item {
                    id: linkRow
                    width: parent.width
                    readonly property real freeWidth: width - 4 * Theme.horizontalPageMargin
                        - moreChevron.width - Theme.paddingSmall
                        - (similarLink.visible ? similarLinkLabel.implicitWidth : 0)
                    readonly property bool longFits: longMetrics.advanceWidth <= freeWidth
                    // The same for "More" and "Less", so nothing moves on a tap
                    readonly property bool stacked: similarLink.visible && !longFits
                        && Math.max(shortMetrics.advanceWidth, lessMetrics.advanceWidth) > freeWidth

                    TextMetrics { id: longMetrics; font: moreLabel.font; text: qsTr("More: votes and details") }
                    TextMetrics { id: shortMetrics; font: moreLabel.font; text: qsTr("More") }
                    TextMetrics { id: lessMetrics; font: moreLabel.font; text: qsTr("Less") }
                    readonly property real rowHeight: Math.max(Theme.itemSizeExtraSmall,
                                                               moreLabel.height + 2 * Theme.paddingSmall)
                    height: Theme.paddingSmall + (stacked ? 2 : 1) * rowHeight

                    BackgroundItem {
                        id: similarLink
                        visible: similarStationsModel.count > 0
                        y: Theme.paddingSmall
                        width: similarLinkLabel.width + 2 * Theme.horizontalPageMargin
                        height: linkRow.rowHeight
                        onClicked: page.scrollToSimilar()

                        Label {
                            id: similarLinkLabel
                            x: Theme.horizontalPageMargin
                            anchors.verticalCenter: parent.verticalCenter
                            text: (page.similarByCountry ? qsTr("Popular in this country") : qsTr("Similar stations")) + " ›"
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: similarLink.highlighted ? Theme.highlightColor : Theme.secondaryHighlightColor
                        }
                    }

                    BackgroundItem {
                        id: moreLink
                        x: linkRow.stacked ? 0 : linkRow.width - width
                        y: Theme.paddingSmall + (linkRow.stacked ? linkRow.rowHeight : 0)
                        width: moreLabel.width + Theme.paddingSmall + moreChevron.width + 2 * Theme.horizontalPageMargin
                        height: linkRow.rowHeight
                        onClicked: page.showMore = !page.showMore

                        Label {
                            id: moreLabel
                            x: Theme.horizontalPageMargin
                            anchors.verticalCenter: parent.verticalCenter
                            text: page.showMore ? lessMetrics.text
                                  : linkRow.longFits ? longMetrics.text : shortMetrics.text
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: moreLink.highlighted ? Theme.highlightColor : Theme.secondaryHighlightColor
                        }

                        // Points down for "More" and up for "Less". Mirrored, not
                        // turned the other way: the glyph sits below the middle of
                        // the line, turning would move it sideways
                        FoldChevron {
                            id: moreChevron
                            anchors.left: moreLabel.right
                            anchors.leftMargin: Theme.paddingSmall
                            anchors.verticalCenter: parent.verticalCenter
                            rotation: 90
                            transform: Scale {
                                origin.y: moreChevron.height / 2
                                yScale: page.showMore ? -1 : 1
                            }
                            tint: moreLabel.color
                        }
                    }
                }

                Column {
                    width: parent.width
                    visible: page.showMore

                    StatTiles {
                        tiles: [
                            { value: "" + (Number(currentVal("votes")) || 0), label: qsTr("Votes") },
                            { value: "" + (Number(currentVal("clickcount")) || 0), label: qsTr("Plays") }
                        ]
                    }

                    Item { width: 1; height: Theme.paddingMedium }

                    ActionPill {
                        visible: currentVal("stationuuid").length > 0
                        x: Theme.horizontalPageMargin
                        kind: (hasVoted || votePending) ? "secondary" : "primary"
                        text: (hasVoted || votePending) ? qsTr("Voted") : qsTr("Vote for this station")
                        onClicked: {
                            var uuid = currentVal("stationuuid")
                            if (!uuid || votePending) {
                                return
                            }
                            if (hasVoted) {
                                appWindow.showMessage(qsTr("Voting for this station is possible again tomorrow"))
                                return
                            }
                            appWindow.voteForStation(uuid, false)
                        }
                    }

                    // When the own last vote was (also after the day is over, so
                    // it stays visible that this station was voted for before)
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * Theme.horizontalPageMargin
                        visible: page.lastVote > 0
                        text: qsTr("Last voted on %1").arg(Qt.formatDate(new Date(page.lastVote), Qt.DefaultLocaleShortDate))
                        wrapMode: Text.Wrap
                        color: Theme.secondaryHighlightColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }

                    TextSwitch {
                        id: recordSwitch
                        text: qsTr("Record track titles")
                        description: qsTr("Switch off for stations that only send text, such as news.")
                        visible: appWindow.appSettings.trackHistoryEnabled
                        automaticCheck: false
                        checked: !appWindow.isRecordingOff(page.station)
                        onClicked: appWindow.setRecordingOff(page.station, checked)
                    }

                    // --- Section: about this station ---
                    // Rows without a value are left out

                    SectionHeader {
                        text: qsTr("About this station")
                    }

                    // The full name if the page title cuts it off
                    DetailItem {
                        visible: titleMetrics.width > pageHeader.width - 3 * Theme.horizontalPageMargin
                        label: qsTr("Name")
                        value: RadioApi.noMarkup(currentVal("name"))
                    }
                    TextMetrics {
                        id: titleMetrics
                        font.pixelSize: Theme.fontSizeLarge
                        font.family: Theme.fontFamilyHeading
                        text: currentVal("name")
                    }
                    // The country itself is in the page header
                    DetailItem {
                        readonly property string regionName: String(currentVal("state") || "").trim()
                        // Some entries repeat the country as the state
                        // ("Spain · Spain")
                        visible: regionName.length > 0
                                 && regionName.toLowerCase() !== page.countryName.toLowerCase()
                                 && regionName.toLowerCase() !== String(currentVal("country") || "").toLowerCase()
                        label: qsTr("Region")
                        value: RadioApi.noMarkup(regionName)
                    }
                    DetailItem {
                        visible: String(currentVal("language") || "").length > 0
                        label: qsTr("Language")
                        // Separated with a bare comma: with a space the line
                        // can wrap
                        value: RadioApi.noMarkup(RadioApi.splitList(currentVal("language"), false).join(", "))
                    }
                    // Only if there are more than those next to the logo
                    DetailItem {
                        visible: page.allTags.length > page.shownTags.length
                        label: qsTr("Tags")
                        value: RadioApi.noMarkup(page.allTags.join(", "))
                    }
                    // Next to the logo only as a link
                    DetailItem {
                        visible: page.effectiveHomepage.length > 0 && page.homepageAddress.length === 0
                        label: qsTr("Homepage")
                        value: RadioApi.noMarkup(page.homepageText)
                    }

                    Item { width: 1; height: Theme.paddingMedium }

                    // Opens HomepageDialog. A corrected homepage is also used
                    // for the station logo fallback (Google favicon)
                    ActionPill {
                        x: Theme.horizontalPageMargin
                        visible: currentVal("stationuuid").length > 0
                        text: page.effectiveHomepage.length > 0 ? qsTr("Edit homepage") : qsTr("Add homepage")
                        onClicked: page.openHomepageDialog()
                    }

                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * Theme.horizontalPageMargin
                        wrapMode: Text.Wrap
                        text: qsTr("Source: radio-browser.info")
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryColor
                    }
                }

                // --- Sections: track history and similar stations ---
                // Own collapsible headers, like on the other pages. The state
                // is remembered (the same for all stations).
                Item {
                    width: parent.width
                    height: Theme.paddingLarge
                    visible: trackHistoryModel.count > 0 || similarStationsModel.count > 0
                }

                BackgroundItem {
                    width: parent.width
                    height: Theme.itemSizeMedium
                    visible: trackHistoryModel.count > 0
                    onClicked: {
                        page.historyCollapsed = !page.historyCollapsed
                        page.saveSectionState("history", !page.historyCollapsed)
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.horizontalPageMargin
                        anchors.rightMargin: Theme.horizontalPageMargin
                        spacing: Theme.paddingMedium

                        // Not a SectionHeader: its text sits below the
                        // middle, the arrow would be too high next to it
                        Label {
                            text: qsTr("Track history")
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - expandIconHistory.width - parent.spacing
                            horizontalAlignment: Text.AlignRight
                            truncationMode: TruncationMode.Fade
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.highlightColor
                        }

                        FoldChevron {
                            id: expandIconHistory
                            anchors.verticalCenter: parent.verticalCenter
                            collapsed: page.historyCollapsed
                        }
                    }
                }

                // The latest titles + "Open track history" (shared with the PlayerBar)
                TrackPreview {
                    width: parent.width
                    visible: trackHistoryModel.count > 0 && !page.historyCollapsed
                    model: trackHistoryModel
                    onOpenClicked: page.openTrackHistory()
                }

                BackgroundItem {
                    id: similarHeader
                    width: parent.width
                    height: Theme.itemSizeMedium
                    visible: similarStationsModel.count > 0
                    onClicked: {
                        page.similarCollapsed = !page.similarCollapsed
                        page.saveSectionState("similar", !page.similarCollapsed)
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.horizontalPageMargin
                        anchors.rightMargin: Theme.horizontalPageMargin
                        spacing: Theme.paddingMedium

                        Label {
                            // Without tags the section shows popular stations of
                            // the station's country instead - with its own title,
                            // so it does not claim a similarity
                            text: page.similarByCountry ? qsTr("Popular in this country") : qsTr("Similar stations")
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - expandIconSimilar.width - parent.spacing
                            horizontalAlignment: Text.AlignRight
                            truncationMode: TruncationMode.Fade
                            font.pixelSize: Theme.fontSizeSmall
                            color: Theme.highlightColor
                        }

                        FoldChevron {
                            id: expandIconSimilar
                            anchors.verticalCenter: parent.verticalCenter
                            collapsed: page.similarCollapsed
                        }
                    }
                }

                Column {
                    width: parent.width
                    visible: similarStationsModel.count > 0 && !page.similarCollapsed

                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * Theme.horizontalPageMargin
                        visible: page.similarByCountry
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryHighlightColor
                        text: qsTr("This station has no tags, so popular stations of its country are shown.")
                    }

                    // Same row as in every other station list: tap plays the
                    // station, the (i) button opens its info page (replacing
                    // this one), the heart adds it to the favourites
                    Repeater {
                        model: similarStationsModel
                        delegate: StationDelegate {
                            width: parent.width
                            replaceInfoPage: true
                        }
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }


    ListModel { id: trackHistoryModel }
    ListModel { id: similarStationsModel }

    Component.onCompleted: {
        if (station) {
            loadSectionStates()
            loadHomepageOverride()
            refreshVoteStatus()
            refreshTrackHistory()
            loadInfo()
        }
    }

    // New songs of this station show up in the preview right away
    Connections {
        target: appWindow
        onTrackHistoryUpdated: page.refreshTrackHistory()
    }

    Connections {
        target: appWindow
        onVoteStarted: {
            if (stationuuid === currentVal("stationuuid")) {
                votePending = true
            }
        }
        onVoteRegistered: {
            var uuid = currentVal("stationuuid")
            if (uuid && stationuuid === uuid) {
                refreshVoteStatus()
                if (ok) {
                    loadInfo()
                }
            }
        }
    }

    // Open/closed state of both sections, the same for all stations
    // (default: both open). Stored like the collapse states of the start page.
    function loadSectionStates() {
        historyCollapsed = appWindow.persistentState.getCollapseState("stationInfoHistoryCollapsed", false)
        similarCollapsed = appWindow.persistentState.getCollapseState("stationInfoSimilarCollapsed", false)
    }

    function saveSectionState(section, expanded) {
        appWindow.persistentState.setCollapseState(section === "history" ? "stationInfoHistoryCollapsed"
                                                                         : "stationInfoSimilarCollapsed",
                                                   !expanded)
    }

    // The track history page for this station. Opened as a normal sub-page
    // on top of this info page (not the ring page), so swiping back returns
    // here. It scrolls to this station's entries and expands them.
    function openTrackHistory() {
        pageStack.push(Qt.resolvedUrl("TrackHistoryPage.qml"), {
            targetStationKey: currentVal("stationuuid") || currentVal("name")
        })
    }

    function refreshVoteStatus() {
        var uuid = currentVal("stationuuid")
        lastVote = uuid ? appWindow.persistentState.lastVoteTime(uuid) : 0
        hasVoted = lastVote > 0 && Date.now() - lastVote < appWindow.voteIntervalMs
        votePending = uuid ? appWindow.isVotePending(uuid) : false
    }

    function refreshTrackHistory() {
        trackHistoryModel.clear()
        var stationName = currentVal("name")
        if (!stationName) {
            return
        }
        var history = appWindow.persistentState.getTrackHistoryForStation(stationName, historyPreviewCount)
        for (var i = 0; i < history.length; i++) {
            trackHistoryModel.append(history[i])
        }
    }

    function loadHomepageOverride() {
        var uuid = currentVal("stationuuid")
        homepageOverride = uuid ? appWindow.persistentState.getHomepageOverride(uuid) : ""
    }

    function openHomepageDialog() {
        var dialog = pageStack.push(Qt.resolvedUrl("HomepageDialog.qml"), {
            originalHomepage: currentVal("homepage"),
            initialHomepage: effectiveHomepage
        })
        dialog.accepted.connect(function() {
            saveHomepageOverride(dialog.homepage)
        })
    }

    // An empty URL or the one from the station database removes the correction
    function saveHomepageOverride(newUrl) {
        var uuid = currentVal("stationuuid")
        if (!uuid) {
            return
        }
        if (newUrl.length === 0 || newUrl === currentVal("homepage")) {
            appWindow.persistentState.clearHomepageOverride(uuid)
            homepageOverride = ""
        } else {
            appWindow.persistentState.setHomepageOverride(uuid, newUrl)
            homepageOverride = newUrl
        }
        appWindow.homepageOverridesUpdated()
    }

    property int infoRequestId: 0

    function loadInfo() {
        stationInfo = null
        var myInfoId = ++infoRequestId

        var uuid = currentVal("stationuuid")
        if (!uuid) {
            requestSimilarStations()
            return
        }

        loading = true
        streamHealth = ""
        RadioApi.requestJson(RadioApi.apiUrl("stations/byuuid?uuids=") + encodeURIComponent(uuid), appWindow.apiUserAgent, function(results) {
            if (myInfoId !== infoRequestId) {
                // The page shows another station by now
                return
            }
            loading = false
            if (results && Array.isArray(results) && results.length === 0) {
                // Answer without the station: no longer listed
                streamHealth = "missing"
                requestSimilarStations()
            } else if (results && Array.isArray(results) && results.length > 0) {
                stationInfo = results[0]
                streamHealth = Number(stationInfo.lastcheckok) === 0 ? "broken" : ""
                loadSectionStates()
                refreshVoteStatus()
                refreshTrackHistory()
                requestSimilarStations()
            } else {
                // The data known from the list stays on screen; a message
                // instead of an inserted label keeps the layout in place
                appWindow.showMessage(qsTr("Could not load details"))
            }
        })
    }

    // --- Similar stations ---
    //
    // 1. Take the station's tags, without those that only name its own
    //    country or language. Type tags (RadioApi.isTypeTag: "public radio",
    //    "news", ...) describe the kind of station, not its programme.
    // 2. Ask radio-browser (most popular first, exact tag):
    //      - the first three genre (non-type) tags worldwide, in the
    //        station's language and in the user's home country (if it
    //        differs from the station's)
    //      - all tags (up to six, incl. type and brand tags such as
    //        "rtvslo") in the station's own country - finds sister stations
    //    All requests are sent at the same time. The targeted ones make sure
    //    there are enough matching candidates - the worldwide top lists are
    //    dominated by a few countries.
    // 3. Score every candidate: shared tags count most (type tags only
    //    within the same country), then the same country and language as the
    //    current station, then the home country and neighbouring countries.
    //    Candidates without any shared tag are dropped. Popularity only
    //    breaks ties and can never outweigh a matching country or language.
    // 4. Merge duplicates (the same station listed with several streams or
    //    bitrates) and show the 15 best matches.
    // The candidates are cached for 10 minutes per station, so opening the
    // same info page again needs no requests at all.

    property int similarRequestId: 0

    // Station name reduced to its core, for spotting duplicates: text in
    // brackets, codec/bitrate words and punctuation are removed, so
    // "Radio FFH (128k MP3)", "Radio FFH - 128 kbit" and "RADIO FFH AAC"
    // all become "radioffh".
    function normalizedName(name) {
        return String(name || "").toLowerCase()
                .replace(/\([^)]*\)|\[[^\]]*\]/g, " ")
                .replace(/\b(mp3|aac\+?|ogg|opus|flac|hq|hd|lq|stream|\d+\s*k(bit|bps|b)?(\/s)?)\b/g, " ")
                .replace(/[^a-z0-9\u00c0-\u024f]+/g, "")
    }

    // The up to 12 requests for similar stations each cost some time when
    // their answer arrives. They start only once the page has finished
    // sliding in, so the push animation stays smooth (seen in the QML
    // profiler as frame drops while the page opened).
    property bool similarPending: false

    onStatusChanged: {
        if (status === PageStatus.Active && similarPending) {
            similarPending = false
            loadSimilarStations()
        }
    }

    function requestSimilarStations() {
        if (status === PageStatus.Active) {
            similarPending = false
            loadSimilarStations()
        } else {
            similarPending = true
        }
    }

    // true: the station has no tags, so the section lists popular stations
    // of its country (and language, if known) instead of similar ones
    property bool similarByCountry: false

    // Up to two tags from the genres of the station's latest songs. A genre
    // counts with at least 2 of the titles and a share of at least 30 %,
    // and only with at least 3 titles with a known genre in total - so a
    // single (possibly wrongly matched) song decides nothing.
    function genreTagsFromHistory() {
        var stats = appWindow.persistentState.getGenreCounts(currentVal("stationuuid"), currentVal("name"), 50)
        if (stats.total < 3) {
            return []
        }
        var genres = []
        for (var g in stats.counts) {
            genres.push({ name: g, count: stats.counts[g] })
        }
        genres.sort(function(a, b) { return b.count - a.count })

        var tags = []
        for (var i = 0; i < genres.length && tags.length < 2; i++) {
            if (genres[i].count < 2 || genres[i].count / stats.total < 0.3) {
                break
            }
            var tag = RadioApi.tagForItunesGenre(genres[i].name)
            if (tag.length > 0 && tags.indexOf(tag) === -1) {
                tags.push(tag)
            }
        }
        return tags
    }

    function loadSimilarStations() {
        similarStationsModel.clear()
        similarRequestId++
        var requestId = similarRequestId

        var ownCountry = String(currentVal("countrycode") || "").toUpperCase()
        var ownLanguages = RadioApi.splitList(currentVal("language"), true)

        // Tags that only name the station's own country or language (e.g.
        // "slovenia", "english" for a station in Slovenia broadcasting in
        // English) are ignored: country and language are scored from their
        // own fields below. Other countries/languages stay - "greek" on a
        // station in Germany says something about its programme.
        var ownCountryData = CountryData.findCountry(ownCountry)
        var placeTags = [String(currentVal("country") || "").toLowerCase()].concat(ownLanguages)
        if (ownCountryData) {
            placeTags.push(ownCountryData.name.toLowerCase(), String(ownCountryData.de || "").toLowerCase())
            for (var cl = 0; cl < ownCountryData.languages.length; cl++) {
                placeTags.push(ownCountryData.languages[cl].toLowerCase())
            }
        }
        var ownTags = RadioApi.splitList(currentVal("tags"), true).filter(function(t, idx, all) {
            return all.indexOf(t) === idx && placeTags.indexOf(t) === -1
        })
        // No tags of its own: use the genres of the songs this station
        // played (iTunes genres from the track history, mapped to tags)
        if (ownTags.length === 0) {
            ownTags = genreTagsFromHistory()
        }

        // Genre tags are searched worldwide (the first 3); type tags such as
        // "public radio" or "news" only in the station's own country, where
        // all its tags are searched (up to 6) - this also finds sister
        // stations through brand tags like "rtvslo"
        var worldTags = ownTags.filter(function(t) { return !RadioApi.isTypeTag(t) }).slice(0, 3)
        var countryTags = ownTags.slice(0, 6)

        // Neither tags nor enough genres: popular stations of the same
        // country instead (none without a country either)
        similarByCountry = ownTags.length === 0
        if (similarByCountry && !ownCountry) {
            return
        }

        var ownUuid = currentVal("stationuuid")
        var ownUrl = currentVal("url")
        var ownName = normalizedName(currentVal("name"))
        var homeCountry = String(appWindow.userCountry || "").toUpperCase()
        if (homeCountry === ownCountry) {
            homeCountry = ""   // no separate requests or bonus needed
        }
        var neighbours = ownCountryData ? ownCountryData.borders : []
        // A language shared with a station that broadcasts in several
        // languages (often including English) says less about similarity
        var languageBonus = ownLanguages.length > 1 ? 2 : 4

        var base = RadioApi.apiUrl("stations/search?tagExact=true")
                + "&order=clickcount&reverse=true&hidebroken=true&limit=40&tag="
        var urls = []
        if (similarByCountry) {
            // Most clicked stations of the country; with a known language a
            // second request for that language - its stations get the
            // language bonus in the scoring below and come first
            var countryUrl = RadioApi.apiUrl("stations/search?order=clickcount&reverse=true&hidebroken=true&limit=40&countrycode=")
                    + encodeURIComponent(ownCountry)
            urls.push(countryUrl)
            if (ownLanguages.length > 0) {
                urls.push(countryUrl + "&languageExact=true&language=" + encodeURIComponent(ownLanguages[0]))
            }
        }
        // Genre tags: worldwide, in the station's language, in the home country
        for (var q = 0; q < worldTags.length; q++) {
            var tagUrl = base + encodeURIComponent(worldTags[q])
            urls.push(tagUrl)
            if (ownLanguages.length > 0) {
                urls.push(tagUrl + "&languageExact=true&language=" + encodeURIComponent(ownLanguages[0]))
            }
            if (homeCountry) {
                urls.push(tagUrl + "&countrycode=" + encodeURIComponent(homeCountry))
            }
        }
        // All tags (genre and type) in the station's own country
        if (ownCountry && !similarByCountry) {
            for (var ct = 0; ct < countryTags.length; ct++) {
                urls.push(base + encodeURIComponent(countryTags[ct])
                          + "&countrycode=" + encodeURIComponent(ownCountry))
            }
        }

        function showResults(merged) {
            var scored = []
            for (var key in merged) {
                var s = merged[key]
                if ((ownUuid && s.stationuuid === ownUuid) || (ownUrl && s.url === ownUrl)) {
                    continue
                }
                var name = normalizedName(s.name)
                // Another stream of the current station is not "similar"
                if (name.length === 0 || name === ownName) {
                    continue
                }

                var country = String(s.countrycode || "").toUpperCase()
                var sameCountry = ownCountry.length > 0 && country === ownCountry
                var inHomeCountry = homeCountry.length > 0 && country === homeCountry
                var inNeighbour = !sameCountry && neighbours.indexOf(country) !== -1

                // Type tags only count within the same country
                var tags = RadioApi.splitList(s.tags, true)
                var sharedTags = 0
                for (var t = 0; t < ownTags.length; t++) {
                    if (tags.indexOf(ownTags[t]) !== -1 && (sameCountry || !RadioApi.isTypeTag(ownTags[t]))) {
                        sharedTags++
                    }
                }
                // Without a shared tag a station is not similar (except in
                // the "popular in this country" fallback)
                if (!similarByCountry && sharedTags === 0) {
                    continue
                }

                var sameLanguage = false
                var langs = RadioApi.splitList(s.language, true)
                for (var l = 0; l < ownLanguages.length && !sameLanguage; l++) {
                    sameLanguage = langs.indexOf(ownLanguages[l]) !== -1
                }

                // Popularity adds at most about 2 points (log10 of the clicks
                // x 0.3), less than a matching country or language
                var score = sharedTags * 3
                        + (sameCountry ? 4 : 0)
                        + (sameLanguage ? languageBonus : 0)
                        + (inHomeCountry ? 2 : 0)
                        + (inNeighbour ? 2 : 0)
                        + Math.log(RadioApi.popularity(s) + 1) / Math.LN10 * 0.3

                scored.push({ station: s, name: name, score: score })
            }

            scored.sort(function(a, b) { return b.score - a.score })

            // Merge duplicates: the best-scored entry per station name wins
            var seenNames = {}
            similarStationsModel.clear()
            for (var k = 0; k < scored.length && similarStationsModel.count < 15; k++) {
                if (seenNames[scored[k].name]) {
                    continue
                }
                seenNames[scored[k].name] = true
                similarStationsModel.append(scored[k].station)
            }
        }

        // 10-minute cache (see PersistentState) for this set of requests
        var cacheKey = "similar:" + urls.join("|")
        var cached = appWindow.persistentState.getCachedResults(cacheKey)
        if (cached) {
            var cachedMap = {}
            for (var c = 0; c < cached.length; c++) {
                cachedMap[cached[c].url || cached[c].stationuuid || cached[c].name] = cached[c]
            }
            showResults(cachedMap)
            return
        }

        RadioApi.fetchAll(urls, appWindow.apiUserAgent,
            function() { return requestId !== similarRequestId },
            function(merged, failed) {
                // Only cache complete answers
                if (failed === 0) {
                    var list = []
                    for (var mk in merged) {
                        list.push(merged[mk])
                    }
                    appWindow.persistentState.setCachedResults(cacheKey, list)
                }
                showResults(merged)
            })
    }
}
