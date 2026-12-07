pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

WlSessionLockSurface {
    id: root

    required property WlSessionLock lock
    required property LockContext context

    readonly property bool unlocking: unlockAnim.running
    readonly property bool isPrimary: (Quickshell.screens.length === 0) || (root.screen === Quickshell.screens[0])
    property bool controlCenterOpen: false

    color: "transparent"

    FontLoader {
        id: sfDisplayBlack
        source: "file://" + (Quickshell.env("HOME") || "") + "/.local/share/fonts/SF-Pro/SF-Pro-Display-Black.otf"
    }

    FontLoader {
        id: sfDisplaySemibold
        source: "file://" + (Quickshell.env("HOME") || "") + "/.local/share/fonts/SF-Pro/SF-Pro-Display-Semibold.otf"
    }

    FontLoader {
        id: sfTextRegular
        source: "file://" + (Quickshell.env("HOME") || "") + "/.local/share/fonts/SF-Pro/SF-Pro-Text-Regular.otf"
    }

    SystemClock {
        id: clock
        precision: SystemClock.Seconds
    }

    readonly property string timeText: Qt.formatTime(clock.date, "HH:mm")
    readonly property string dateText: Qt.formatDate(clock.date, "dddd, MMMM d")

    function playUnlock() {
        if (unlockAnim.running)
            return
        unlockAnim.start()
    }

    Connections {
        target: root.context
        function onUnlocking() {
            root.playUnlock()
        }
    }

    Connections {
        target: root.lock
        function onLockedChanged() {
            if (root.lock.locked) {
                root.controlCenterOpen = false
                passInput.forceActiveFocus()
            }
        }
    }

    SequentialAnimation {
        id: unlockAnim
        ParallelAnimation {
            NumberAnimation { target: content; property: "opacity"; to: 0; duration: root.context.unlockAnimDuration - 60; easing.type: Easing.InQuad }
            NumberAnimation { target: content; property: "scale"; to: 0.96; duration: root.context.unlockAnimDuration - 60; easing.type: Easing.InQuad }
            NumberAnimation { target: background; property: "opacity"; to: 0; duration: root.context.unlockAnimDuration; easing.type: Easing.InQuad }
        }
    }

    // Wallpaper background layer (and ambient blurred album art container)
    Item {
        id: background
        anchors.fill: parent
        opacity: 1

        Rectangle {
            anchors.fill: parent
            color: "#0b0c10"
        }

        Image {
            id: wallpaperImage
            anchors.fill: parent
            source: root.context.wallpaperSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            smooth: true
            sourceSize: Qt.size(
                Math.max(1, root.width * (root.screen?.devicePixelRatio ?? 1)),
                Math.max(1, root.height * (root.screen?.devicePixelRatio ?? 1))
            )

            scale: 1.03
            Behavior on scale {
                NumberAnimation { duration: 750; easing.type: Easing.OutCubic }
            }
            Component.onCompleted: wallpaperImage.scale = 1.0
        }

        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: 0.06
        }
    }

    // Offscreen GPU backdrop blur pipeline for Liquid Glass cards, pills, and clock
    ShaderEffectSource {
        id: backdropSrc
        sourceItem: background
        live: true
        visible: false
        textureSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
    }

    // Smooth frosted GPU backdrop texture for Liquid Glass cards, pills & clock
    MultiEffect {
        id: glassBlurFx
        visible: false
        width: Math.max(1, Math.round(root.width * 0.5))
        height: Math.max(1, Math.round(root.height * 0.5))
        source: backdropSrc
        blurEnabled: true
        blur: 0.82
        blurMax: 48
        blurMultiplier: 1.3
        brightness: 0.10
        autoPaddingEnabled: false
    }

    ShaderEffectSource {
        id: glassBackdropTex
        visible: false
        sourceItem: glassBlurFx
        live: true
        mipmap: true
        smooth: true
        textureSize: Qt.size(glassBlurFx.width, glassBlurFx.height)
    }

    // Main Lockscreen Content
    Item {
        id: content
        anchors.fill: parent
        opacity: 0
        scale: 1.03

        transform: Translate {
            id: contentTranslate
            y: -14
            Behavior on y {
                NumberAnimation { duration: 380; easing.type: Easing.OutCubic }
            }
        }

        Component.onCompleted: {
            content.opacity = 1
            content.scale = 1
            contentTranslate.y = 0
            passInput.forceActiveFocus()
        }

        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

        // Click outside Control Center to close it
        MouseArea {
            anchors.fill: parent
            enabled: root.controlCenterOpen
            onClicked: root.controlCenterOpen = false
        }

        // Date (macOS Sequoia / Tahoe top lockscreen date)
        Text {
            id: dateLabel
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: Math.round(parent.height * 0.092)
            text: root.dateText
            color: Qt.rgba(1, 1, 1, 0.92)
            font.family: sfDisplaySemibold.name
            font.pixelSize: Math.max(18, Math.round(root.height * 0.023))
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
            layer.enabled: true
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#40000000"
                shadowBlur: 0.45
                shadowVerticalOffset: 1
            }
        }

        // Padded Clock Container (prevents glyph ascender or blur-edge clipping)
        Item {
            id: clockBox
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: dateLabel.bottom
            anchors.topMargin: -14
            width: clockRow.width + 64
            height: clockRow.height + 48

            Row {
                id: clockRow
                anchors.centerIn: parent
                spacing: 0

                readonly property int baseDigitSize: Math.round(root.height * 0.125)
                readonly property int targetDigitSize: Math.round(baseDigitSize * (1 - 0.44 * macPlayer.squash))
                property int digitSize: targetDigitSize
                onTargetDigitSizeChanged: digitSize = targetDigitSize
                Behavior on digitSize { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

                readonly property var timeParts: root.timeText.split(":")
                readonly property color textColor: "#ffffffff"

                Text {
                    text: clockRow.timeParts[0] ?? ""
                    color: clockRow.textColor
                    font.family: sfDisplayBlack.name
                    font.pixelSize: clockRow.digitSize
                    font.weight: Font.Black
                    font.letterSpacing: -3
                    renderType: Text.QtRendering
                }

                Text {
                    text: ":"
                    color: clockRow.textColor
                    font.family: sfDisplayBlack.name
                    font.pixelSize: Math.round(clockRow.digitSize * 1.04)
                    font.weight: Font.Black
                    topPadding: -Math.round(clockRow.digitSize * 0.09)
                    renderType: Text.QtRendering
                }

                Text {
                    text: clockRow.timeParts[1] ?? ""
                    color: clockRow.textColor
                    font.family: sfDisplayBlack.name
                    font.pixelSize: clockRow.digitSize
                    font.weight: Font.Black
                    font.letterSpacing: -3
                    renderType: Text.QtRendering
                }
            }
        }

        ShaderEffectSource {
            id: clockMaskSource
            sourceItem: clockBox
            hideSource: true
            live: true
            visible: false
            smooth: true
            textureSize: Qt.size(Math.max(1, clockBox.width * 2), Math.max(1, clockBox.height * 2))
        }

        ShaderEffectSource {
            id: clockSceneCrop
            sourceItem: macPlayer.artBgActive ? macPlayer.sceneGlass : background
            sourceRect: Qt.rect(clockBox.x, clockBox.y, clockBox.width, clockBox.height)
            live: true
            visible: false
        }

        // Soft ambient shadow behind the clock
        MultiEffect {
            anchors.fill: clockBox
            source: clockMaskSource
            opacity: 0.24
            blurEnabled: true
            blur: 0.45
            blurMax: 24
            autoPaddingEnabled: false
            colorization: 1.0
            colorizationColor: "#000000"
        }

        // Smooth frosted wallpaper bleed-through masked cleanly to the clock glyphs
        MultiEffect {
            anchors.fill: clockBox
            source: clockSceneCrop
            blurEnabled: true
            blur: 0.72
            blurMax: 44
            brightness: 0.28
            saturation: 0.35
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: clockMaskSource
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        // Smooth vertical translucent glass gradient overlay (zero step-border artifacts)
        Item {
            id: clockTintGrad
            anchors.fill: clockBox
            visible: false
            layer.enabled: true
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.74) }
                    GradientStop { position: 0.55; color: Qt.rgba(1, 1, 1, 0.62) }
                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.54) }
                }
            }
        }

        MultiEffect {
            anchors.fill: clockBox
            source: clockTintGrad
            maskEnabled: true
            maskSource: clockMaskSource
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Item {
            id: clockExtent
            height: clockBox.y + clockBox.height - Math.round(root.height * 0.075)
        }

        // Apple Liquid Glass Media Player (MPRIS)
        MediaPlayer {
            id: macPlayer
            sceneParent: background
            baseGlassTex: glassBackdropTex
            clock: clockExtent
            login: loginArea
            isPrimary: root.isPrimary
            shown: !root.unlocking
            leaving: root.unlocking
        }

        // Top-Right Liquid Glass Control Bar (matching macOS top-right icons + Control Center)
        Item {
            id: topRightPill
            visible: root.isPrimary
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.topMargin: 18
            anchors.rightMargin: 22
            width: topIconsRow.implicitWidth + 20
            height: 32
            z: 20

            Glass {
                anchors.fill: parent
                src: macPlayer.artBgActive ? macPlayer.sceneGlass : glassBackdropTex
                frame: content
                cornerR: 16
                thickness: 14
                tint: root.controlCenterOpen ? 0.30 : 0.20
                rim: 0.55
                shadowAmt: 0.28
                dark: false
            }

            Row {
                id: topIconsRow
                anchors.centerIn: parent
                spacing: 12

                Repeater {
                    model: [
                        { kind: "monitor", tip: "Sleep" },
                        { kind: "restart", tip: "Restart" },
                        { kind: "power", tip: "Shut Down" },
                        { kind: "cc", tip: "Controls" }
                    ]
                    delegate: Item {
                        required property var modelData
                        width: 18
                        height: 22
                        Glyph {
                            anchors.centerIn: parent
                            width: 14
                            height: 14
                            kind: modelData.kind
                            color: Qt.rgba(1, 1, 1, topIconMa.containsMouse ? 1.0 : 0.88)
                        }
                        MouseArea {
                            id: topIconMa
                            anchors.fill: parent
                            anchors.margins: -4
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.controlCenterOpen = !root.controlCenterOpen
                        }
                    }
                }
            }
        }

        // Top-Right Liquid Glass Control Center Popover (Power + Lockscreen Wallpaper Switcher)
        Item {
            id: controlCenter
            visible: root.isPrimary && opacity > 0.01
            z: 21
            anchors.top: topRightPill.bottom
            anchors.topMargin: 10
            anchors.right: topRightPill.right
            width: 248
            height: ccCol.implicitHeight + 28

            opacity: root.controlCenterOpen ? 1 : 0
            scale: root.controlCenterOpen ? 1 : 0.94
            transformOrigin: Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: {}
            }

            Glass {
                anchors.fill: parent
                src: macPlayer.artBgActive ? macPlayer.sceneGlass : glassBackdropTex
                frame: content
                cornerR: 22
                thickness: 22
                tint: 0.34
                rim: 0.72
                shadowAmt: 0.48
                dark: true
            }

            Column {
                id: ccCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 12

                // Power Tiles Row
                Row {
                    width: parent.width
                    spacing: 8

                    Repeater {
                        model: [
                            { label: "Sleep", kind: "moon", cmd: ["systemctl", "suspend"] },
                            { label: "Restart", kind: "restart", cmd: ["systemctl", "reboot"] },
                            { label: "Shut Down", kind: "power", cmd: ["systemctl", "poweroff"] }
                        ]
                        delegate: Item {
                            id: ccTile
                            required property var modelData
                            width: (ccCol.width - 16) / 3
                            height: 62

                            Rectangle {
                                anchors.fill: parent
                                radius: 14
                                color: Qt.rgba(1, 1, 1, tileMa.pressed ? 0.24 : (tileMa.containsMouse ? 0.16 : 0.09))
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, tileMa.containsMouse ? 0.26 : 0.14)
                                Behavior on color { ColorAnimation { duration: 140 } }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 5
                                Glyph {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    width: 16
                                    height: 16
                                    kind: ccTile.modelData.kind
                                    color: "#ffffff"
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: ccTile.modelData.label
                                    color: Qt.rgba(1, 1, 1, 0.92)
                                    font.family: "SF Pro Text"
                                    font.pixelSize: 11
                                    font.weight: Font.Medium
                                    renderType: Text.NativeRendering
                                }
                            }

                            MouseArea {
                                id: tileMa
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.controlCenterOpen = false
                                    Quickshell.execDetached(ccTile.modelData.cmd)
                                }
                            }
                        }
                    }
                }

                // Lockscreen Wallpaper Switcher Row
                Item {
                    width: parent.width
                    height: 68
                    visible: root.context.availableWallpapers.length > 0

                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: Qt.rgba(1, 1, 1, 0.09)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.14)
                    }

                    Column {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        anchors.topMargin: 8
                        anchors.bottomMargin: 8
                        spacing: 6

                        Row {
                            width: parent.width
                            spacing: 8

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 15
                                height: 15
                                kind: "photo"
                                color: Qt.rgba(1, 1, 1, 0.85)
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 82
                                Text {
                                    width: parent.width
                                    text: "Lock Wallpaper"
                                    color: "#ffffff"
                                    font.family: "SF Pro Text"
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    renderType: Text.NativeRendering
                                }
                                Text {
                                    width: parent.width
                                    elide: Text.ElideMiddle
                                    text: root.context.wallpaperPath.split("/").pop() || "Default"
                                    color: Qt.rgba(1, 1, 1, 0.65)
                                    font.family: "SF Pro Text"
                                    font.pixelSize: 10
                                    renderType: Text.NativeRendering
                                }
                            }

                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: Qt.rgba(1, 1, 1, prevWpMa.containsMouse ? 0.22 : 0.10)
                                }
                                Glyph { anchors.centerIn: parent; width: 12; height: 12; kind: "chevL"; color: "#ffffff" }
                                MouseArea {
                                    id: prevWpMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.context.cycleWallpaper(-1)
                                }
                            }

                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 24
                                height: 24
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 12
                                    color: Qt.rgba(1, 1, 1, nextWpMa.containsMouse ? 0.22 : 0.10)
                                }
                                Glyph { anchors.centerIn: parent; width: 12; height: 12; kind: "chevR"; color: "#ffffff" }
                                MouseArea {
                                    id: nextWpMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.context.cycleWallpaper(1)
                                }
                            }
                        }

                        // Auto Random Shuffle Row
                        Row {
                            width: parent.width
                            spacing: 6

                            Item {
                                width: 118
                                height: 20
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: root.context.autoRandomEnabled
                                        ? Qt.rgba(1, 1, 1, autoMa.containsMouse ? 0.28 : 0.20)
                                        : Qt.rgba(1, 1, 1, autoMa.containsMouse ? 0.16 : 0.08)
                                }
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 5
                                    Glyph {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 11
                                        height: 11
                                        kind: "shuffle"
                                        color: root.context.autoRandomEnabled ? "#ffffff" : Qt.rgba(1, 1, 1, 0.55)
                                    }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.context.autoRandomEnabled
                                            ? ("Auto · " + root.context.autoIntervalMinutes + "m")
                                            : "Auto · Off"
                                        color: root.context.autoRandomEnabled ? "#ffffff" : Qt.rgba(1, 1, 1, 0.65)
                                        font.family: "SF Pro Text"
                                        font.pixelSize: 10
                                        font.weight: Font.Medium
                                        renderType: Text.NativeRendering
                                    }
                                }
                                MouseArea {
                                    id: autoMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.context.setAutoInterval(root.context.autoRandomEnabled ? 0 : 30)
                                }
                            }

                            Item {
                                width: parent.width - 124
                                height: 20
                                Rectangle {
                                    anchors.fill: parent
                                    radius: 10
                                    color: Qt.rgba(1, 1, 1, rndMa.containsMouse ? 0.20 : 0.10)
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: "Random Now"
                                    color: Qt.rgba(1, 1, 1, 0.90)
                                    font.family: "SF Pro Text"
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    renderType: Text.NativeRendering
                                }
                                MouseArea {
                                    id: rndMa
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.context.pickRandomWallpaper()
                                }
                            }
                        }
                    }
                }
            }
        }

        // Authentic macOS Bottom-Center Login Pod: Avatar -> Username -> Password Pill -> Enter your password
        Column {
            id: loginArea
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Math.round(parent.height * 0.055)
            spacing: 7

            // Circular User Avatar
            Item {
                id: avatarWrap
                anchors.horizontalCenter: parent.horizontalCenter
                width: 58
                height: 58

                Rectangle {
                    id: avatarMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                    layer.enabled: true
                }

                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: avatarMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    Image {
                        id: avatarImg
                        anchors.fill: parent
                        source: root.context.avatarUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        cache: true
                        opacity: status === Image.Ready ? 1 : 0
                        sourceSize: Qt.size(
                            58 * (root.screen?.devicePixelRatio ?? 1),
                            58 * (root.screen?.devicePixelRatio ?? 1)
                        )
                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }

                    Rectangle {
                        anchors.fill: parent
                        opacity: avatarImg.status === Image.Ready ? 0 : 1
                        color: Qt.rgba(1, 1, 1, 0.16)
                        Text {
                            anchors.centerIn: parent
                            text: (root.context.displayName || "V").charAt(0).toUpperCase()
                            color: "#ffffff"
                            font.family: "SF Pro Display"
                            font.pixelSize: 22
                            font.weight: Font.DemiBold
                            renderType: Text.NativeRendering
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.color: Qt.rgba(1, 1, 1, 0.22)
                    border.width: 1
                }
            }

            // Username (ALWAYS visible above password pill)
            Text {
                id: userNameLabel
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.context.displayName
                color: "#ffffff"
                font.family: "SF Pro Display"
                font.pixelSize: 15
                font.weight: Font.Bold
                renderType: Text.NativeRendering
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#66000000"
                    shadowBlur: 0.4
                    shadowVerticalOffset: 1
                }
            }

            // Liquid Glass Password Pill
            Item {
                id: passField
                anchors.horizontalCenter: parent.horizontalCenter
                width: 212
                height: 31

                transform: Translate {
                    id: shakeTx
                    x: 0
                }

                Item {
                    id: pill
                    anchors.fill: parent

                    Glass {
                        anchors.fill: parent
                        src: macPlayer.artBgActive ? macPlayer.sceneGlass : glassBackdropTex
                        frame: content
                        cornerR: pill.height / 2
                        thickness: 12
                        tint: 0.24
                        rim: 0.45
                        shadowAmt: 0.28
                        dark: false
                    }

                    TextInput {
                        id: passInput
                        anchors.fill: parent
                        anchors.leftMargin: passInput.text.length === 0 ? 14 : 16
                        anchors.rightMargin: passInput.text.length === 0 ? 14 : 32
                        horizontalAlignment: passInput.text.length === 0 ? Text.AlignHCenter : Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                        color: "#ffffff"
                        font.family: "SF Pro Display"
                        font.pixelSize: 19
                        font.weight: Font.Bold
                        font.letterSpacing: 3
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        passwordMaskDelay: 0
                        clip: true
                        renderType: Text.NativeRendering
                        selectionColor: Qt.rgba(1, 1, 1, 0.35)
                        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                        enabled: !root.context.unlockInProgress

                        focus: true
                        onActiveFocusChanged: {
                            if (!activeFocus && !root.unlocking)
                                passInput.forceActiveFocus()
                        }

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                passInput.text = ""
                                event.accepted = true
                            }
                        }

                        property bool _syncingFromContext: false

                        onTextChanged: {
                            if (!_syncingFromContext)
                                root.context.updateText(text)
                        }
                        onAccepted: root.context.tryUnlock()

                        Connections {
                            target: root.context
                            function onCurrentTextChanged() {
                                if (passInput.text === root.context.currentText)
                                    return
                                passInput._syncingFromContext = true
                                passInput.text = root.context.currentText
                                passInput._syncingFromContext = false
                            }
                            function onFailed() {
                                wiggleAnim.restart()
                            }
                        }

                        Text {
                            anchors.fill: parent
                            visible: passInput.text.length === 0
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            text: "Enter Password"
                            color: Qt.rgba(1, 1, 1, 0.72)
                            font.family: "SF Pro Text"
                            font.pixelSize: 13
                            font.weight: Font.Normal
                            renderType: Text.NativeRendering
                        }
                    }

                    Rectangle {
                        id: submitRing
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        width: 23
                        height: 23
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, submitMa.pressed ? 0.36 : 0.22)
                        opacity: passInput.text.length === 0 ? 0 : 1
                        visible: !root.context.unlockInProgress
                        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.centerIn: parent
                            text: "\u2192"
                            color: "#ffffff"
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            renderType: Text.NativeRendering
                        }

                        MouseArea {
                            id: submitMa
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.context.tryUnlock()
                        }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 11
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.context.unlockInProgress
                        text: "…"
                        color: Qt.rgba(1, 1, 1, 0.78)
                        font.pixelSize: 13
                        renderType: Text.NativeRendering
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    z: -1
                    onClicked: passInput.forceActiveFocus()
                }

                SequentialAnimation {
                    id: wiggleAnim
                    loops: 1
                    running: false
                    PropertyAction { target: shakeTx; property: "x"; value: 0 }
                    NumberAnimation { target: shakeTx; property: "x"; to: -10; duration: 45; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTx; property: "x"; to: 10; duration: 45; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTx; property: "x"; to: -8; duration: 45; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTx; property: "x"; to: 8; duration: 45; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTx; property: "x"; to: -4; duration: 40; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTx; property: "x"; to: 4; duration: 40; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: shakeTx; property: "x"; to: 0; duration: 40; easing.type: Easing.InOutQuad }
                }
            }
        }
    }
}
