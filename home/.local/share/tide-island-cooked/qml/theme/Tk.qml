pragma Singleton
import QtQuick
import IslandBackend
import Quickshell
import Quickshell.Io

// cooked: theme layer over tide-island's built-in StyleTokens.
// Anything not overridden here falls through to the original value.
QtObject {
    id: tk

    // ── live palette, sampled from the current wallpaper ──
    // ── adaptive palette: scripts/palette.py studies the wallpaper strip behind the
    //    island and returns accents that contrast with it, plus a dark/light mode ──
    readonly property string _script: Qt.resolvedUrl("../../scripts/palette.py").toString().replace("file://", "")
    property var info: ({ accent: "#0a84ff", accent2: "#bf5af2", accent3: "#64d2ff",
                          backdrop: "#000000", luma: 0, mode: "dark", path: "" })
    property var _probe: Process {
        // $2 = a path handed over by the picker (exact), else ask awww, else tide's config
        command: ["sh", "-c", "p=\"$2\"; [ -z \"$p\" ] && p=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1); "
            + "[ -z \"$p\" ] && p=\"$1\"; exec python3 -I \"$0\" \"$p\"", tk._script, UserConfig.wallpaperPath || "", tk._picked]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text);
                    if (v && v.accent && (v.accent !== tk.info.accent || v.accent2 !== tk.info.accent2
                            || v.accent3 !== tk.info.accent3 || v.mode !== tk.info.mode)) {
                        tk.info = v;
                        console.info("[cooked] palette ->", v.accent, v.accent2, v.accent3, v.mode, v.path);
                    }
                } catch (e) {}
                tk._picked = "";
            }
        }
    }
    property var _poll: Timer { interval: 10000; running: true; repeat: true; onTriggered: tk._probe.running = true }
    property var _afterPick: Timer { interval: 300; onTriggered: { if (tk._probe.running) restart(); else tk._probe.running = true; } }
    // called by the wallpaper picker as soon as a wallpaper is applied
    property string _picked: ""
    function refresh(path) {
        _picked = path || "";
        if (_probe.running) _afterPick.restart();
        else _probe.running = true;
    }
    property var _watch: Connections {
        target: UserConfig
        function onWallpaperPathChanged() { tk._afterPick.restart(); }
    }
    readonly property string wallpaperPath: info.path || ""

    readonly property color accent: info.accent
    readonly property color accent2: info.accent2
    readonly property color accent3: info.accent3
    readonly property color backdrop: info.backdrop
    readonly property bool lightBackdrop: info.mode === "light"

    // surface tuned to stand out from whatever is behind it
    readonly property color surfaceTop: lightBackdrop ? "#1d1d23" : "#111116"
    readonly property color surfaceMid: lightBackdrop ? "#121216" : "#08080b"
    readonly property color surfaceBottom: lightBackdrop ? "#0b0b0e" : "#030304"
    readonly property real rimAlpha: lightBackdrop ? 0.14 : 0.30
    readonly property real highlightAlpha: lightBackdrop ? 0.35 : 0.65
    readonly property real compactIntensity: lightBackdrop ? 1.3 : 1.1
    // halo around the resting pill: coloured glow on dark walls, soft shadow on light ones
    readonly property color haloColor: lightBackdrop ? "#000000" : accent
    readonly property real haloStrength: lightBackdrop ? 0.5 : 0.32
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    readonly property color transparent: StyleTokens.transparent
    readonly property color black: StyleTokens.black
    readonly property color white: StyleTokens.white
    readonly property color panel: "#0b0b0f"
    readonly property color module: "#17ffffff"
    readonly property color moduleHover: "#24ffffff"
    readonly property color track: "#26ffffff"
    readonly property color cardFillActive: "#22ffffff"
    readonly property color cardFillHover: "#1effffff"
    readonly property color connectivityCard: "#20ffffff"
    readonly property color connectivityCardHover: "#2cffffff"
    readonly property color prompt: "#1effffff"
    readonly property color input: "#12ffffff"
    readonly property color inputBorder: "#2effffff"
    readonly property color secondaryButton: "#30ffffff"
    readonly property color textPrimary: StyleTokens.textPrimary
    readonly property color textPrimaryBright: StyleTokens.textPrimaryBright
    readonly property color textSecondary: StyleTokens.textSecondary
    readonly property color textMuted: StyleTokens.textMuted
    readonly property color textSoft: StyleTokens.textSoft
    readonly property color textTertiary: StyleTokens.textTertiary
    readonly property color textDisabled: StyleTokens.textDisabled
    readonly property color textSubtle: StyleTokens.textSubtle
    readonly property color textDim: StyleTokens.textDim
    readonly property color accentPressed: Qt.darker(tk.accent, 1.3)
    readonly property color accentSoft: Qt.lighter(tk.accent, 1.3)
    readonly property color success: StyleTokens.success
    readonly property color warning: StyleTokens.warning
    readonly property color danger: StyleTokens.danger
    readonly property color error: StyleTokens.error
    readonly property color disabledControl: StyleTokens.disabledControl
    readonly property color switchOff: "#3affffff"
    readonly property color buttonFill: StyleTokens.buttonFill
    readonly property color buttonFillHover: StyleTokens.buttonFillHover
    readonly property color buttonFillPressed: StyleTokens.buttonFillPressed
    readonly property color overviewCard: "#e6101015"
    readonly property color overviewBorder: "#29ffffff"
    readonly property color overviewInnerBorder: StyleTokens.overviewInnerBorder
    readonly property color workspaceCell: StyleTokens.workspaceCell
    readonly property color workspaceCellHover: StyleTokens.workspaceCellHover
    readonly property color workspaceCellBorder: StyleTokens.workspaceCellBorder
    readonly property color workspaceCellBorderHover: tk.alpha(tk.accent2, 0.6)
    readonly property color workspaceOverlay: StyleTokens.workspaceOverlay
    readonly property color workspaceOverlayHover: StyleTokens.workspaceOverlayHover
    readonly property color workspaceActiveBorder: tk.accent
    readonly property color clearBlack: StyleTokens.clearBlack
    readonly property int radiusPanel: StyleTokens.radiusPanel
    readonly property int radiusModule: StyleTokens.radiusModule
    readonly property int radiusPrompt: StyleTokens.radiusPrompt
    readonly property int radiusButton: StyleTokens.radiusButton
    readonly property int durationFast: StyleTokens.durationFast
    readonly property int durationControl: StyleTokens.durationControl
    readonly property int durationQuick: StyleTokens.durationQuick
    readonly property int durationStandard: StyleTokens.durationStandard

    // extras used by the cooked surfaces
    readonly property color hairline: "#1fffffff"
    readonly property color highlight: "#38ffffff"
}
