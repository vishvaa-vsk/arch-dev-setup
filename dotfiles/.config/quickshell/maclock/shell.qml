pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property bool lockOnStart: Quickshell.env("MACLOCK_NO_AUTO_LOCK") !== "1"

    LockContext {
        id: lockContext

        onUnlocking: unlockCloseTimer.restart()
        onUnlocked: {
            lock.locked = false
        }
    }

    readonly property var primaryScreen: Quickshell.screens[0] ?? null

    Image {
        id: wallpaperPreloader
        visible: false
        asynchronous: true
        cache: true
        source: lockContext.wallpaperSource
        sourceSize: root.primaryScreen
            ? Qt.size(
                root.primaryScreen.width * (root.primaryScreen.devicePixelRatio ?? 1),
                root.primaryScreen.height * (root.primaryScreen.devicePixelRatio ?? 1)
            )
            : undefined
    }

    Image {
        id: avatarPreloader
        visible: false
        asynchronous: true
        cache: true
        source: lockContext.avatarUrl
        sourceSize: root.primaryScreen
            ? Qt.size(64 * (root.primaryScreen.devicePixelRatio ?? 1), 64 * (root.primaryScreen.devicePixelRatio ?? 1))
            : undefined
    }

    Timer {
        id: unlockCloseTimer
        interval: lockContext.unlockAnimDuration
        onTriggered: lockContext.unlocked()
    }

    WlSessionLock {
        id: lock
        locked: root.lockOnStart

        onLockedChanged: {
            if (locked) {
                lockContext.refreshAssets()
            } else {
                lockContext.reset()
            }
        }

        LockSurface {
            lock: lock
            context: lockContext
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            if (!lock.locked) {
                lockContext.refreshAssets()
                lock.locked = true
            }
        }

        function setWallpaper(path: string): void {
            lockContext.setWallpaper(path)
        }

        function nextRandomWallpaper(): void {
            lockContext.pickRandomWallpaper()
        }

        function setAutoInterval(minutes: int): void {
            lockContext.setAutoInterval(minutes)
        }

        function reloadWallpaper(): void {
            lockContext.refreshAssets()
        }

        function isLocked(): bool {
            return lock.locked
        }
    }
}
