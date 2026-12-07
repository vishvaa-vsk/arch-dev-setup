import QtQuick

Item {
    id: gg

    property var src: null
    property Item frame: null
    property url shaderUrl: Qt.resolvedUrl("shaders/liquidglass.frag.qsb")
    property real cornerR: 22
    property real thickness: 24
    property real strength: 1.0
    property real tint: 0.32
    property real rim: 0.55
    property real shadowAmt: 0.50
    property bool dark: true
    readonly property real pad: 10
    readonly property bool failed: fx.status === ShaderEffect.Error

    property point fp: Qt.point(0, 0)

    function syncOrigin() {
        if (!gg.frame)
            return
        var p = gg.mapToItem(gg.frame, 0, 0)
        if (p.x !== fp.x || p.y !== fp.y)
            fp = p
    }

    Component.onCompleted: syncOrigin()
    onFrameChanged: syncOrigin()
    onXChanged: syncOrigin()
    onYChanged: syncOrigin()
    onWidthChanged: syncOrigin()
    onHeightChanged: syncOrigin()
    onVisibleChanged: if (visible) syncOrigin()

    Connections {
        target: gg.Window.window
        ignoreUnknownSignals: true
        function onAfterAnimating() {
            if (gg.visible)
                gg.syncOrigin()
        }
    }

    Rectangle {
        visible: gg.failed || !gg.src || !gg.frame
        anchors.fill: parent
        radius: Math.min(gg.cornerR, Math.min(width, height) / 2)
        color: Qt.rgba(0.12, 0.12, 0.14, 0.42)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.22)
    }

    ShaderEffect {
        id: fx
        visible: gg.src !== null && gg.frame !== null && gg.width > 0 && gg.height > 0
        x: -gg.pad
        y: -gg.pad
        width: gg.width + 2 * gg.pad
        height: gg.height + 2 * gg.pad
        blending: true
        fragmentShader: gg.shaderUrl
        onStatusChanged: {
            if (status === ShaderEffect.Error)
                console.warn("[maclock] glass shader error:", log)
        }

        property variant src: gg.src
        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d glassSize: Qt.vector2d(gg.width, gg.height)
        property vector2d srcSize: Qt.vector2d(gg.frame ? Math.max(1, gg.frame.width) : 1, gg.frame ? Math.max(1, gg.frame.height) : 1)
        property vector2d srcOffset: Qt.vector2d(gg.fp.x - gg.pad, gg.fp.y - gg.pad)
        property real pad: gg.pad
        property real radius: gg.cornerR
        property real bezel: Math.min(gg.height * 0.36, 26)
        property real thickness: gg.thickness * gg.strength * 1.6
        property real dispersion: 0.06 * gg.strength * 1.3
        property real magnify: 0.05 * gg.strength * 1.6
        property real rim: gg.rim
        property real grain: 0.006
        property real blurPx: 1.5
        property real tintMix: gg.tint * 0.55
        property real saturation: 1.25
        property real dark: gg.dark ? 1 : 0
        property real debug: 0
        property real shadowAmt: gg.shadowAmt
    }
}
