
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: root

    anchors {
        bottom: true
        left: true
        right: true
    }

    implicitHeight: 175
    color: "transparent"
    visible: true
    exclusiveZone: -1

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Keep the overlay click-through.
    mask: Region {
        item: clickThrough
    }

    Item {
        id: clickThrough
        width: 0
        height: 0
        visible: false
    }

    property bool active: false
    property string assistantState: "idle"
    property real audioLevel: 0.0
    property real phase: 0.0

    property color accent: "#77CFFF"
    property color secondary: "#A28AFF"

    function setState(value) {
        if (
            value !== "idle" &&
            value !== "listening" &&
            value !== "thinking" &&
            value !== "executing" &&
            value !== "speaking"
        )
            return

        assistantState = value

        if (value === "thinking") {
            accent = "#AA94FF"
            secondary = "#6D79FF"
        } else if (value === "executing") {
            accent = "#FFD0A0"
            secondary = "#FF91C7"
        } else if (value === "speaking") {
            accent = "#80FFE1"
            secondary = "#8B9DFF"
        } else {
            accent = "#77CFFF"
            secondary = "#B18BFF"
        }

        active = value !== "idle"
    }

    function handleMessage(message) {
        let packet

        try {
            packet = JSON.parse(message)
        } catch (error) {
            console.warn("Invalid NEXUS UI message")
            return
        }

        if (packet.type === "wake") {
            setState("listening")
        } else if (packet.type === "sleep") {
            setState("idle")
            audioLevel = 0.0
        } else if (packet.type === "state") {
            setState(packet.state)
        } else if (packet.type === "level") {
            audioLevel = Math.max(
                0.0,
                Math.min(1.0, Number(packet.value) || 0.0)
            )
        }
    }

    Behavior on accent {
        ColorAnimation {
            duration: 500
            easing.type: Easing.OutCubic
        }
    }

    Behavior on secondary {
        ColorAnimation {
            duration: 650
            easing.type: Easing.OutCubic
        }
    }

    Behavior on audioLevel {
        NumberAnimation {
            duration: 75
            easing.type: Easing.OutQuad
        }
    }

    SocketServer {
        path: "/run/user/1000/nexus-ui.sock"
        active: true

        handler: Socket {
            parser: SplitParser {
                splitMarker: "\n"
                onRead: message => root.handleMessage(message)
            }
        }
    }

    Item {
        id: orb

        width: 142
        height: 142

        anchors.horizontalCenter: parent.horizontalCenter

        y: root.active ? 5 : 190
        opacity: root.active ? 1.0 : 0.0
        scale: root.active ? 1.0 : 0.68

        Behavior on y {
            NumberAnimation {
                duration: root.active ? 420 : 320
                easing.type: Easing.OutCubic
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 230
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 420
                easing.type: Easing.OutCubic
            }
        }

        // Soft bloom behind the orb.
        Rectangle {
            id: bloom

            anchors.centerIn: parent

            width: 78 + root.audioLevel * 30
            height: width
            radius: width / 2

            opacity: 0.14 + root.audioLevel * 0.13
            color: root.accent

            Behavior on width {
                NumberAnimation { duration: 100 }
            }

            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

        // The single glass-like outer silhouette.
        Rectangle {
            id: shell

            anchors.centerIn: parent

            width: 88 + root.audioLevel * 12
            height: width
            radius: width / 2

            color: "#101A35"
            border.width: 1.2
            border.color: "#A8E5FF"

            opacity: 0.97

            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: "#C7F4FF"
                }
                GradientStop {
                    position: 0.22
                    color: root.accent
                }
                GradientStop {
                    position: 0.58
                    color: "#7775ED"
                }
                GradientStop {
                    position: 1.0
                    color: "#25204D"
                }
            }

            Behavior on width {
                NumberAnimation { duration: 90 }
            }

            // Fine highlight along the upper edge.
            Rectangle {
                anchors {
                    top: parent.top
                    horizontalCenter: parent.horizontalCenter
                    topMargin: 2
                }

                width: parent.width * 0.52
                height: 2
                radius: 2

                color: "#FFFFFF"
                opacity: 0.75
            }
        }

        // A flowing cyan lobe inside the glass.
        Item {
            id: cyanLayer

            anchors.centerIn: parent
            width: 84
            height: 84

            RotationAnimation on rotation {
                from: 0
                to: 360
                duration: 8500
                loops: Animation.Infinite
            }

            Rectangle {
                width: 49 + root.audioLevel * 10
                height: 65 + root.audioLevel * 12

                radius: width / 2

                x: 8
                y: 7

                rotation: 32 + Math.sin(root.phase) * 8

                opacity: 0.67

                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: "#C2FFFF"
                    }
                    GradientStop {
                        position: 0.42
                        color: "#44DFFF"
                    }
                    GradientStop {
                        position: 1.0
                        color: "#6E83FF"
                    }
                }

                Behavior on width {
                    NumberAnimation { duration: 100 }
                }

                Behavior on height {
                    NumberAnimation { duration: 100 }
                }
            }
        }

        // Violet/pink light gives the orb its fluid depth.
        Item {
            id: violetLayer

            anchors.centerIn: parent
            width: 84
            height: 84

            RotationAnimation on rotation {
                from: 360
                to: 0
                duration: 6500
                loops: Animation.Infinite
            }

            Rectangle {
                width: 48 + root.audioLevel * 8
                height: 62 + root.audioLevel * 10

                radius: width / 2

                x: 27
                y: 12

                rotation: -30 - Math.sin(root.phase * 0.8) * 10

                opacity: 0.55

                gradient: Gradient {
                    GradientStop {
                        position: 0.0
                        color: "#FFFFFF"
                    }
                    GradientStop {
                        position: 0.3
                        color: "#F1B8FF"
                    }
                    GradientStop {
                        position: 0.7
                        color: "#A18BFF"
                    }
                    GradientStop {
                        position: 1.0
                        color: "#6879FF"
                    }
                }

                Behavior on width {
                    NumberAnimation { duration: 100 }
                }

                Behavior on height {
                    NumberAnimation { duration: 100 }
                }
            }
        }

        // Small luminous centre, deliberately understated.
        Rectangle {
            anchors.centerIn: parent

            width: 24 + root.audioLevel * 5
            height: width
            radius: width / 2

            opacity: 0.84

            gradient: Gradient {
                GradientStop {
                    position: 0.0
                    color: "#FFFFFF"
                }
                GradientStop {
                    position: 0.45
                    color: "#E8F8FF"
                }
                GradientStop {
                    position: 1.0
                    color: root.accent
                }
            }

            Behavior on width {
                NumberAnimation { duration: 90 }
            }
        }
    }

    // Gentle breathing and organic movement.
    Timer {
        interval: 16
        repeat: true
        running: root.active

        onTriggered: {
            root.phase += 0.035
        }
    }

    Process {
        id: nexusRuntime

        command: [
            "@HOME@/NEXUS/.venv/bin/python",
            "-m",
            "nexus.voice.command_listener"
        ]

        workingDirectory: "@HOME@/NEXUS"
        running: true
    }
}
