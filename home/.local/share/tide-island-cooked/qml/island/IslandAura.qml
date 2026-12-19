import QtQuick
import Qt5Compat.GraphicalEffects
import "../theme"

// cooked: a living edge around the island.
//   music playing  -> slowly spinning colour ring, glow breathes with the beat
//   notification   -> blue flash          plugged in -> green flash
//   battery <= 15% -> slow red pulse       hover      -> faint white rim
Item {
    id: aura

    property Item capsule: null
    property bool active: true
    property bool compact: true          // small pill vs. an expanded face
    property color panelColor: Tk.accent // glow colour for expanded faces
    property bool hovered: false
    property bool musicPlaying: false
    property bool idleOrbit: false   // faint comet circling the idle pill
    property var cavaLevels: []
    property int batteryCapacity: 100
    property bool charging: false
    property string islandState: "normal"
    property bool emergency: false

    readonly property bool lowBattery: batteryCapacity > 0 && batteryCapacity <= 15 && !charging
    readonly property real radius: capsule ? capsule.radius : 20
    readonly property real ringWidth: 1.6

    readonly property real energy: {
        const lv = cavaLevels;
        if (!lv || !lv.length) return 0;
        let sum = 0;
        for (let i = 0; i < lv.length; i++) {
            const v = Number(lv[i]);
            sum += isFinite(v) ? Math.max(0, Math.min(1, v)) : 0;
        }
        return sum / lv.length;
    }

    property real flash: 0
    property color flashColor: Tk.accent
    property real breath: 0.5
    property real spin: 0
    property real smoothEnergy: 0
    Behavior on smoothEnergy { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }
    onEnergyChanged: smoothEnergy = musicPlaying ? energy : 0

    readonly property real musicStrength: musicPlaying && compact && flash < 0.05 ? 1 : 0
    property real musicMix: musicStrength
    Behavior on musicMix { NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }

    readonly property color solidColor: flash > 0.01 ? flashColor
        : lowBattery ? "#ff3b30"
        : "#ffffff"
    readonly property real solidStrength: flash > 0.01 ? flash
        : lowBattery ? 0.35 + 0.6 * breath
        : (hovered && compact && !musicPlaying ? 0.28 : 0)
    readonly property color glowColor: flash > 0.01 ? flashColor
        : lowBattery ? "#ff3b30"
        : !compact ? (Tk.lightBackdrop ? "#000000" : panelColor)
        : musicPlaying ? Tk.accent2
        : hovered ? "#ffffff"
        : Tk.haloColor
    readonly property real glowStrength: flash > 0.01 ? 0.85 * flash
        : lowBattery ? 0.25 + 0.4 * breath
        : !compact ? 0.5
        : musicPlaying ? 0.3 + 0.65 * smoothEnergy
        : hovered ? 0.3
        : Tk.haloStrength

    function pulse(color) {
        flashColor = color;
        flashAnim.restart();
    }

    onIslandStateChanged: if (islandState === "notification") pulse(emergency ? "#ff3b30" : Tk.accent)
    onChargingChanged: if (charging) pulse("#34c759")
    onEmergencyChanged: if (emergency) pulse("#ff3b30")

    x: capsule ? capsule.x : 0
    y: capsule ? capsule.y : 0
    width: capsule ? capsule.width : 0
    height: capsule ? capsule.height : 0
    scale: capsule ? capsule.scale : 1
    transformOrigin: Item.Top
    opacity: active && capsule ? capsule.opacity : 0
    Behavior on opacity { NumberAnimation { duration: 220 } }
    visible: opacity > 0.01

    SequentialAnimation {
        id: flashAnim
        NumberAnimation { target: aura; property: "flash"; to: 1; duration: 140; easing.type: Easing.OutQuad }
        PauseAnimation { duration: 900 }
        NumberAnimation { target: aura; property: "flash"; to: 0; duration: 900; easing.type: Easing.InOutQuad }
    }

    SequentialAnimation on breath {
        running: aura.lowBattery && aura.visible
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 1300; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 1300; easing.type: Easing.InOutSine }
    }

    NumberAnimation on spin {
        running: aura.musicMix > 0.01 && aura.visible
        from: 0; to: 360
        duration: 5200
        loops: Animation.Infinite
    }

    // soft halo
    RectangularGlow {
        anchors.fill: parent
        glowRadius: aura.compact ? 10 : 12
        spread: 0.12
        cornerRadius: aura.radius + glowRadius
        color: aura.glowColor
        Behavior on color { ColorAnimation { duration: 400 } }
        opacity: Math.min(1, aura.glowStrength)
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 160 } }
    }

    // idle comet: a faint streak of light orbiting the rim
    property real orbit: 0
    NumberAnimation on orbit {
        running: aura.idleOrbit && aura.compact && aura.visible
        from: 0; to: 360
        duration: 7000
        loops: Animation.Infinite
    }
    Item {
        id: comet
        anchors.fill: parent
        anchors.margins: -aura.ringWidth
        opacity: (aura.idleOrbit && aura.compact && aura.flash < 0.05 && !aura.lowBattery) ? 0.85 : 0
        Behavior on opacity { NumberAnimation { duration: 500 } }
        visible: opacity > 0.01
        layer.enabled: visible
        layer.effect: OpacityMask { maskSource: ringMask }

        Repeater {
            model: [String(Tk.accent3)]   // rebuild when colours change (gradients don't repaint by themselves)
            delegate: Item {
                anchors.fill: parent
                ConicalGradient {
                    anchors.fill: parent
                    angle: aura.orbit
                    gradient: Gradient {
                        GradientStop { position: 0.00; color: "#00ffffff" }
                        GradientStop { position: 0.70; color: "#00ffffff" }
                        GradientStop { position: 0.88; color: Tk.alpha(Tk.accent3, 0.25) }
                        GradientStop { position: 0.97; color: Tk.alpha(Qt.lighter(Tk.accent3, 1.5), 0.9) }
                        GradientStop { position: 1.00; color: "#00ffffff" }
                    }
                }
            }
        }
    }

    // spinning colour ring (music)
    Item {
        id: ring
        anchors.fill: parent
        anchors.margins: -aura.ringWidth
        opacity: aura.musicMix * (0.75 + 0.25 * aura.smoothEnergy)
        visible: opacity > 0.01
        layer.enabled: visible
        layer.effect: OpacityMask { maskSource: ringMask }

        Repeater {
            model: [String(Tk.accent) + String(Tk.accent2) + String(Tk.accent3)]   // rebuild when colours change (gradients don't repaint by themselves)
            delegate: Item {
                anchors.fill: parent
                ConicalGradient {
                    anchors.fill: parent
                    angle: aura.spin
                    gradient: Gradient {
                        GradientStop { position: 0.00; color: Tk.accent }
                        GradientStop { position: 0.25; color: Tk.accent2 }
                        GradientStop { position: 0.50; color: Tk.accent3 }
                        GradientStop { position: 0.75; color: Qt.lighter(Tk.accent2, 1.25) }
                        GradientStop { position: 1.00; color: Tk.accent }
                    }
                }
            }
        }
    }

    Rectangle {
        id: ringMask
        width: ring.width
        height: ring.height
        radius: aura.radius + aura.ringWidth
        visible: false
        layer.enabled: true
    }

    // solid rim (flash / low battery / hover)
    Rectangle {
        anchors.fill: parent
        anchors.margins: -aura.ringWidth
        radius: aura.radius + aura.ringWidth
        color: "transparent"
        border.width: aura.ringWidth
        border.color: aura.solidColor
        opacity: Math.min(1, aura.solidStrength)
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 180 } }
    }
}
