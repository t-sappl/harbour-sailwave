// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import "../"
import "../CountryData.js" as CountryData

// Settings: a short main page with one entry per subject and a summary of
// its current values; the settings themselves are on sub-pages (as in
// Sailcast). Before 1.2 this was one long page. "About Sailwave" with the
// version is the last entry and in the pulley.
Page {
    id: settingsPage
    objectName: "settingsPage"

    // The summary of the backup is re-read when the page is shown again
    property double lastBackupTime: 0
    function readLastBackup() {
        lastBackupTime = Math.max(appWindow.favoritesBackup.lastStateTime(),
                                  appWindow.favoritesBackup.lastManualTime())
    }
    onStatusChanged: if (status === PageStatus.Activating) readLastBackup()
    Component.onCompleted: readLastBackup()

    function countryName(code) {
        var c = CountryData.findCountry(code)
        return c ? CountryData.getLocalizedName(c) : code
    }

    function tileName(mode) {
        return mode === "always" ? qsTr("always")
             : mode === "landscape" ? qsTr("only in landscape") : qsTr("off")
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("About Sailwave")
                onClicked: pageStack.push(Qt.resolvedUrl("AboutPage.qml"))
            }
        }

        Column {
            id: column
            width: parent.width

            PageHeader {
                title: qsTr("Settings")
            }

            SettingsEntry {
                icon: "icon-m-media-playlists"
                title: qsTr("Playback")
                summaryParts: [
                    qsTr("Tiles: %1").arg(settingsPage.tileName(appWindow.appSettings.tileView)),
                    appWindow.appSettings.autoplayLastStation ? qsTr("Plays last station on start") : "",
                    appWindow.appSettings.loopWithinFavGroup ? qsTr("Next/previous within group") : ""]
                target: Qt.resolvedUrl("SettingsPlaybackPage.qml")
            }

            SettingsEntry {
                icon: "icon-m-media-radio"
                title: qsTr("Discover")
                summaryParts: [
                    appWindow.appSettings.homeCountry.length > 0
                        ? settingsPage.countryName(appWindow.appSettings.homeCountry)
                        : (appWindow.userCountry.length > 0
                           ? qsTr("Automatic (%1)").arg(settingsPage.countryName(appWindow.userCountry))
                           : qsTr("Automatic")),
                    appWindow.appSettings.autoVoteOnFavorite ? qsTr("Votes for new favorites") : qsTr("No automatic votes")]
                target: Qt.resolvedUrl("SettingsDiscoverPage.qml")
            }

            SettingsEntry {
                icon: "icon-m-sync"
                title: qsTr("Backup and sync")
                summaryParts: [
                    appWindow.favoritesBackup.webdavEnabled ? qsTr("WebDAV sync")
                        : (appWindow.favoritesBackup.webdavAvailable ? qsTr("WebDAV backups") : qsTr("On this device")),
                    qsTr("Last backup %1").arg(appWindow.dateText(settingsPage.lastBackupTime))]
                target: Qt.resolvedUrl("SettingsBackupPage.qml")
            }

            SettingsEntry {
                icon: "icon-m-device-lock"
                title: qsTr("Privacy")
                summaryParts: {
                    var services = []
                    if (appWindow.appSettings.trackArtEnabled) services.push("iTunes")
                    if (appWindow.appSettings.googleLogoFallback) services.push("Google")
                    return [
                        services.length > 0 ? qsTr("Sends data to %1").arg(services.join(" + "))
                                            : qsTr("No data sent to Apple or Google"),
                        appWindow.appSettings.trackHistoryEnabled ? qsTr("Track history on") : qsTr("Track history off")]
                }
                target: Qt.resolvedUrl("SettingsPrivacyPage.qml")
            }

            SettingsEntry {
                icon: "icon-m-about"
                title: qsTr("About Sailwave")
                summaryParts: [qsTr("Version %1").arg(appWindow.appVersion)]
                target: Qt.resolvedUrl("AboutPage.qml")
            }
        }

        VerticalScrollDecorator {}
    }
}
