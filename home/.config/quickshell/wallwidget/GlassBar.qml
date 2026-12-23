// One liquid-glass capsule: faint tint, lens-bright edges, top sheen,
// specular streak and a caustic glow at the base. No blur: it stays clear.
import QtQuick

Item {
    id: bar
    property color tintLow: "#0a84ff"
    property color tintHigh: "#bf5af2"
    property bool light: false          // light wallpaper: stronger rim, deeper tint

    readonly property real r: width / 2
    readonly property real rimA: light ? 0.85 : 0.70

    function a(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha) }

    // separation halo: a thin dark (light wallpaper) or soft black (dark) outline
    Rectangle {
        anchors.fill: parent
        anchors.margins: -1.5
        radius: bar.r + 1.5
        color: "transparent"
        border.width: 1.5
        border.color: bar.light ? Qt.rgba(0, 0, 0, 0.45) : Qt.rgba(0, 0, 0, 0.30)
    }

    // body: tinted glass, clearer at the top, richer at the base
    Rectangle {
        anchors.fill: parent
        radius: bar.r
        gradient: Gradient {
            GradientStop { position: 0.0; color: bar.a(bar.tintHigh, bar.light ? 0.50 : 0.36) }
            GradientStop { position: 0.6; color: bar.a(Qt.tint(bar.tintHigh, bar.a(bar.tintLow, 0.5)), bar.light ? 0.52 : 0.40) }
            GradientStop { position: 1.0; color: bar.a(bar.tintLow, bar.light ? 0.70 : 0.62) }
        }
        border.width: 1.5
        border.color: bar.light ? bar.a(Qt.darker(bar.tintLow, 1.6), 0.85) : Qt.rgba(1, 1, 1, 0.80)
    }

    // lens: light bends into both edges, centre stays clear
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: bar.r - 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, bar.rimA * 0.55) }
            GradientStop { position: 0.2; color: Qt.rgba(1, 1, 1, 0.04) }
            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.0) }
            GradientStop { position: 0.8; color: bar.a(Qt.lighter(bar.tintHigh, 1.4), 0.06) }
            GradientStop { position: 1.0; color: bar.a(Qt.lighter(bar.tintHigh, 1.5), bar.rimA * 0.5) }
        }
    }

    // caustic: light gathering in the base of the glass
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1.5 }
        height: Math.min(parent.height - 3, bar.width * 3)
        radius: bar.r - 1.5
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: bar.a(Qt.lighter(bar.tintLow, 1.35), 0.75) }
        }
    }

    // top sheen: bright cap fading down the tube
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: 1 }
        height: Math.min(parent.height * 0.55, bar.width * 2.6)
        radius: bar.r - 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, bar.rimA) }
            GradientStop { position: 0.18; color: Qt.rgba(1, 1, 1, bar.rimA * 0.32) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
        }
    }

    // inner shadow line on the right edge gives the tube some depth
    Rectangle {
        x: bar.width - 2.5; width: 1.5
        y: bar.r; height: Math.max(0, bar.height - bar.r * 2)
        radius: 1
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, bar.light ? 0.10 : 0.18) }
            GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0) }
        }
    }

    // specular streak down the left side
    Rectangle {
        x: Math.max(2, bar.width * 0.2); width: Math.max(1.5, bar.width * 0.09)
        y: bar.r * 0.8; height: Math.max(0, Math.min(bar.height * 0.6, bar.height - bar.r * 1.6))
        radius: width / 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.75) }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
        }
    }
}
