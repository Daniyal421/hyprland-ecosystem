// wallwidget: liquid-glass audio bars across the bottom of the wallpaper.
// Bottom layer (above the wallpaper, below windows), click-through, shown only
// when the monitor's workspace has no windows. Pure QML glass (no compositor
// plugin or blur): clear capsules with a lens rim, sheen and caustic, tinted
// live from the wallpaper (scripts/colors.py). Run: qs -p ~/.config/quickshell/wallwidget
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    readonly property string dir: Quickshell.shellDir
    readonly property int barCount: 64          // keep equal to bars= in cava.conf
    readonly property real heightFrac: 0.48     // share of the screen the bars may climb

    // ---- theme, re-read whenever the wallpaper changes ----
    property color low: "#0a84ff"
    property color high: "#bf5af2"
    property color glow: "#0a84ff"
    property bool lightWall: false
    property string wallpaper: ""
    Behavior on low { ColorAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
    Behavior on high { ColorAnimation { duration: 1200; easing.type: Easing.InOutQuad } }
    Behavior on glow { ColorAnimation { duration: 1200; easing.type: Easing.InOutQuad } }

    Process {
        id: wallQuery
        command: ["sh", "-c", "awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p && p !== root.wallpaper) {
                    root.wallpaper = p;
                    colorProc.running = false;
                    colorProc.running = true;
                }
            }
        }
    }
    Process {
        id: colorProc
        command: ["python3", root.dir + "/scripts/colors.py", root.wallpaper,
                  String(Quickshell.screens[0]?.width ?? 1920), String(Quickshell.screens[0]?.height ?? 1080)]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const c = JSON.parse(text);
                    root.low = c.low; root.high = c.high; root.glow = c.glow;
                    root.lightWall = c.mode === "light";
                } catch (e) { console.warn("wallwidget colours:", e, text); }
            }
        }
    }
    function checkWallpaper() { if (!wallQuery.running) wallQuery.running = true; }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.checkWallpaper() }
    // instant re-theme when the island's wallpaper picker applies a new one
    FileView {
        path: Quickshell.env("HOME") + "/.cache/tide-island-cooked/palette.json"
        watchChanges: true
        onFileChanged: { reload(); root.checkWallpaper(); }
    }

    // ---- audio (shared by every monitor) ----
    property var levels: new Array(barCount).fill(0)
    property int shownCount: 0

    Process {
        id: cava
        running: root.shownCount > 0
        command: ["cava", "-p", root.dir + "/cava.conf"]
        stdout: SplitParser {
            onRead: line => {
                const parts = line.split(";");
                const prev = root.levels;
                const out = new Array(root.barCount);
                for (let i = 0; i < root.barCount; i++) {
                    const v = (parseInt(parts[i]) || 0) / 1000;
                    out[i] = v > prev[i] ? v : prev[i] * 0.84 + v * 0.16;   // quick rise, soft fall
                }
                root.levels = out;
            }
        }
        onRunningChanged: if (!running) root.levels = new Array(root.barCount).fill(0)
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property var hmon: Hyprland.monitorFor(modelData)
            readonly property bool desktopClear: (hmon?.activeWorkspace?.toplevels?.values?.length ?? 0) === 0
            onDesktopClearChanged: root.shownCount += desktopClear ? 1 : -1
            Component.onCompleted: if (desktopClear) root.shownCount += 1
            Component.onDestruction: if (desktopClear) root.shownCount -= 1

            anchors { left: true; right: true; bottom: true }
            implicitHeight: Math.round(modelData.height * root.heightFrac)
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "wallwidget"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}           // fully click-through
            visible: desktopClear || fader.opacity > 0.01

            Item {
                id: fader
                anchors.fill: parent
                opacity: win.desktopClear ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }

                // faint wash of wallpaper colour pooling under the glass
                Rectangle {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: parent.height * 0.45
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 1; color: Qt.rgba(root.glow.r, root.glow.g, root.glow.b, 0.08) }
                    }
                }

                Row {
                    id: row
                    readonly property real gap: 10
                    readonly property real barW: (width - gap * (root.barCount - 1)) / root.barCount
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                              leftMargin: 14; rightMargin: 14; bottomMargin: 10 }
                    height: parent.height - 16
                    spacing: gap

                    Repeater {
                        model: root.barCount
                        GlassBar {
                            required property int index
                            width: row.barW
                            anchors.bottom: parent.bottom
                            height: Math.max(width, root.levels[index] * row.height)
                            tintLow: root.low
                            tintHigh: root.high
                            light: root.lightWall
                        }
                    }
                }
            }
        }
    }
}
