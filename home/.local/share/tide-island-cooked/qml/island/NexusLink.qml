import QtQuick
import Quickshell
import Quickshell.Io

// [cooked] Live link to the NEXUS assistant (its private socket, same one the NEXUS
// panel uses). Says hello as "island" so NEXUS hides its own corner capsule while
// the island shows it. Read-only apart from "open the panel".
Item {
    id: link
    visible: false

    readonly property string socketPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/nexus/shell.sock"
    property bool online: false
    property bool enabled: true            // NEXUS's ui.island setting
    property string state: "idle"
    property string voiceMode: "off"
    property real micLevel: 0
    property real ttsLevel: 0
    property real lastLevelAt: 0
    property string heard: ""
    property string request: ""
    property string streaming: ""
    property string reply: ""
    property string step: ""
    property bool active: false
    property bool lingering: false
    property var timers: []                // running timers, soonest first ({label, ends_at ms})
    property bool micMuted: false          // the system microphone is muted
    property real now: Date.now()
    readonly property var nextTimer: timers.length > 0 ? timers[0] : null
    readonly property real timerLeft: nextTimer ? Math.max(0, (nextTimer.ends_at - now) / 1000) : 0
    readonly property bool timerFinal: nextTimer !== null && timerLeft <= 60   // the last minute shows on the island
    readonly property bool muteAlert: micMuted && voiceMode !== "off"

    readonly property bool listening: online && (state === "listening" || voiceMode === "listen")
    readonly property bool speaking: online && state === "speaking"
    readonly property bool working: online && (active || ["processing", "thinking", "executing", "awaiting_approval"].indexOf(state) >= 0)
    readonly property bool needsApproval: online && state === "awaiting_approval"
    readonly property bool showing: online && enabled && (listening || working || speaking || lingering || timerFinal || muteAlert)
    readonly property string phase: !showing ? "idle"
        : needsApproval ? "approval"
        : listening ? "listening"
        : speaking ? "speaking"
        : working ? "thinking"
        : lingering ? "reply"
        : timerFinal ? "timer"
        : muteAlert ? "muted"
        : "reply"
    readonly property real level: listening ? micLevel : (speaking ? ttsLevel : 0)
    readonly property string text: {
        switch (phase) {
        case "listening": return heard !== "" ? heard : "Listening…";
        case "approval": return "Needs your OK";
        case "thinking":
            if (step !== "") return step + "…";
            // what you said, unless it's long or pasted text (SUPER+X)
            return request !== "" && request.length < 90 && request.indexOf("\n") < 0 ? request : "Thinking…";
        case "timer": {
            const s = Math.ceil(timerLeft);
            return "\u23f1 " + (nextTimer.label || "Timer") + "  " + Math.floor(s / 60) + ":" + ("0" + (s % 60)).slice(-2);
        }
        case "muted": return "Mic is muted, I can't hear you";
        case "speaking":
        case "reply": return streaming !== "" ? streaming : (reply !== "" ? reply : "…");
        }
        return "";
    }

    function send(obj) {
        if (!online) return;
        sock.write(JSON.stringify(obj) + "\n");
        sock.flush();
    }
    function openPanel() { send({ cmd: "panel", open: true }); }

    function linger(ms) {
        lingering = true;
        lingerTimer.interval = ms;
        lingerTimer.restart();
    }

    function handle(m) {
        switch (m.t) {
        case "hello":
            enabled = m.islandEnabled !== false;
            state = m.state || "idle";
            voiceMode = m.voice || "off";
            timers = m.timers || [];
            micMuted = m.micMuted === true;
            break;
        case "timers":
            timers = m.items || [];
            now = Date.now();
            break;
        case "mic":
            micMuted = m.muted === true;
            break;
        case "state":
            state = m.state || "idle";
            if (state === "idle" && active && streaming === "" && reply !== "") active = false;
            break;
        case "voice":
            voiceMode = m.mode || "off";
            break;
        case "level":
            micLevel = m.mic || 0;
            ttsLevel = m.tts || 0;
            lastLevelAt = Date.now();
            break;
        case "wake":
            heard = "";
            reply = "";
            streaming = "";
            break;
        case "heard":
            heard = m.text || "";
            break;
        case "user":
            request = m.text || "";
            heard = "";
            streaming = "";
            reply = "";
            step = "";
            active = true;
            lingering = false;
            break;
        case "chunk":
            streaming += m.text || "";
            break;
        case "retract":
            streaming = "";
            break;
        case "tool":
            step = m.phase === "started" ? (m.summary || "") : "";
            break;
        case "reply":
            reply = m.text || streaming;
            streaming = "";
            active = false;
            step = "";
            if (reply !== "") linger(Math.min(16000, 5000 + reply.length * 45));
            break;
        case "proactive":
            request = "";
            streaming = "";
            reply = m.text || "";
            if (reply !== "") linger(Math.min(20000, 7000 + reply.length * 50));
            break;
        case "cleared":
            request = ""; reply = ""; streaming = ""; heard = ""; lingering = false;
            break;
        }
    }

    Socket {
        id: sock
        path: link.socketPath
        connected: true
        onConnectionStateChanged: {
            link.online = connected;
            if (connected) {
                link.send({ cmd: "island" });
            } else {
                link.state = "idle";
                link.active = false;
                link.lingering = false;
                link.micLevel = 0;
                link.ttsLevel = 0;
            }
        }
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                let m;
                try { m = JSON.parse(data); } catch (e) { return; }
                link.handle(m);
            }
        }
    }

    // NEXUS not running yet, or restarted: keep trying quietly
    Timer {
        interval: 3000
        running: !sock.connected
        repeat: true
        onTriggered: { sock.connected = false; sock.connected = true; }
    }
    // timer countdown: 1 Hz, only while a timer runs
    Timer {
        interval: 1000
        running: link.timers.length > 0
        repeat: true
        onTriggered: link.now = Date.now()
    }
    Timer {
        id: lingerTimer
        onTriggered: link.lingering = false
    }
    // levels decay when the daemon stops streaming them (it skips silence)
    Timer {
        interval: 120
        running: link.micLevel > 0 || link.ttsLevel > 0
        repeat: true
        onTriggered: {
            if (Date.now() - link.lastLevelAt < 150) return;
            link.micLevel *= 0.6;
            link.ttsLevel *= 0.6;
            if (link.micLevel < 0.01) link.micLevel = 0;
            if (link.ttsLevel < 0.01) link.ttsLevel = 0;
        }
    }
}
