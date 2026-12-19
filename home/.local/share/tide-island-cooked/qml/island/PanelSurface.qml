import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import "../theme"

// cooked: the backdrop every expanded face sits on.
// Deep vertical gradient, two slowly drifting colour glows, a glass highlight
// along the top edge and a hairline border, clipped to the island's rounded shape.
Item {
    id: surf

    property real radius: 28
    property bool active: false
    property real intensity: 1          // how strongly the colour glows show
    Behavior on intensity { NumberAnimation { duration: 420 } }
    property color accentA: Tk.accent
    property color accentB: "#bf5af2"

    property real level: active ? 1 : 0
    Behavior on level { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    opacity: level
    visible: level > 0.01

    property real drift: 0
    SequentialAnimation on drift {
        running: surf.visible
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 9000; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 9000; easing.type: Easing.InOutSine }
    }

    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    ClippingRectangle {
        anchors.fill: parent
        radius: surf.radius
        color: Tk.surfaceBottom

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Tk.surfaceTop }
                GradientStop { position: 0.55; color: Tk.surfaceMid }
                GradientStop { position: 1.0; color: Tk.surfaceBottom }
            }
        }

        // Shapes don't repaint when only their gradient colours change, so the glows
        // are rebuilt whenever the accent colours do (the Repeater's model is the key).
        Repeater {
            model: [String(surf.accentA) + String(surf.accentB)]
            delegate: Item {
                width: surf.width
                height: surf.height
                opacity: Math.min(1, surf.intensity / 1.7)

                // glow A, top-left
                Shape {
                    id: blobA
                    readonly property real r: Math.max(220, Math.max(surf.width, surf.height) * 0.62)
                    width: r * 2
                    height: r * 2
                    x: -r + surf.width * (0.08 + 0.14 * surf.drift)
                    y: -r + surf.height * (0.02 + 0.08 * surf.drift)
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: RadialGradient {
                            centerX: blobA.r; centerY: blobA.r; centerRadius: blobA.r
                            focalX: blobA.r; focalY: blobA.r
                            GradientStop { position: 0.0; color: surf.tint(surf.accentA, 0.30 * 1.7) }
                            GradientStop { position: 0.45; color: surf.tint(surf.accentA, 0.10 * 1.7) }
                            GradientStop { position: 1.0; color: surf.tint(surf.accentA, 0.0) }
                        }
                        PathRectangle { x: 0; y: 0; width: blobA.width; height: blobA.height }
                    }
                }

                // glow B, bottom-right
                Shape {
                    id: blobB
                    readonly property real r: Math.max(200, Math.max(surf.width, surf.height) * 0.55)
                    width: r * 2
                    height: r * 2
                    x: -r + surf.width * (0.92 - 0.12 * surf.drift)
                    y: -r + surf.height * (1.0 - 0.1 * (1 - surf.drift))
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillGradient: RadialGradient {
                            centerX: blobB.r; centerY: blobB.r; centerRadius: blobB.r
                            focalX: blobB.r; focalY: blobB.r
                            GradientStop { position: 0.0; color: surf.tint(surf.accentB, 0.22 * 1.7) }
                            GradientStop { position: 0.5; color: surf.tint(surf.accentB, 0.07 * 1.7) }
                            GradientStop { position: 1.0; color: surf.tint(surf.accentB, 0.0) }
                        }
                        PathRectangle { x: 0; y: 0; width: blobB.width; height: blobB.height }
                    }
                }
            }
        }

        // glass highlight along the top edge
        Rectangle {
            x: surf.radius * 0.6
            y: 0
            width: parent.width - surf.radius * 1.2
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, Tk.highlightAlpha) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // hairline border
    Rectangle {
        anchors.fill: parent
        radius: surf.radius
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, Tk.rimAlpha)
    }
}
