import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris

Item {
    id: mp
    anchors.fill: parent

    required property Item sceneParent
    required property var baseGlassTex
    required property Item clock
    required property Item login
    property bool isPrimary: true
    property bool shown: true
    property bool leaving: false

    readonly property real u: Math.max(0.85, Math.min(1, height / 900))
    readonly property Item sceneGlass: glassTex
    readonly property bool artBgActive: artBg.visible
    readonly property string fam: "SF Pro Text"

    property bool artExpanded: false
    property string mediaSlot: "bottom"

    function clamp01(v) {
        return Math.max(0, Math.min(1, v))
    }

    readonly property var player: {
        var ps = Mpris.players.values
        var best = null
        for (var i = 0; i < ps.length; i++) {
            if (ps[i].isPlaying)
                return ps[i]
            if (!best && (ps[i].trackTitle || "") !== "")
                best = ps[i]
        }
        return best
    }

    readonly property bool hasMedia: player !== null && player !== undefined && (player.trackTitle || "") !== ""
    readonly property bool artMode: artExpanded && hasMedia && isPrimary && !leaving

    property real artT: artMode ? 1 : 0
    Behavior on artT {
        NumberAnimation {
            id: artAnim
            duration: 600
            easing.type: Easing.OutQuint
        }
    }

    readonly property bool npAnimating: artAnim.running
    readonly property real squash: artT
    readonly property real panelRoom: Math.max(0, artT) * (media.width + 24 * mp.u)

    // Blurred ambient album art background when album art is expanded
    Item {
        id: artBg
        parent: mp.sceneParent
        anchors.fill: parent
        opacity: mp.clamp01(mp.artT)
        visible: opacity > 0.003

        Rectangle {
            anchors.fill: parent
            color: "#0c0c10"
        }

        Repeater {
            model: 2
            delegate: MultiEffect {
                required property int index
                readonly property Item img: index === 0 ? mp.coverOld : mp.coverNew
                anchors.fill: parent
                scale: 1.25
                source: img
                autoPaddingEnabled: false
                blurEnabled: true
                blurMax: 64
                blur: 1.0
                saturation: 0.25
                brightness: -0.16
                opacity: index === 1 ? mp.bgProg : (mp.bgProg < 1 ? 1 : 0)
                visible: img.status === Image.Ready && opacity > 0.003
                z: index
            }
        }
    }

    // Scene capture + blur pipeline for Liquid Glass when album art background is active
    ShaderEffectSource {
        id: sceneTex
        sourceItem: mp.sceneParent
        live: mp.artBgActive
        visible: false
        textureSize: Qt.size(Math.max(1, Math.round(mp.width / 2)), Math.max(1, Math.round(mp.height / 2)))
    }

    MultiEffect {
        id: sceneBlurFx
        source: sceneTex
        width: sceneTex.textureSize.width
        height: sceneTex.textureSize.height
        blurEnabled: true
        blurMax: 32
        blur: 0.35
        autoPaddingEnabled: false
        visible: false
    }

    ShaderEffectSource {
        id: glassTex
        sourceItem: sceneBlurFx
        live: mp.artBgActive
        mipmap: true
        visible: false
    }

    // Track cover transitions
    readonly property string coverUrl: media.pl && media.pl.trackArtUrl ? media.pl.trackArtUrl : ""
    property int coverIdx: 0
    property real coverProg: 1
    property real coverSeed: 0
    property bool coverPending: false

    onCoverUrlChanged: {
        if (coverUrl === "" || !mp.isPrimary)
            return
        var cur = coverIdx === 0 ? coverA : coverB
        if (cur.source.toString() === coverUrl)
            return
        if (cur.source.toString() === "") {
            cur.source = coverUrl
            return
        }
        (coverIdx === 0 ? coverB : coverA).source = coverUrl
        coverPending = true
        coverWait.restart()
        coverTry()
    }

    function coverTry() {
        if (!coverPending)
            return
        var t = coverIdx === 0 ? coverB : coverA
        if (t.status === Image.Loading && coverWait.running)
            return
        coverPending = false
        coverWait.stop()
        coverIdx = 1 - coverIdx
        coverSeed = Math.random()
        coverAnim.restart()
        bgAnim.restart()
    }

    Timer {
        id: coverWait
        interval: 1500
        onTriggered: mp.coverTry()
    }

    NumberAnimation {
        id: coverAnim
        target: mp
        property: "coverProg"
        from: 0
        to: 1
        duration: 950
        easing.type: Easing.InOutCubic
    }

    property real bgProg: 1
    NumberAnimation {
        id: bgAnim
        target: mp
        property: "bgProg"
        from: 0
        to: 1
        duration: 600
        easing.type: Easing.OutCubic
    }

    Image {
        id: coverA
        visible: false
        width: 600
        height: 600
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
        sourceSize: Qt.size(600, 600)
        onStatusChanged: mp.coverTry()
    }

    Image {
        id: coverB
        visible: false
        width: 600
        height: 600
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
        sourceSize: Qt.size(600, 600)
        onStatusChanged: mp.coverTry()
    }

    readonly property Item coverNew: coverIdx === 0 ? coverA : coverB
    readonly property Item coverOld: coverIdx === 0 ? coverB : coverA

    readonly property real pressTop: media.dragging ? Math.max(0, media.slotTop - (media.base + media.dragOff)) : 0
    readonly property real pressBottom: media.dragging ? Math.max(0, (media.base + media.dragOff) - media.slotBottom) : 0
    function squishK(px) {
        return Math.min(1, px / (70 * u))
    }

    // Main Liquid Glass Now Playing Card
    Item {
        id: media
        visible: mp.isPrimary && opacity > 0.002
        readonly property bool expanded: mp.artMode
        readonly property real bigArt: width
        width: 372 * mp.u
        height: (150 * mp.u) + ((138 * mp.u) - (150 * mp.u)) * mp.artT
        x: (mp.width - width) / 2

        readonly property bool on: mp.shown && !mp.leaving && mp.hasMedia
        onOnChanged: {
            if (!on)
                mp.artExpanded = false
        }

        readonly property real slotTop: 0.075 * mp.height + mp.clock.height + 22 * mp.u + mp.panelRoom
        readonly property real slotBottom: mp.login.y - height - 26 * mp.u
        readonly property real base: mp.mediaSlot === "bottom" ? slotBottom : slotTop

        property real dragOff: 0
        property bool settling: false
        readonly property bool dragging: mediaDrag.active
        y: base + dragOff

        property bool settled: false
        Timer {
            running: mp.shown
            interval: 700
            onTriggered: media.settled = true
        }

        opacity: on ? 1 : 0
        scale: !on ? 0.94 : (dragging ? 1.04 : 1)

        transform: Scale {
            origin.x: media.width / 2
            origin.y: mp.pressTop > 0 ? 0 : media.height
            xScale: 1 + 0.05 * mp.squishK(Math.max(mp.pressTop, mp.pressBottom))
            yScale: 1 - 0.10 * mp.squishK(Math.max(mp.pressTop, mp.pressBottom))
            Behavior on xScale { enabled: !media.dragging; NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }
            Behavior on yScale { enabled: !media.dragging; NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }
        }

        z: dragging ? 10 : 0
        Behavior on y {
            enabled: media.settled && !media.dragging && !media.settling && !mp.npAnimating
            NumberAnimation { duration: 600; easing.type: Easing.OutQuint }
        }
        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutQuint } }
        Behavior on scale { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

        DragHandler {
            id: mediaDrag
            target: null
            xAxis.enabled: false
            cursorShape: Qt.ClosedHandCursor
            onTranslationChanged: {
                if (!active)
                    return
                var lo = media.slotTop - media.base
                var hi = media.slotBottom - media.base
                var t = translation.y
                if (t < lo)
                    t = lo - Math.sqrt(lo - t) * 7
                else if (t > hi)
                    t = hi + Math.sqrt(t - hi) * 7
                media.dragOff = t
            }
            onActiveChanged: {
                if (active) {
                    settleAnim.stop()
                    return
                }
                var cur = media.base + media.dragOff
                var slot = Math.abs(cur - media.slotBottom) < Math.abs(cur - media.slotTop) ? "bottom" : "top"
                media.settling = true
                var newBase = slot === "bottom" ? media.slotBottom : media.slotTop
                media.dragOff = cur - newBase
                mp.mediaSlot = slot
                settleAnim.restart()
            }
        }

        NumberAnimation {
            id: settleAnim
            target: media
            property: "dragOff"
            to: 0
            duration: 600
            easing.type: Easing.OutQuint
            onFinished: media.settling = false
        }

        property var pl: null
        Connections {
            target: mp
            function onPlayerChanged() {
                if (mp.player)
                    media.pl = mp.player
            }
        }
        Component.onCompleted: pl = mp.player

        // True Apple Liquid Glass Card
        Glass {
            id: mediaGlass
            anchors.fill: parent
            src: mp.artBgActive ? glassTex : mp.baseGlassTex
            frame: mp
            cornerR: 28 * mp.u
            thickness: 26
            tint: 0.42
            rim: 0.70
            shadowAmt: 0.55
        }

        // Subtle drag handle pill on hover
        HoverHandler { id: mediaHover }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 6 * mp.u
            width: 34 * mp.u
            height: 4 * mp.u
            radius: height / 2
            color: "white"
            opacity: media.dragging ? 0.7 : (mediaHover.hovered ? 0.35 : 0)
            Behavior on opacity { NumberAnimation { duration: 220 } }
        }

        // Album Art (tap to expand into full lockscreen album art view)
        Item {
            id: art
            parent: mp
            z: media.z + 1
            visible: media.visible
            opacity: media.opacity

            readonly property real r: (12 * mp.u) + ((28 * mp.u) - (12 * mp.u)) * mp.artT
            x: (media.x + 16 * mp.u) + (media.x - (media.x + 16 * mp.u)) * mp.artT
            y: (media.y + 16 * mp.u) + ((media.y - media.bigArt - 24 * mp.u) - (media.y + 16 * mp.u)) * mp.artT
            width: (58 * mp.u) + (media.bigArt - (58 * mp.u)) * mp.artT
            height: width

            RectangularShadow {
                anchors.fill: parent
                radius: art.r
                blur: 40 * mp.u
                spread: 0
                offset.y: 14 * mp.u
                color: Qt.rgba(0, 0, 0, 0.55)
                opacity: mp.clamp01(mp.artT)
            }

            Rectangle {
                anchors.fill: parent
                radius: art.r
                color: Qt.rgba(1, 1, 1, 0.12)
            }

            TapHandler {
                onTapped: mp.artExpanded = !mp.artExpanded
            }
            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            Glyph {
                visible: artImg.status !== Image.Ready
                anchors.centerIn: parent
                width: 24 * mp.u
                height: 24 * mp.u
                kind: "note"
                color: Qt.rgba(1, 1, 1, 0.65)
            }

            ShaderEffectSource { id: covOldSrc; sourceItem: mp.coverOld; visible: false; smooth: true; mipmap: true }
            ShaderEffectSource { id: covNewSrc; sourceItem: mp.coverNew; visible: false; smooth: true; mipmap: true }

            ShaderEffect {
                id: artImg
                anchors.fill: parent
                readonly property int status: mp.coverNew.status
                visible: mp.coverUrl !== ""
                opacity: mp.coverNew.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 350; easing.type: Easing.OutQuint } }
                fragmentShader: Qt.resolvedUrl("shaders/burn.frag.qsb")
                property variant oldTex: covOldSrc
                property variant newTex: covNewSrc
                property real progress: mp.coverProg
                property vector2d itemSize: Qt.vector2d(width, height)
                property real radius: art.r
                property real seed: mp.coverSeed
            }

            Rectangle {
                anchors.fill: parent
                radius: art.r
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.18)
            }
        }

        // Track Title & Artist
        Column {
            id: txtCol
            x: (87 * mp.u) + ((18 * mp.u) - (87 * mp.u)) * mp.artT
            y: (16 * mp.u + (58 * mp.u - height) / 2) + ((16 * mp.u) - (16 * mp.u + (58 * mp.u - height) / 2)) * mp.artT
            width: media.width - x - 18 * mp.u
            spacing: 2 * mp.u

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: media.pl ? (media.pl.trackTitle || "") : ""
                horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                color: "white"
                font.family: mp.fam
                font.pixelSize: 15 * mp.u
                font.weight: Font.DemiBold
                renderType: Text.NativeRendering
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: media.pl ? (media.pl.trackArtist || media.pl.identity || "") : ""
                horizontalAlignment: media.expanded ? Text.AlignHCenter : Text.AlignLeft
                color: Qt.rgba(1, 1, 1, 0.68)
                font.family: mp.fam
                font.pixelSize: 13 * mp.u
                renderType: Text.NativeRendering
            }
        }

        // Progress Scrubber
        Item {
            id: scrub
            x: 18 * mp.u
            width: parent.width - 36 * mp.u
            y: (88 * mp.u) + ((txtCol.y + txtCol.height + 10 * mp.u) - (88 * mp.u)) * mp.artT
            height: 16 * mp.u

            readonly property real len: media.pl && media.pl.lengthSupported ? media.pl.length : 0
            property real pos: 0
            readonly property real frac: len > 0 ? Math.max(0, Math.min(1, pos / len)) : 0

            function fmt(s) {
                s = Math.max(0, Math.floor(s))
                var m = Math.floor(s / 60)
                var r = s % 60
                return m + ":" + (r < 10 ? "0" : "") + r
            }

            Timer {
                interval: 500
                repeat: true
                triggeredOnStart: true
                running: media.visible && media.pl !== null
                onTriggered: {
                    if (!media.pl)
                        return
                    if (media.pl.positionSupported) {
                        media.pl.positionChanged()
                        scrub.pos = media.pl.position
                    }
                }
            }

            Text {
                id: tL
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: scrub.fmt(scrub.pos)
                color: Qt.rgba(1, 1, 1, 0.62)
                font.family: mp.fam
                font.pixelSize: 11 * mp.u
                font.features: { "tnum": 1 }
                renderType: Text.NativeRendering
            }

            Text {
                id: tR
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: scrub.len > 0 ? "-" + scrub.fmt(scrub.len - scrub.pos) : "--:--"
                color: Qt.rgba(1, 1, 1, 0.62)
                font.family: mp.fam
                font.pixelSize: 11 * mp.u
                font.features: { "tnum": 1 }
                renderType: Text.NativeRendering
            }

            Item {
                id: bar
                anchors.left: tL.right
                anchors.right: tR.left
                anchors.leftMargin: 10 * mp.u
                anchors.rightMargin: 10 * mp.u
                anchors.verticalCenter: parent.verticalCenter
                height: (barMa.containsMouse || barMa.pressed ? 8 : 5) * mp.u
                Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: Qt.rgba(1, 1, 1, 0.22)
                }

                Rectangle {
                    height: parent.height
                    radius: height / 2
                    width: Math.max(height, parent.width * scrub.frac)
                    color: Qt.rgba(1, 1, 1, 0.90)
                    Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.Linear } }
                }

                MouseArea {
                    id: barMa
                    anchors.fill: parent
                    anchors.margins: -8
                    hoverEnabled: true
                    enabled: media.pl !== null && media.pl.canSeek && scrub.len > 0
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: mouse => {
                        var f = Math.max(0, Math.min(1, (mouse.x - 8) / bar.width))
                        media.pl.position = f * scrub.len
                        scrub.pos = f * scrub.len
                    }
                }
            }
        }

        // Playback Controls
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: scrub.y + scrub.height + 6 * mp.u
            spacing: 28 * mp.u

            Repeater {
                model: ["prev", "play", "next"]
                delegate: Item {
                    id: tb
                    required property string modelData
                    readonly property bool big: modelData === "play"
                    width: (big ? 38 : 32) * mp.u
                    height: 34 * mp.u

                    readonly property bool can: media.pl !== null && (
                        modelData === "prev" ? media.pl.canGoPrevious
                        : modelData === "next" ? media.pl.canGoNext
                        : media.pl.canTogglePlaying
                    )
                    opacity: can ? 1 : 0.35

                    Rectangle {
                        anchors.centerIn: parent
                        width: 40 * mp.u
                        height: width
                        radius: width / 2
                        color: Qt.rgba(1, 1, 1, tma.pressed ? 0.22 : 0.12)
                        opacity: tma.containsMouse ? 1 : 0
                        scale: tma.containsMouse ? 1 : 0.6
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                    }

                    MorphGlyph {
                        anchors.centerIn: parent
                        width: (tb.big ? 26 : 22) * mp.u
                        height: width
                        kind: tb.modelData === "play" ? (media.pl && media.pl.isPlaying ? "pause" : "play") : tb.modelData
                        color: "white"
                        scale: tma.pressed ? 0.84 : 1
                        Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutQuint } }
                    }

                    MouseArea {
                        id: tma
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        enabled: tb.can
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (tb.modelData === "prev")
                                media.pl.previous()
                            else if (tb.modelData === "next")
                                media.pl.next()
                            else
                                media.pl.togglePlaying()
                        }
                    }
                }
            }
        }
    }
}
