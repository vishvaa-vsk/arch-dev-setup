pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam

Scope {
    id: root

    signal unlocked
    signal unlocking
    signal failed

    readonly property int unlockAnimDuration: 280
    readonly property string _home: Quickshell.env("HOME") || ""
    readonly property string _user: Quickshell.env("USER") || "vishvaa"
    readonly property string customWallpaperFile: root._home + "/.config/quickshell/maclock/wallpaper"
    readonly property string autoIntervalFile: root._home + "/.config/quickshell/maclock/auto_interval"

    function toFileUrl(path) {
        if (!path || path.length === 0)
            return ""
        return Qt.url("file://" + encodeURI(path))
    }

    property string wallpaperPath: root._home + "/.config/hypr/lock_wallpaper.png"
    readonly property url wallpaperSource: toFileUrl(wallpaperPath)

    property string avatarPath: ""
    readonly property url avatarUrl: avatarPath.length > 0 ? toFileUrl(avatarPath) : ""

    property string displayName: root._user
    property var availableWallpapers: []
    property var _shuffleBag: []

    // Default: cycle randomly every 30 minutes (0 = disabled)
    property int autoIntervalMinutes: 30
    readonly property bool autoRandomEnabled: autoIntervalMinutes > 0

    property string currentText: ""
    property bool unlockInProgress: false
    property bool showFailure: false
    property string lockMessage: ""

    function refreshAssets() {
        assetDetectProc.running = true
    }

    function setWallpaper(path) {
        if (!path || path.length === 0)
            return
        setWpProc.command = ["sh", "-c",
            "P=" + JSON.stringify(path) + "; " +
            "if [ -r \"$P\" ]; then " +
            "  printf '%s\\n' \"$P\" > " + JSON.stringify(root.customWallpaperFile) + "; " +
            "  ln -sfn \"$P\" " + JSON.stringify(root._home + "/.config/hypr/lock_wallpaper.png") + "; " +
            "  echo \"$P\"; " +
            "fi"]
        setWpProc.running = true
    }

    function cycleWallpaper(delta) {
        if (!availableWallpapers || availableWallpapers.length === 0)
            return
        var idx = availableWallpapers.indexOf(wallpaperPath)
        var nextIdx = idx < 0 ? 0 : (idx + delta + availableWallpapers.length) % availableWallpapers.length
        setWallpaper(availableWallpapers[nextIdx])
    }

    function pickRandomWallpaper() {
        if (!availableWallpapers || availableWallpapers.length === 0)
            return
        if (availableWallpapers.length === 1) {
            setWallpaper(availableWallpapers[0])
            return
        }

        // Refill shuffle bag excluding current wallpaper so every wallpaper is visited before repeating
        var bag = []
        for (var i = 0; i < _shuffleBag.length; i++) {
            var candidate = _shuffleBag[i]
            if (candidate !== wallpaperPath && availableWallpapers.indexOf(candidate) !== -1)
                bag.push(candidate)
        }
        if (bag.length === 0) {
            for (var j = 0; j < availableWallpapers.length; j++) {
                if (availableWallpapers[j] !== wallpaperPath)
                    bag.push(availableWallpapers[j])
            }
        }
        if (bag.length === 0)
            return

        var pickIdx = Math.floor(Math.random() * bag.length)
        var picked = bag[pickIdx]
        bag.splice(pickIdx, 1)
        _shuffleBag = bag
        setWallpaper(picked)
    }

    function setAutoInterval(minutes) {
        var m = Math.max(0, Math.round(minutes))
        root.autoIntervalMinutes = m
        setAutoProc.command = ["sh", "-c",
            "printf '%s\\n' " + JSON.stringify(String(m)) + " > " + JSON.stringify(root.autoIntervalFile)]
        setAutoProc.running = true
        if (m > 0)
            autoCycleTimer.restart()
    }

    Timer {
        id: autoCycleTimer
        interval: Math.max(1, root.autoIntervalMinutes) * 60 * 1000
        repeat: true
        running: root.autoRandomEnabled && root.availableWallpapers.length > 1
        onTriggered: root.pickRandomWallpaper()
    }

    Component.onCompleted: {
        refreshAssets()
    }

    Process {
        id: setAutoProc
    }

    Process {
        id: setWpProc
        stdout: StdioCollector {
            onStreamFinished: {
                var p = text.trim()
                if (p.length > 0)
                    root.wallpaperPath = p
            }
        }
    }

    Process {
        id: assetDetectProc
        command: ["sh", "-c",
            "WP=''; " +
            "CUSTOM=" + JSON.stringify(root.customWallpaperFile) + "; " +
            "if [ -r \"$CUSTOM\" ]; then " +
            "  CAND=$(head -n 1 \"$CUSTOM\" | tr -d '\\r'); " +
            "  [ -r \"$CAND\" ] && WP=\"$CAND\"; " +
            "fi; " +
            "if [ -z \"$WP\" ]; then " +
            "  SESSION=" + JSON.stringify(root._home + "/.local/state/dms/session.json") + "; " +
            "  if [ -r \"$SESSION\" ]; then " +
            "    CAND=$(sed -n 's/.*\"wallpaperPath\"[[:space:]]*:[[:space:]]*\"\\([^\"]*\\)\".*/\\1/p' \"$SESSION\" | head -n 1); " +
            "    [ -r \"$CAND\" ] && WP=\"$CAND\"; " +
            "  fi; " +
            "fi; " +
            "if [ -z \"$WP\" ]; then " +
            "  for f in " +
            "    " + JSON.stringify(root._home + "/.config/hypr/lock_wallpaper.png") + " " +
            "    " + JSON.stringify(root._home + "/Pictures/Wallpapers/marvels-spider-man-miles-morales-playstation-4-playstation-5-3840x2160-4090.jpg") + "; " +
            "  do [ -r \"$f\" ] && WP=\"$f\" && break; done; " +
            "fi; " +
            "AV=''; " +
            "for f in " +
            "  " + JSON.stringify(root._home + "/.config/hypr/lock_avatar.png") + " " +
            "  " + JSON.stringify(root._home + "/.face") + " " +
            "  " + JSON.stringify(root._home + "/Pictures/memoji.png") + "; " +
            "do [ -r \"$f\" ] && AV=\"$f\" && break; done; " +
            "DN=$(getent passwd " + JSON.stringify(root._user) + " | cut -d: -f5 | cut -d, -f1); " +
            "[ -z \"$DN\" ] && DN=" + JSON.stringify(root._user) + "; " +
            "AUTO='30'; " +
            "AUTOF=" + JSON.stringify(root.autoIntervalFile) + "; " +
            "if [ -r \"$AUTOF\" ]; then " +
            "  AC=$(head -n 1 \"$AUTOF\" | tr -dc '0-9'); " +
            "  [ -n \"$AC\" ] && AUTO=\"$AC\"; " +
            "else " +
            "  printf '30\\n' > \"$AUTOF\"; " +
            "fi; " +
            "printf '%s\\n%s\\n%s\\n%s\\n' \"$WP\" \"$AV\" \"$DN\" \"$AUTO\"; " +
            "find " + JSON.stringify(root._home + "/Pictures/Wallpapers") + " -maxdepth 1 -type f \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \\) 2>/dev/null | sort"]
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = text.split("\n")
                var wp = (lines[0] || "").trim()
                var av = (lines[1] || "").trim()
                var dn = (lines[2] || "").trim()
                var autoStr = (lines[3] || "").trim()
                if (wp.length > 0)
                    root.wallpaperPath = wp
                if (av.length > 0)
                    root.avatarPath = av
                if (dn.length > 0)
                    root.displayName = dn
                if (autoStr.length > 0) {
                    var parsed = parseInt(autoStr, 10)
                    if (!isNaN(parsed))
                        root.autoIntervalMinutes = Math.max(0, parsed)
                }
                var wps = []
                for (var i = 4; i < lines.length; i++) {
                    var item = (lines[i] || "").trim()
                    if (item.length > 0)
                        wps.push(item)
                }
                root.availableWallpapers = wps
            }
        }
    }

    function updateText(text) {
        root.currentText = text
        if (root.showFailure)
            root.showFailure = false
        if (root.lockMessage.length > 0)
            root.lockMessage = ""
    }

    function tryUnlock() {
        if (root.unlockInProgress)
            return
        if (root.currentText.length === 0)
            return

        root.unlockInProgress = true
        root.showFailure = false
        root.lockMessage = ""
        pam.start()
    }

    function reset() {
        pam.abort()
        root.currentText = ""
        root.showFailure = false
        root.unlockInProgress = false
        root.lockMessage = ""
    }

    PamContext {
        id: pam
        configDirectory: Quickshell.shellDir + "/pam.d"
        config: "maclock"

        onMessageChanged: {
            if (message && message.length > 0)
                root.lockMessage = message
        }

        onResponseRequiredChanged: {
            if (!responseRequired)
                return
            respond(root.currentText)
        }

        onCompleted: result => {
            root.unlockInProgress = false
            if (result === PamResult.Success) {
                root.currentText = ""
                root.showFailure = false
                root.lockMessage = ""
                root.unlocking()
            } else {
                root.currentText = ""
                root.showFailure = true
                root.failed()
            }
        }
    }
}
