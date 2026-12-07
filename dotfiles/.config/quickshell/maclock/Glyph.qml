import QtQuick

Canvas {
    id: gl
    property string kind: ""
    property color color: "white"
    width: 18
    height: 18
    antialiasing: true

    onKindChanged: requestPaint()
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        var ctx = getContext("2d");
        ctx.reset();
        var s = Math.min(width, height) / 18;
        ctx.scale(s, s);
        ctx.strokeStyle = color;
        ctx.fillStyle = color;
        ctx.lineWidth = 1.5;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        var PI = Math.PI;

        function circ(x, y, r) {
            ctx.beginPath();
            ctx.arc(x, y, r, 0, PI * 2);
        }
        function line(x1, y1, x2, y2) {
            ctx.beginPath();
            ctx.moveTo(x1, y1);
            ctx.lineTo(x2, y2);
            ctx.stroke();
        }
        function poly(p, fill) {
            ctx.beginPath();
            ctx.moveTo(p[0], p[1]);
            for (var i = 2; i < p.length; i += 2)
                ctx.lineTo(p[i], p[i + 1]);
            if (fill) {
                ctx.closePath();
                ctx.fill();
            } else {
                ctx.stroke();
            }
        }
        function rpoly(p, r) {
            var n = p.length / 2;
            ctx.beginPath();
            ctx.moveTo((p[0] + p[2 * (n - 1)]) / 2, (p[1] + p[2 * (n - 1) + 1]) / 2);
            for (var q = 0; q < n; q++) {
                var x = p[2 * q], y = p[2 * q + 1];
                var nx = p[2 * ((q + 1) % n)], ny = p[2 * ((q + 1) % n) + 1];
                ctx.arcTo(x, y, (x + nx) / 2, (y + ny) / 2, r);
            }
            ctx.closePath();
            ctx.fill();
        }
        function rrect(x, y, w, h, r) {
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.lineTo(x + w - r, y);
            ctx.arcTo(x + w, y, x + w, y + r, r);
            ctx.lineTo(x + w, y + h - r);
            ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
            ctx.lineTo(x + r, y + h);
            ctx.arcTo(x, y + h, x, y + h - r, r);
            ctx.lineTo(x, y + r);
            ctx.arcTo(x, y, x + r, y, r);
            ctx.closePath();
        }

        var k = kind;
        if (k === "play") {
            rpoly([5, 3.2, 15, 9, 5, 14.8], 0.8);
        } else if (k === "pause") {
            rrect(4.2, 3.4, 3.4, 11.2, 0.7);
            ctx.fill();
            rrect(10.4, 3.4, 3.4, 11.2, 0.7);
            ctx.fill();
        } else if (k === "next") {
            rpoly([1.8, 4, 8.6, 9, 1.8, 14], 0.6);
            rpoly([9.4, 4, 16.2, 9, 9.4, 14], 0.6);
        } else if (k === "prev") {
            rpoly([16.2, 4, 9.4, 9, 16.2, 14], 0.6);
            rpoly([8.6, 4, 1.8, 9, 8.6, 14], 0.6);
        } else if (k === "note") {
            line(7, 12.5, 7, 3.5);
            line(7, 3.5, 14, 2.2);
            line(14, 2.2, 14, 11);
            circ(5.2, 13, 2);
            ctx.fill();
            circ(12.2, 11.6, 2);
            ctx.fill();
        } else if (k === "moon") {
            circ(9, 9, 6.4);
            ctx.fill();
            ctx.globalCompositeOperation = "destination-out";
            circ(12.1, 6.5, 5.2);
            ctx.fill();
            ctx.globalCompositeOperation = "source-over";
        } else if (k === "power") {
            ctx.beginPath();
            ctx.arc(9, 9.6, 5.8, -PI / 2 + 0.65, -PI / 2 - 0.65 + PI * 2, false);
            ctx.stroke();
            line(9, 2.4, 9, 8.2);
        } else if (k === "restart") {
            ctx.beginPath();
            ctx.arc(9, 9, 5.6, -1.0, 4.4, false);
            ctx.stroke();
            rpoly([9.8, 2.7, 6.5, 1.8, 7.8, 5.2], 0.2);
        } else if (k === "monitor") {
            rrect(2.2, 3.2, 13.6, 9.2, 1.8);
            ctx.stroke();
            line(6.4, 15.2, 11.6, 15.2);
            line(9, 12.4, 9, 15.2);
        } else if (k === "cc") {
            rrect(2, 3, 14, 5.2, 2.6);
            ctx.stroke();
            circ(12.4, 5.6, 1.5);
            ctx.fill();
            rrect(2, 9.8, 14, 5.2, 2.6);
            ctx.stroke();
            circ(5.6, 12.4, 1.5);
            ctx.fill();
        } else if (k === "photo") {
            rrect(2.4, 3.4, 13.2, 11.2, 2.2);
            ctx.stroke();
            circ(6.4, 7.4, 1.3);
            ctx.fill();
            poly([3.2, 13.4, 7.6, 9.4, 10.4, 12, 12.4, 10.2, 14.8, 13.4], false);
        } else if (k === "chevL") {
            poly([11, 3.8, 5.8, 9, 11, 14.2], false);
        } else if (k === "chevR") {
            poly([7, 3.8, 12.2, 9, 7, 14.2], false);
        } else if (k === "shuffle") {
            ctx.beginPath(); ctx.moveTo(2, 5.5); ctx.lineTo(5, 5.5); ctx.bezierCurveTo(8.5, 5.5, 9.5, 12.5, 13, 12.5); ctx.lineTo(15.5, 12.5); ctx.stroke();
            ctx.beginPath(); ctx.moveTo(2, 12.5); ctx.lineTo(5, 12.5); ctx.bezierCurveTo(8.5, 12.5, 9.5, 5.5, 13, 5.5); ctx.lineTo(15.5, 5.5); ctx.stroke();
            poly([13.6, 3.4, 16, 5.5, 13.6, 7.6], false);
            poly([13.6, 10.4, 16, 12.5, 13.6, 14.6], false);
        }
    }
}
