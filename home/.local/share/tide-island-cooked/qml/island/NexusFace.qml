import QtQuick
import "../theme"

// [cooked] NEXUS inside the pill: orb · what it hears / is doing / says · level bars.
// Click to open the NEXUS panel.
Item {
    id: face

    property var link: null
    property bool shown: false
    property string fontFamily: ""
    property int pixelSize: 13

    readonly property string phase: link ? link.phase : "idle"
    readonly property real level: link ? Math.min(1, link.level * 2.2) : 0
    readonly property bool flowing: phase === "speaking" || phase === "reply"

    opacity: shown ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    // ── orb ─────────────────────────────────────────────────────────────
    Item {
        id: orbBox
        width: 18
        height: 18
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter

        Rectangle {
            id: halo
            anchors.centerIn: parent
            width: parent.width + 10
            height: width
            radius: width / 2
            color: Tk.alpha(Tk.accent, 0.22)
            scale: 0.7 + face.level * 0.6
            opacity: face.phase === "idle" ? 0 : 0.9
            Behavior on scale { NumberAnimation { duration: 90 } }
        }
        Rectangle {
            id: orb
            anchors.centerIn: parent
            width: 13
            height: 13
            radius: width / 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: face.phase === "approval" ? "#ffb340" : face.phase === "muted" ? "#ff6b7a" : Tk.accent }
                GradientStop { position: 1.0; color: face.phase === "approval" ? "#ff7a45" : face.phase === "muted" ? "#e0405a" : Tk.accent2 }
            }
            scale: 1 + face.level * 0.25
            Behavior on scale { NumberAnimation { duration: 90 } }

            // thinking: breathe
            // standalone animations: the "Animation on prop" form can keep ticking after
            // `running` turns false, which keeps the whole island redrawing every frame
            SequentialAnimation {
                running: face.shown && face.phase === "thinking"
                loops: Animation.Infinite
                onRunningChanged: if (!running) orb.opacity = 1
                NumberAnimation { target: orb; property: "opacity"; from: 1; to: 0.45; duration: 650; easing.type: Easing.InOutSine }
                NumberAnimation { target: orb; property: "opacity"; from: 0.45; to: 1; duration: 650; easing.type: Easing.InOutSine }
            }
        }
        // thinking: a small dot orbiting the orb
        Item {
            id: orbit
            anchors.fill: parent
            visible: face.phase === "thinking"
            RotationAnimation {
                target: orbit
                running: face.shown && face.phase === "thinking"
                from: 0; to: 360; duration: 1100; loops: Animation.Infinite
            }
            Rectangle {
                width: 4; height: 4; radius: 2
                color: Tk.accent3
                x: parent.width / 2 - 2
                y: -3
            }
        }
    }

    // ── text ────────────────────────────────────────────────────────────
    Item {
        id: textBox
        anchors.left: orbBox.right
        anchors.leftMargin: 10
        anchors.right: bars.left
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        height: line.implicitHeight
        clip: true

        Text {
            id: line
            // finished replies scroll; live text keeps the newest words in view
            readonly property bool overflow: implicitWidth > textBox.width + 1
            readonly property bool marquee: face.phase === "reply" && face.link && face.link.streaming === "" && overflow
            width: marquee ? implicitWidth : textBox.width
            text: face.link ? face.link.text.replace(/\s+/g, " ") : ""
            elide: marquee ? Text.ElideNone : Text.ElideLeft
            color: face.phase === "listening" && face.link && face.link.heard === "" ? Tk.textSecondary : Tk.textPrimary
            font.family: face.fontFamily
            font.pixelSize: face.pixelSize
            font.weight: Font.Medium
            maximumLineCount: 1

            onMarqueeChanged: { x = 0; if (marquee) scroller.restart(); else scroller.stop(); }
            onTextChanged: if (!marquee) x = 0

            SequentialAnimation {
                id: scroller
                loops: Animation.Infinite
                PauseAnimation { duration: 1400 }
                NumberAnimation {
                    target: line; property: "x"
                    from: 0; to: -(line.implicitWidth - textBox.width)
                    duration: Math.max(1500, (line.implicitWidth - textBox.width) * 28)
                    easing.type: Easing.InOutSine
                }
                PauseAnimation { duration: 1600 }
                NumberAnimation { target: line; property: "x"; to: 0; duration: 500; easing.type: Easing.OutCubic }
            }
        }
    }

    // ── level bars ──────────────────────────────────────────────────────
    Row {
        id: bars
        anchors.right: parent.right
        anchors.rightMargin: 15
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3
        property real tick: 0
        Timer {
            interval: 70
            running: face.shown && (face.phase === "listening" || face.phase === "speaking" || face.phase === "thinking")
            repeat: true
            onTriggered: bars.tick += 1
        }
        Repeater {
            model: 5
            Rectangle {
                required property int index
                readonly property real wobble: 0.5 + 0.5 * Math.sin(bars.tick * 0.55 + index * 1.3)
                readonly property real amount: face.phase === "thinking" ? 0.18 + 0.22 * wobble
                    : face.phase === "reply" ? 0.15
                    : Math.max(0.12, face.level * (0.55 + 0.45 * wobble))
                width: 3
                height: 4 + amount * 14
                radius: 1.5
                anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Tk.accent2 }
                    GradientStop { position: 1.0; color: Tk.accent }
                }
                Behavior on height { NumberAnimation { duration: 80 } }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: face.shown
        cursorShape: Qt.PointingHandCursor
        onClicked: if (face.link) face.link.openPanel()
    }
}
