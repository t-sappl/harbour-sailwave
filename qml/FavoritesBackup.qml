// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.6
import Sailfish.Silica 1.0
import "RadioApi.js" as RadioApi

// Favourites backup, restore, M3U export and WebDAV sync.
//
// Files:
//  - Documents/Sailwave/sailwave-favorites.json: current state, fixed name,
//    updated after every change (shortly delayed). For sharing, restoring,
//    and the file synced with WebDAV.
//  - App data folder backups/favorites-<date>-<time>.json: the last 5
//    states. At most one new state per hour (within the hour the newest is
//    updated); always a new one before restoring and before deleting several
//    favourites or a group with its favourites.
//  - Manual backups (BackupPage) in Documents/Sailwave, next to the current
//    file, told apart by the name: sailwave-backup-<YYYY-MM-DD_HHMM>.json and
//    sailwave-playlist-<YYYY-MM-DD_HHMM>.m3u (they are never changed again).
//    Or to the WebDAV server (fixed names in "Sailwave/").
//
// Restoring: "replace" (favourites and groups exactly as in the backup) or
// "merge" (missing ones added, nothing deleted), see restore().
//
// WebDAV: the same JSON file in the folder "Sailwave/" below the given URL.
// webdavAvailable = server set up (manual backups/restoring); webdavEnabled
// = additionally automatic sync. With automatic sync the ETag after the last
// sync is remembered; if the server file changed since (other device), the
// user decides (SyncConflictPage): merge both, or keep this device's state.
// Failed uploads are retried later.
//
// Needs the C++ helpers fileHelper and webDav (see src/).
Item {
    id: backup

    property var store
    property var settings

    readonly property string folder: fileHelper.documentsPath() + "/Sailwave"
    readonly property string jsonPath: folder + "/sailwave-favorites.json"
    readonly property string versionsDir: fileHelper.dataPath() + "/backups"
    readonly property int maxVersions: 5
    readonly property double versionIntervalMs: 60 * 60 * 1000

    // A server is set up (manual backups and restoring)
    readonly property bool webdavAvailable: settings.webdavUse && settings.webdavUrl.length > 0
    // ... and every change is synced automatically
    readonly property bool webdavEnabled: webdavAvailable && settings.webdavAutoSync
    // A request that belongs to the sync file is under way
    property bool syncing: false
    // Changed again while syncing: upload once more afterwards
    property bool _uploadAgain: false
    // Data of the server file is being taken over (lookups in restore()):
    // until it is written, the server still counts as changed
    property bool _restoring: false

    // The server file was changed elsewhere: the user has to decide
    signal syncConflict()

    // --- Saving ---

    Timer {
        id: saveTimer
        interval: 2000
        onTriggered: backup.save(false)
    }

    Connections {
        target: backup.store
        onFavoritesChanged: saveTimer.restart()
    }

    Component.onCompleted: {
        if (store.favorites.length > 0 && !fileHelper.exists(jsonPath)) {
            saveTimer.restart()
        }
    }

    // Sync check shortly after the start (not during it)
    property bool _startChecked: false
    Timer {
        interval: 6000
        running: true
        onTriggered: {
            backup._startChecked = true
            if (backup.webdavEnabled) backup.syncNow(true)
        }
    }

    // Automatic sync switched on later (settings): check right away
    onWebdavEnabledChanged: if (webdavEnabled && _startChecked) syncNow(true)

    // reason / reasonDetail: why this state was saved (shown on the restore
    // page): "restore", "delete-group" (detail: the group's name),
    // "delete-favorites", "manual"
    function buildData(reason, reasonDetail, withHistory) {
        var groupNames = {}
        var groups = []
        for (var g = 0; g < store.groups.length; g++) {
            groupNames[store.groups[g].id] = store.groups[g].name
            groups.push({ name: store.groups[g].name, order: g })
        }
        var favorites = []
        for (var i = 0; i < store.favorites.length; i++) {
            var f = store.favorites[i]
            favorites.push({
                stationuuid: f.stationuuid || "",
                name: f.name || "",
                url: f.url || "",
                url_resolved: f.url_resolved || "",
                homepage: f.homepage || "",
                favicon: f.favicon || "",
                country: f.country || "",
                countrycode: f.countrycode || "",
                language: f.language || "",
                tags: f.tags || "",
                codec: f.codec || "",
                bitrate: f.bitrate || 0,
                group: f.groupId > 0 ? (groupNames[f.groupId] || "") : "",
                order: i
            })
        }
        var data = {
            format: "sailwave-favorites",
            version: 1,
            savedAt: new Date().toISOString(),
            groups: groups,
            favorites: favorites
        }
        if (reason) {
            data.reason = reason
            data.reasonDetail = reasonDetail || ""
        }
        // Saved backups (not the automatic states and not the sync file)
        // carry the track history as well
        if (withHistory) {
            data.trackHistory = appWindow.persistentState.exportTrackHistory()
        }
        return data
    }

    // forceNewVersion: always start a new backup state (before restoring
    // or deleting a group with its favourites)
    // skipUpload: not to the server (restore: the state before the restore
    // must not replace the server file)
    function save(forceNewVersion, skipUpload, reason, reasonDetail) {
        saveTimer.stop()
        keepEarlierFile()
        var text = JSON.stringify(buildData(reason, reasonDetail), null, 2)
        fileHelper.ensureDir(folder)
        var ok = fileHelper.writeText(jsonPath, text)
        writeVersion(text, forceNewVersion === true)
        if (skipUpload !== true) {
            upload(text)
        }
        return ok
    }

    // After a reinstallation the app data is gone, but Documents/Sailwave is
    // still there. Before the first save the favourites file found there is
    // copied to a saved backup (listed on the restore page) - otherwise the
    // first new favourite would overwrite it.
    function keepEarlierFile() {
        settings.ensureLoaded()
        if (settings.earlierFileChecked) {
            return
        }
        settings.earlierFileChecked = true
        if (versionFiles().length > 0 || !fileHelper.exists(jsonPath)) {
            return
        }
        var data = readBackup(jsonPath)
        if (!data || data.favorites.length === 0) {
            return
        }
        var saved = new Date(data.savedAt)
        var path = folder + "/sailwave-backup-" + fileStamp(isNaN(saved.getTime()) ? new Date() : saved) + ".json"
        if (fileHelper.exists(path)) {
            path = folder + "/sailwave-backup-" + fileStamp(new Date()) + ".json"
        }
        if (fileHelper.writeText(path, fileHelper.readText(jsonPath))) {
            appWindow.showMessage(qsTr("The favorites of an earlier installation were kept. They can be restored under Backup and sync."))
        }
    }

    // --- Backup states (versions) ---

    function stamp(d) {
        function two(n) { return (n < 10 ? "0" : "") + n }
        return d.getFullYear() + two(d.getMonth() + 1) + two(d.getDate()) + "-"
                + two(d.getHours()) + two(d.getMinutes()) + two(d.getSeconds())
    }

    // Creation time from the file name (the modification time changes
    // whenever the newest state is updated)
    function timeOf(name) {
        var m = /favorites-(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})\.json/.exec(name)
        if (!m) return 0
        return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]),
                        Number(m[4]), Number(m[5]), Number(m[6])).getTime()
    }

    // Newest first
    function versionFiles() {
        var list = fileHelper.listDir(versionsDir, ["favorites-*.json"]).filter(function(e) { return !e.isDir })
        list.sort(function(a, b) { return b.name < a.name ? -1 : (b.name > a.name ? 1 : 0) })
        return list
    }

    // Creation time of the newest automatic state (0 if there is none yet)
    function lastStateTime() {
        var list = versionFiles()
        return list.length > 0 ? timeOf(list[0].name) : 0
    }

    // The state saved by a forced save (before restoring / deleting a group)
    // is never updated in place: the automatic save two seconds later would
    // overwrite the very copy the user was promised
    property string pinnedVersionPath: ""

    function writeVersion(text, forceNew) {
        fileHelper.ensureDir(versionsDir)
        var list = versionFiles()
        var now = new Date()
        if (!forceNew && list.length > 0 && list[0].path !== pinnedVersionPath
                && now.getTime() - timeOf(list[0].name) < versionIntervalMs) {
            fileHelper.writeText(list[0].path, text)
            return
        }
        var newPath = versionsDir + "/favorites-" + stamp(now) + ".json"
        fileHelper.writeText(newPath, text)
        pinnedVersionPath = forceNew ? newPath : ""
        list = versionFiles()
        for (var i = maxVersions; i < list.length; i++) {
            fileHelper.removeFile(list[i].path)
        }
    }

    // For the restore page: [{ path, time, favorites, groups }], newest first
    function listVersions() {
        var result = []
        var list = versionFiles()
        for (var i = 0; i < list.length; i++) {
            var data = readBackup(list[i].path)
            if (data) {
                result.push({
                    path: list[i].path,
                    time: timeOf(list[i].name),
                    favorites: data.favorites.length,
                    groups: (data.groups || []).length,
                    reason: data.reason || "",
                    reasonDetail: data.reasonDetail || ""
                })
            }
        }
        return result
    }

    // --- Checking a backup file (own file, from the server or picked) ---

    function cleanText(v, max) {
        return typeof v === "string" ? v.substring(0, max) : ""
    }

    // Stream addresses: only network schemes (no file://, javascript: ...)
    function streamUrl(v) {
        var s = cleanText(v, 2000)
        return /^(https?|rtsp|mms|mmsh):\/\/\S+$/i.test(s) ? s : ""
    }

    function webUrl(v) {
        var s = cleanText(v, 2000)
        return /^https?:\/\/\S+$/i.test(s) ? s : ""
    }

    // Returns a cleaned copy { format, version, savedAt, groups, favorites }
    // or null if the data are no Sailwave favourites backup. Entries of the
    // wrong type or without a stream address are dropped, texts are cut.
    function sanitizeBackup(data) {
        if (!data || typeof data !== "object" || data.format !== "sailwave-favorites"
                || !Array.isArray(data.favorites)) {
            return null
        }
        var groups = []
        var rawGroups = Array.isArray(data.groups) ? data.groups : []
        for (var g = 0; g < rawGroups.length && g < 500; g++) {
            var rg = rawGroups[g]
            var gname = rg && typeof rg === "object" ? cleanText(rg.name, 100) : ""
            if (gname.length > 0 && gname !== "__proto__") {
                groups.push({ name: gname, order: Number(rg.order) || 0 })
            }
        }
        var favs = []
        for (var i = 0; i < data.favorites.length && i < 5000; i++) {
            var f = data.favorites[i]
            if (!f || typeof f !== "object") continue
            var url = streamUrl(f.url)
            if (!url) continue
            var gn = cleanText(f.group, 100)
            favs.push({
                stationuuid: cleanText(f.stationuuid, 64),
                name: cleanText(f.name, 200) || url,
                url: url,
                url_resolved: streamUrl(f.url_resolved),
                homepage: webUrl(f.homepage),
                favicon: webUrl(f.favicon),
                country: cleanText(f.country, 100),
                countrycode: cleanText(f.countrycode, 8),
                language: cleanText(f.language, 200),
                tags: cleanText(f.tags, 500),
                codec: cleanText(f.codec, 20),
                bitrate: Number(f.bitrate) || 0,
                group: gn === "__proto__" ? "" : gn,
                order: Number(f.order) || 0
            })
        }
        var tracks = []
        var rawTracks = Array.isArray(data.trackHistory) ? data.trackHistory : []
        for (var h = 0; h < rawTracks.length && h < 500; h++) {
            var tr = rawTracks[h]
            if (!tr || typeof tr !== "object") continue
            var ttl = cleanText(tr.title, 300)
            var ts = Number(tr.timestamp)
            if (!ttl || !isFinite(ts) || ts <= 0) continue
            tracks.push({
                title: ttl,
                stationName: cleanText(tr.stationName, 200),
                stationuuid: cleanText(tr.stationuuid, 64),
                favicon: webUrl(tr.favicon),
                url: streamUrl(tr.url),
                url_resolved: streamUrl(tr.url_resolved),
                homepage: webUrl(tr.homepage),
                artUrl: webUrl(tr.artUrl),
                albumName: cleanText(tr.albumName, 300),
                genre: cleanText(tr.genre, 100),
                itunesArtist: cleanText(tr.itunesArtist, 300),
                itunesTitle: cleanText(tr.itunesTitle, 300),
                timestamp: Math.floor(ts)
            })
        }
        return {
            format: "sailwave-favorites",
            trackHistory: tracks,
            version: Number(data.version) || 1,
            savedAt: cleanText(data.savedAt, 40),
            reason: cleanText(data.reason, 20),
            reasonDetail: cleanText(data.reasonDetail, 100),
            groups: groups,
            favorites: favs
        }
    }

    // null if the file is no Sailwave favourites backup
    function readBackup(path) {
        var text = fileHelper.readText(path)
        if (!text) return null
        try {
            var data = sanitizeBackup(JSON.parse(text))
            if (data) {
                return data
            }
        } catch (e) {
            console.warn("[Backup] Unreadable file " + path + ": " + e)
        }
        return null
    }

    // --- Restoring (merge) ---

    // Key of a favourite for comparing backup and device
    function favKey(f) {
        return f.stationuuid ? "u:" + f.stationuuid : "url:" + f.url
    }

    // What restoring would change (for the confirmation dialog):
    // { add, remove, regroup, groupsAdd, groupsRemove } - counts for
    // "replace"; for "merge" only add and groupsAdd apply
    function previewRestore(data) {
        var current = {}
        for (var i = 0; i < store.favorites.length; i++) {
            var f = store.favorites[i]
            current[favKey(f)] = f.groupId > 0 ? store.groupName(f.groupId) : ""
            // a favourite matches by UUID or by stream URL
            current["url:" + f.url] = current[favKey(f)]
        }
        var inBackup = {}
        var add = 0, regroup = 0
        for (var j = 0; j < data.favorites.length; j++) {
            var b = data.favorites[j]
            var k = current[favKey(b)] !== undefined ? favKey(b)
                  : current["url:" + b.url] !== undefined ? "url:" + b.url : ""
            if (!k) {
                add++
            } else {
                inBackup[k] = true
                if ((b.group || "") !== current[k]) regroup++
            }
        }
        var remove = 0
        for (var c = 0; c < store.favorites.length; c++) {
            var cf = store.favorites[c]
            if (!inBackup[favKey(cf)] && !inBackup["url:" + cf.url]) remove++
        }
        var backupGroups = (data.groups || []).map(function(g) { return g.name })
        var deviceGroups = store.groups.map(function(g) { return g.name })
        return {
            add: add,
            remove: remove,
            regroup: regroup,
            groupsAdd: backupGroups.filter(function(n) { return deviceGroups.indexOf(n) === -1 }).length,
            groupsRemove: deviceGroups.filter(function(n) { return backupGroups.indexOf(n) === -1 }).length
        }
    }

    // mode "replace": favourites and groups become exactly the backup;
    // mode "merge" (default, also used by the WebDAV conflict): missing
    // favourites and groups are added, nothing is deleted.
    // done(added): number of favourites added (merge) / restored (replace)
    // serverEtag: version of the server file the data came from ("" = none).
    // Taken over only when the data is written: the lookups before take a
    // while, and if the app is closed meanwhile, the next change must still
    // end in a conflict instead of overwriting the server file.
    // failed: called instead of done when the data could not be written (the
    // user has been told then)
    function restore(data, done, mode, serverEtag, failed) {
        var replace = mode === "replace"
        var run = _serverRun
        function fail() {
            appWindow.showMessage(qsTr("Not all data could be saved"))
            if (failed) failed()
        }
        var groupNames = []
        var entries = []
        var uuids = []
        var prepared = false
        try {
            save(true, true, "restore")
            groupNames = (data.groups || []).slice()
                    .sort(function(a, b) { return (a.order || 0) - (b.order || 0) })
                    .map(function(g) { return g.name })
            var favs = data.favorites.slice()
                    .sort(function(a, b) { return (a.order || 0) - (b.order || 0) })
            for (var i = 0; i < favs.length; i++) {
                var f = favs[i]
                entries.push({ station: f, groupName: f.group || "" })
                if (f.stationuuid && (replace || !store.isFavorite(f.url))) {
                    uuids.push(f.stationuuid)
                }
            }
            prepared = true
        } finally {
            if (!prepared) fail()
        }
        // From here on finish() ends it, whatever happens
        if (serverEtag) _restoring = true
        var finished = false
        var limit = null
        function finish() {
            // An answer after the time limit comes too late
            if (finished) return
            finished = true
            if (limit) limit.destroy()
            var count = 0
            // Another account since then: the data still counts, its version
            // on the old server does not
            var sameServer = !!serverEtag && run === _serverRun
            var written = false
            try {
                // Both throw if the data was not written
                if (replace) {
                    store.replaceAll(entries, groupNames)
                    count = entries.length
                } else {
                    count = store.addMany(entries, groupNames)
                }
                // Only now: otherwise the next upload would replace the
                // server file although its data is not here
                if (sameServer) {
                    settings.webdavEtag = serverEtag
                    settings.webdavPending = true
                    // Uploads the result, also if nothing has changed
                    saveTimer.restart()
                }
                // Track history of the backup is always added (never deleted)
                if (data.trackHistory && data.trackHistory.length > 0) {
                    if (appWindow.persistentState.importTrackHistory(data.trackHistory) > 0) {
                        appWindow.trackHistoryUpdated()
                    }
                }
                written = true
            } finally {
                // Only now: a waiting manual backup starts right away
                if (sameServer) _restoring = false
                if (!written) fail()
            }
            if (done) done(count)
        }
        if (uuids.length === 0) {
            finish()
            return
        }
        // Fresh data from radio-browser (stream URLs may have changed);
        // without an answer the saved data is used
        function takeFresh(entry, fresh) {
            entry.station = {
                stationuuid: fresh.stationuuid,
                name: RadioApi.cleanName(fresh.name) || entry.station.name,
                url: fresh.url || entry.station.url,
                url_resolved: fresh.url_resolved || "",
                homepage: fresh.homepage || "",
                favicon: fresh.favicon || "",
                country: fresh.country || "",
                countrycode: fresh.countrycode || "",
                language: fresh.language || "",
                tags: fresh.tags || "",
                codec: fresh.codec || "",
                bitrate: fresh.bitrate || 0
            }
        }
        // The requests have no time limit of their own (e.g. network changed)
        limit = restoreLimit.createObject(backup)
        limit.triggered.connect(finish)
        RadioApi.requestByUuids(uuids, appWindow.apiUserAgent, function(list) {
            if (finished) return
            if (!list) {
                finish()
                return
            }
            var byUuid = {}
            for (var j = 0; j < list.length; j++) byUuid[list[j].stationuuid] = list[j]
            var lost = []
            for (var k = 0; k < entries.length; k++) {
                var uuid = entries[k].station.stationuuid
                var fresh = byUuid[uuid]
                if (fresh) {
                    takeFresh(entries[k], fresh)
                } else if (uuid && uuids.indexOf(uuid) >= 0) {
                    lost.push(entries[k])
                }
            }
            if (lost.length === 0) {
                finish()
                return
            }
            // Not under their UUID any more: by stream URL, then by name and
            // country. Group and position of the entry stay.
            RadioApi.findReplacements(lost.map(function(e) { return e.station }),
                                      appWindow.apiUserAgent, 60, function(found) {
                if (finished) return
                var taken = {}
                for (var m = 0; m < lost.length; m++) {
                    var r = found[m]
                    // never two entries for one station
                    if (r && !taken[r.stationuuid] && !byUuid[r.stationuuid]) {
                        taken[r.stationuuid] = true
                        takeFresh(lost[m], r)
                    }
                }
                finish()
            })
        })
    }

    // Then the saved data of the backup is used as it is
    Component {
        id: restoreLimit
        Timer { interval: 90000; running: true }
    }

    // --- Manual backups (BackupPage) ---

    // "2026-10-02_1830" for file names of manual backups (sorts by time)
    function fileStamp(d) {
        function two(n) { return (n < 10 ? "0" : "") + n }
        return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate()) + "_"
                + two(d.getHours()) + two(d.getMinutes())
    }

    // format "json" or "m3u"
    function backupText(format) {
        return format === "m3u" ? m3uText() : JSON.stringify(buildData("manual", "", true), null, 2)
    }

    // At most this many saved backups (sailwave-backup-*.json) are kept: the
    // oldest are removed after a new one (many taps on "Back up now" made the
    // list unreadable). Playlists (.m3u) are not touched.
    readonly property int maxManualBackups: 10

    function pruneManualBackups() {
        var files = fileHelper.listDir(folder, ["sailwave-backup-*.json"]).filter(function(e) { return !e.isDir })
        files.sort(function(a, b) { return b.name < a.name ? -1 : (b.name > a.name ? 1 : 0) })
        for (var i = maxManualBackups; i < files.length; i++) {
            fileHelper.removeFile(files[i].path)
        }
    }

    // One backup (automatic state or saved backup) from the restore page
    function removeBackupFile(path) {
        return fileHelper.removeFile(path)
    }

    // To this device: Documents/Sailwave, next to the current file, as
    // sailwave-backup-<date_time>.json or sailwave-playlist-<date_time>.m3u.
    // Returns the path or "".
    function backupToDevice(format) {
        fileHelper.ensureDir(folder)
        var path = folder + (format === "m3u" ? "/sailwave-playlist-" : "/sailwave-backup-")
                + fileStamp(new Date()) + (format === "m3u" ? ".m3u" : ".json")
        var ok = fileHelper.writeText(path, backupText(format))
        if (ok && format !== "m3u") {
            pruneManualBackups()
        }
        return ok ? path : ""
    }

    // Time of a manual backup from its name (0 if the name does not match)
    function manualTimeOf(name) {
        var m = /sailwave-backup-(\d{4})-(\d{2})-(\d{2})_(\d{2})(\d{2})\.json$/.exec(name)
        if (!m) return 0
        return new Date(Number(m[1]), Number(m[2]) - 1, Number(m[3]),
                        Number(m[4]), Number(m[5])).getTime()
    }

    // Time of the newest manual backup file (0 if there is none); only the
    // file names are read, not the files
    function lastManualTime() {
        var files = fileHelper.listDir(folder, ["sailwave-backup-*.json"]).filter(function(e) { return !e.isDir })
        var newest = 0
        for (var i = 0; i < files.length; i++) {
            var t = manualTimeOf(files[i].name) || files[i].modified
            if (t > newest) newest = t
        }
        return newest
    }

    // For the restore page: the manual backups in Documents/Sailwave,
    // [{ path, time, favorites, groups }], newest first
    function listManualBackups() {
        var files = fileHelper.listDir(folder, ["sailwave-backup-*.json"]).filter(function(e) { return !e.isDir })
        files.sort(function(a, b) { return b.name < a.name ? -1 : (b.name > a.name ? 1 : 0) })
        var result = []
        for (var i = 0; i < files.length; i++) {
            var data = readBackup(files[i].path)
            if (data) {
                result.push({
                    path: files[i].path,
                    time: manualTimeOf(files[i].name) || files[i].modified,
                    favorites: data.favorites.length,
                    groups: (data.groups || []).length,
                    reason: data.reason || "",
                    reasonDetail: data.reasonDetail || ""
                })
            }
        }
        return result
    }

    // To the WebDAV server ("Sailwave/", fixed names; the JSON file is the
    // one used for syncing). An explicit action: overwrites the server file
    // without a conflict check. done(ok, status)
    function backupToWebdav(format, done) {
        var isSyncFile = format !== "m3u"
        // Not in the middle of a sync of the same file
        if (isSyncFile && (syncing || _restoring)) {
            _whenIdle.push(function() { backupToWebdav(format, done) })
            return
        }
        var text = backupText(format)
        var file = isSyncFile ? remoteFile() : remoteFolder() + "sailwave-favorites.m3u"
        if (isSyncFile) syncing = true
        function putFile() {
            dav("PUT", file, text, function(status, body, etag) {
                var ok = status >= 200 && status < 300
                if (isSyncFile && ok) {
                    _uploaded(etag)
                } else if (isSyncFile) {
                    // A change saved meanwhile waits for the next sync
                    _uploadAgain = false
                    syncing = false
                }
                done(ok, status)
            })
        }
        // Create the folder if needed (405 = exists already - fine)
        dav("MKCOL", remoteFolder(), "", function() { putFile() })
    }

    // The JSON file on the server, for the restore page.
    // done(data or null, status, etag); status 404 = no file yet
    function fetchRemote(done) {
        dav("GET", remoteFile(), "", function(status, body, etag) {
            if (status !== 200) {
                done(null, status, "")
                return
            }
            var data = null
            try { data = JSON.parse(body) } catch (e) { data = null }
            data = sanitizeBackup(data)
            done(data, status, etag)
        })
    }

    // --- M3U export ---

    function m3uText() {
        function attr(s) { return String(s || "").replace(/"/g, "'") }
        var lines = ["#EXTM3U"]
        for (var i = 0; i < store.favorites.length; i++) {
            var f = store.favorites[i]
            var group = f.groupId > 0 ? store.groupName(f.groupId) : ""
            lines.push("#EXTINF:-1 tvg-logo=\"" + attr(f.favicon) + "\" group-title=\"" + attr(group) + "\","
                       + String(f.name || "").replace(/[\r\n]+/g, " "))
            lines.push(f.url_resolved || f.url)
        }
        return lines.join("\n") + "\n"
    }

    // --- WebDAV ---

    property int _requestId: 0
    property var _handlers: ({})

    // Requests wait until the password has arrived from Sailfish Secrets
    // (asynchronous, see AppSettings) - otherwise the first sync after the
    // start would be sent without a password
    property var _waiting: []

    property var _refused: []
    Timer {
        id: refusedTimer
        interval: 1
        onTriggered: {
            var calls = backup._refused
            backup._refused = []
            for (var i = 0; i < calls.length; i++) {
                if (calls[i]) calls[i](401, "", "", "")
            }
        }
    }

    function dav(method, url, body, callback) {
        if (!settings.webdavPasswordReady) {
            _waiting.push([method, url, body, callback])
            // Not read yet (only read when needed, see AppSettings)
            settings.ensurePasswordLoaded()
            return
        }
        if (settings.webdavPasswordUnreadable) {
            // Stored, but Sailfish Secrets did not give it out: not to the
            // server with an empty password. Answered as "sign-in failed"
            // (the settings page says why); the next request may work.
            settings.retryPassword()
            _refused.push(callback)
            refusedTimer.restart()
            return
        }
        _requestId++
        _handlers[_requestId] = callback
        webDav.request(_requestId, method, url, settings.webdavUser, settings.webdavPassword, body || "")
    }

    Connections {
        target: backup.settings
        onWebdavPasswordReadyChanged: {
            if (!backup.settings.webdavPasswordReady) return
            var calls = backup._waiting
            backup._waiting = []
            for (var i = 0; i < calls.length; i++) {
                backup.dav(calls[i][0], calls[i][1], calls[i][2], calls[i][3])
            }
        }
    }

    Connections {
        target: webDav
        onFinished: {
            var callback = backup._handlers[requestId]
            delete backup._handlers[requestId]
            if (callback) callback(status, body, etag, error)
        }
    }

    // Only the server address entered (e.g. "https://cloud.example.com"):
    // complete it to the Nextcloud/ownCloud WebDAV folder of the user, like
    // other Nextcloud clients do. A PROPFIND on the server root is answered
    // with 405/redirect, which looked like a wrong URL. Any URL with a path
    // (Nextcloud in a subfolder, other WebDAV servers) is used as entered.
    function baseUrl() {
        var u = settings.webdavUrl.replace(/^\s+|\s+$/g, "")
        if (/^https?:\/\/[^\/]+\/*$/i.test(u) && settings.webdavUser.length > 0) {
            return u.replace(/\/+$/, "") + "/remote.php/dav/files/"
                    + encodeURIComponent(settings.webdavUser) + "/"
        }
        return /\/$/.test(u) ? u : u + "/"
    }
    function remoteFolder() { return baseUrl() + "Sailwave/" }
    function remoteFile() { return remoteFolder() + "sailwave-favorites.json" }

    // done(ok, status): for "Test connection" in the settings
    function testConnection(done) {
        dav("PROPFIND", baseUrl(), "", function(status, body, etag, error) {
            if (error.length > 0 && status === 0) console.warn("[WebDAV] " + error)
            done(status === 207 || status === 200, status)
        })
    }

    // Raised with every change of server or user: restore() compares it
    property int _serverRun: 0

    // Another server or user, or the account is removed: answers of requests
    // still under way belong to the old one and are dropped (they would store
    // its ETag, ask about a conflict or go on with the new address)
    signal requestsForgotten()
    function forgetRequests() {
        _serverRun++
        _handlers = ({})
        _waiting = []
        _refused = []
        _whenIdle = []
        _uploadAgain = false
        _decided = false
        _restoring = false
        syncing = false
        requestsForgotten()
    }

    // "Remove account": the access data and the sync state on this device, at
    // once; the server keeps its file
    function removeAccount() {
        forgetRequests()
        settings.webdavUrl = ""
        settings.webdavUser = ""
        settings.removeWebdavPassword()
        settings.webdavEtag = ""
        settings.webdavPending = false
        settings.webdavLastSync = ""
    }

    function isRedirect(status) {
        return status >= 300 && status < 400
    }

    // For all pages that show the result of a request (see webdavclient.cpp)
    function redirectText() {
        return qsTr("The server redirects to another address. Please enter that address (usually with https) as the WebDAV URL.")
    }

    // Actions waiting until no sync is running and no server file is being
    // taken over
    property var _whenIdle: []
    onSyncingChanged: _runWaiting()
    on_RestoringChanged: _runWaiting()
    function _runWaiting() {
        if (!syncing && !_restoring && _whenIdle.length > 0) {
            var calls = _whenIdle
            var next = calls.shift()
            _whenIdle = calls
            next()
        }
    }

    // The sync file is on the server. Changed again meanwhile: once more
    // with the current state (only after the new ETag is known, otherwise
    // the app would see its own upload as a conflict).
    function _uploaded(etag) {
        function finish(newEtag) {
            if (newEtag) settings.webdavEtag = newEtag
            settings.webdavLastSync = String(Date.now())
            var again = _uploadAgain
            _uploadAgain = false
            settings.webdavPending = again
            syncing = false
            if (again) upload(JSON.stringify(buildData(), null, 2))
        }
        if (etag.length > 0) {
            finish(etag)
        } else {
            dav("HEAD", remoteFile(), "", function(s, b, e) { finish(s === 200 ? e : "") })
        }
    }

    function failSync(status) {
        _uploadAgain = false
        settings.webdavPending = true
        syncing = false
        appWindow.showMessage(isRedirect(status) ? redirectText()
                              : status === 401 || status === 403
                              ? qsTr("WebDAV sign-in failed")
                              : qsTr("Favorites could not be synced, trying again later"))
    }

    // The user has just decided about the server file, but the server names no
    // version of it (no ETag, no Last-Modified): the next upload does not ask
    // once more
    property bool _decided: false

    // After every local save: upload, unless the server file changed since
    // the last sync (then the user decides)
    function upload(text) {
        // Until the server has it (the app may be closed before that). Also
        // while the automatic sync is off: uploaded when it is switched on.
        // or WebDAV as a whole
        if (settings.webdavUrl.length > 0) settings.webdavPending = true
        if (syncing) {
            _uploadAgain = true
            return
        }
        if (!webdavEnabled) {
            // A decision only counts for the upload right after it
            _decided = false
            return
        }
        // restore() uploads at its end
        if (_restoring) return
        syncing = true
        dav("HEAD", remoteFile(), "", function(status, body, etag) {
            var decided = _decided && etag.length === 0
            _decided = false
            if (status === 200) {
                if (!decided && (settings.webdavEtag.length === 0 || etag !== settings.webdavEtag)) {
                    _uploadAgain = false
                    syncing = false
                    // A waiting manual backup has just started: it replaces
                    // the server file, nothing to decide any more
                    if (!syncing) syncConflict()
                    return
                }
                put(text)
            } else if (status === 404) {
                // Folder may not exist yet (405 = exists already - fine)
                dav("MKCOL", remoteFolder(), "", function() { put(text) })
            } else {
                failSync(status)
            }
        })
    }

    function put(text) {
        dav("PUT", remoteFile(), text, function(status, body, etag) {
            if (status >= 200 && status < 300) {
                _uploaded(etag)
            } else {
                failSync(status)
            }
        })
    }

    // At start, from "Sync now" and after a successful connection test.
    // quiet: no message when everything is up to date
    function syncNow(quiet) {
        if (!webdavEnabled || syncing || _restoring) return
        syncing = true
        dav("HEAD", remoteFile(), "", function(status, body, etag) {
            // A change saved meanwhile is marked as pending, the upload
            // below takes the current state
            _uploadAgain = false
            syncing = false
            if (status === 404) {
                upload(JSON.stringify(buildData(), null, 2))
            } else if (status === 200) {
                if (settings.webdavEtag.length > 0 && etag === settings.webdavEtag) {
                    if (settings.webdavPending) {
                        upload(JSON.stringify(buildData(), null, 2))
                    } else {
                        settings.webdavLastSync = String(Date.now())
                        if (!quiet) {
                            appWindow.showMessage(qsTr("Favorites are up to date"))
                        }
                    }
                } else if (!syncing) {
                    syncConflict()
                }
            } else if (!quiet || status === 401 || status === 403 || isRedirect(status)) {
                failSync(status)
            }
        })
    }

    // Conflict: merge the server state into this device, then upload
    function resolveMerge() {
        syncing = true
        dav("GET", remoteFile(), "", function(status, body, etag) {
            if (status !== 200) {
                failSync(status)
                return
            }
            var data = null
            try { data = JSON.parse(body) } catch (e) { data = null }
            data = sanitizeBackup(data)
            if (!data) {
                syncing = false
                appWindow.showMessage(qsTr("The file on the server is not a Sailwave favorites file"))
                return
            }
            // First _restoring (restore() ends it), then syncing: in between a
            // waiting manual backup would start and replace the server file.
            // Without an ETag restore() does not touch the flag, it ends below,
            // also after an error (otherwise nothing is uploaded any more)
            _restoring = true
            syncing = false
            var run = _serverRun
            function release() {
                if (run === _serverRun) _restoring = false
            }
            // The merged state is then uploaded over exactly this version -
            // also if nothing was added (this device may have more)
            restore(data, function(added) {
                appWindow.showMessage(qsTr("%n favorite(s) added from the server", "", added))
                // Only for the merged state, not for a change saved before it
                if (run === _serverRun) {
                    _decided = etag.length === 0
                    _restoring = false
                }
                save(false)
            }, "merge", etag, release)
        })
    }

    // Conflict: replace the server file with this device's state (older
    // versions stay in Nextcloud's version history)
    function resolveKeepLocal() {
        syncing = true
        dav("HEAD", remoteFile(), "", function(status, body, etag) {
            syncing = false
            settings.webdavEtag = status === 200 ? etag : ""
            _decided = status === 200 && etag.length === 0
            upload(JSON.stringify(buildData(), null, 2))
        })
    }
}
