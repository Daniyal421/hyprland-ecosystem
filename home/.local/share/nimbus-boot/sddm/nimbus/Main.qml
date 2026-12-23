// Nimbus — SDDM greeter matching hyprlock / tide-island.
// Dark glass, JetBrainsMono Nerd Font, accents taken from the wallpaper (theme.conf).
import QtQuick

Item {
    id: root
    width: 1920
    height: 1080

    // ── tokens ───────────────────────────────────────────────────────────
    readonly property string fontFamily: config.font || "JetBrainsMono Nerd Font"
    readonly property color textCol: "#f5f5f7"
    readonly property color subtle: Qt.rgba(0.96, 0.96, 0.97, 0.62)
    readonly property color faint: Qt.rgba(0.96, 0.96, 0.97, 0.38)
    readonly property color pillCol: Qt.rgba(28 / 255, 28 / 255, 30 / 255, 0.55)
    readonly property color rimCol: Qt.rgba(0.96, 0.96, 0.97, 0.14)
    readonly property color accent: config.accent || "#d864b0"
    readonly property color accent2: config.accent2 || "#c274dc"
    readonly property color accent3: config.accent3 || "#8585e0"
    readonly property color red: "#ff3b30"
    readonly property color yellow: "#ffcc00"
    readonly property real s: Math.min(width / 1920, height / 1080)   // scale for other resolutions

    function glyph(cp) { return String.fromCodePoint(cp) }

    // ── state ────────────────────────────────────────────────────────────
    property int userIndex: Math.max(0, userModel.lastIndex)
    property int sessionIndex: Math.max(0, sessionModel.lastIndex)
    property bool busy: false
    property bool failed: false
    property int attempts: 0
    property bool entered: false
    property date now: new Date()

    readonly property string userName: userRep.count > userIndex && userRep.itemAt(userIndex) ? userRep.itemAt(userIndex).uname : (userModel.lastUser || "")
    readonly property string userLabel: userRep.count > userIndex && userRep.itemAt(userIndex) ? userRep.itemAt(userIndex).ulabel : userName
    readonly property string sessionName: sesRep.count > sessionIndex && sesRep.itemAt(sessionIndex) ? sesRep.itemAt(sessionIndex).sname : "Session"

    // hidden model readers
    Repeater { id: userRep; model: userModel
        delegate: Item { property string uname: model.name; property string ulabel: model.realName || model.name; property string uicon: model.icon || "" } }
    Repeater { id: sesRep; model: sessionModel
        delegate: Item { property string sname: model.name } }

    Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.now = new Date() }
    Component.onCompleted: { pw.forceActiveFocus(); entered = true }

    function doLogin() {
        if (busy || userName === "") return
        busy = true; failed = false
        sddm.login(userName, pw.text, sessionIndex)
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            busy = false; failed = true; attempts++
            pw.text = ""; shake.restart(); pw.forceActiveFocus()
        }
        function onLoginSucceeded() { busy = false; outro.start() }
    }

    // ── background: sharp wallpaper fades into the blurred/dimmed one ────
    Rectangle { anchors.fill: parent; color: "#0e0e14" }
    Image {
        id: bgSharp
        anchors.fill: parent
        source: config.background || "background.png"
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        smooth: true
    }
    Image {
        id: bgBlur
        anchors.fill: parent
        source: config.backgroundBlur || "background-blur.png"
        fillMode: Image.PreserveAspectCrop
        opacity: root.entered ? 1 : 0
        smooth: true
        Behavior on opacity { NumberAnimation { duration: 1400; easing.type: Easing.OutCubic } }
    }
    // faint accent haze at the bottom, like the island's halo
    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: parent.height * 0.45
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.10) }
        }
    }

    Item {
        id: content
        anchors.fill: parent
        opacity: root.entered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }

        // ── date + clock (hyprlock positions) ───────────────────────────
        Text {
            id: dateText
            anchors.horizontalCenter: parent.horizontalCenter
            y: (root.entered ? 150 : 120) * root.s
            Behavior on y { NumberAnimation { duration: 1100; easing.type: Easing.OutQuint } }
            text: Qt.formatDate(root.now, config.dateFormat || "dddd, d MMMM")
            color: root.subtle
            font { family: root.fontFamily; pixelSize: 27 * root.s }
        }
        Text {
            id: clock
            anchors.horizontalCenter: parent.horizontalCenter
            y: dateText.y + 22 * root.s
            text: Qt.formatTime(root.now, config.clockFormat || "HH:mm")
            color: root.textCol
            font { family: root.fontFamily; pixelSize: 157 * root.s; weight: Font.ExtraBold }
            style: Text.Raised; styleColor: Qt.rgba(0, 0, 0, 0.18)
        }
        Text {
            id: subLine
            anchors.horizontalCenter: parent.horizontalCenter
            y: clock.y + clock.height + 4 * root.s
            text: root.glyph(0xF303) + "  " + (config.subtitle || "welcome back")
            color: root.subtle
            font { family: root.fontFamily; pixelSize: 17 * root.s }
        }

        // ── greeting + user ─────────────────────────────────────────────
        Row {
            id: greetRow
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: pillWrap.top
            anchors.bottomMargin: 26 * root.s
            spacing: 0
            Text {
                text: {
                    var h = root.now.getHours()
                    return (h < 5 ? "Go to sleep, " : h < 12 ? "Good morning, " : h < 18 ? "Good afternoon, " : "Good evening, ")
                }
                color: root.faint
                font { family: root.fontFamily; pixelSize: 19 * root.s }
            }
            Text {
                id: nameText
                text: root.userLabel
                color: userMouse.containsMouse && userModel.count > 1 ? root.textCol : root.subtle
                font { family: root.fontFamily; pixelSize: 19 * root.s; weight: Font.DemiBold }
                Behavior on color { ColorAnimation { duration: 160 } }
                MouseArea {
                    id: userMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: userModel.count > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: if (userModel.count > 1) { root.userIndex = (root.userIndex + 1) % userModel.count; pw.text = ""; pw.forceActiveFocus() }
                }
            }
            Text {
                visible: userModel.count > 1
                text: "  " + root.glyph(0xF0019)
                color: root.faint
                font { family: root.fontFamily; pixelSize: 15 * root.s }
                anchors.verticalCenter: parent.verticalCenter
            }
        }

        // ── password pill ───────────────────────────────────────────────
        Item {
            id: pillWrap
            width: 380 * root.s
            height: 56 * root.s
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: (root.entered ? 112 : 70) * root.s
            Behavior on anchors.bottomMargin { NumberAnimation { duration: 1100; easing.type: Easing.OutQuint } }
            transform: Translate { id: shakeX }

            SequentialAnimation {
                id: shake
                loops: 1
                NumberAnimation { target: shakeX; property: "x"; to: -14; duration: 50 }
                NumberAnimation { target: shakeX; property: "x"; to: 12; duration: 70 }
                NumberAnimation { target: shakeX; property: "x"; to: -8; duration: 70 }
                NumberAnimation { target: shakeX; property: "x"; to: 5; duration: 70 }
                NumberAnimation { target: shakeX; property: "x"; to: 0; duration: 60 }
            }

            // soft accent glow under the pill when focused
            Rectangle {
                anchors.centerIn: parent
                width: parent.width + 30 * root.s
                height: parent.height + 22 * root.s
                radius: height / 2
                color: root.failed ? root.red : root.accent
                opacity: pw.activeFocus ? (root.busy ? 0.20 : 0.10) : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Behavior on color { ColorAnimation { duration: 200 } }
            }

            Rectangle {
                id: pill
                anchors.fill: parent
                radius: height / 2
                color: root.pillCol
                border.width: 0
            }

            // gradient rim (spins while authenticating)
            Canvas {
                id: rim
                anchors.fill: parent
                property real angle: 0
                property real mix: pw.activeFocus || root.busy ? 1 : 0
                Behavior on mix { NumberAnimation { duration: 260 } }
                NumberAnimation on angle { from: 0; to: 360; duration: 1100; loops: Animation.Infinite; running: root.busy }
                onAngleChanged: requestPaint()
                onMixChanged: requestPaint()
                onWidthChanged: requestPaint()
                Connections { target: root
                    function onFailedChanged() { rim.requestPaint() }
                    function onBusyChanged() { rim.angle = 0; rim.requestPaint() } }
                Connections { target: keyboard; function onCapsLockChanged() { rim.requestPaint() } }
                onPaint: {
                    var ctx = getContext("2d")
                    ctx.reset()
                    var lw = 2 * root.s, r = height / 2 - lw / 2
                    var w = width, h = height
                    ctx.beginPath()
                    ctx.moveTo(r + lw / 2, lw / 2)
                    ctx.lineTo(w - r - lw / 2, lw / 2)
                    ctx.arc(w - r - lw / 2, h / 2, r, -Math.PI / 2, Math.PI / 2, false)
                    ctx.lineTo(r + lw / 2, h - lw / 2)
                    ctx.arc(r + lw / 2, h / 2, r, Math.PI / 2, Math.PI * 1.5, false)
                    ctx.closePath()
                    ctx.lineWidth = lw
                    if (root.failed && !pw.text.length) {
                        ctx.strokeStyle = root.red
                    } else if (keyboard.capsLock && mix > 0.5) {
                        ctx.strokeStyle = root.yellow
                    } else if (mix <= 0.01) {
                        ctx.strokeStyle = root.rimCol
                    } else {
                        var a = angle * Math.PI / 180
                        var cx = w / 2, cy = h / 2, L = w / 2
                        var g = ctx.createLinearGradient(cx - Math.cos(a) * L, cy - Math.sin(a) * L,
                                                         cx + Math.cos(a) * L, cy + Math.sin(a) * L)
                        g.addColorStop(0, root.accent)
                        g.addColorStop(0.5, root.accent2)
                        g.addColorStop(1, root.accent3)
                        ctx.globalAlpha = 1
                        ctx.strokeStyle = root.rimCol
                        ctx.stroke()
                        ctx.globalAlpha = mix
                        ctx.strokeStyle = g
                    }
                    ctx.stroke()
                }
            }

            // avatar: user picture if set, otherwise an initial on the accent gradient
            Item {
                id: avatar
                width: parent.height - 12 * root.s
                height: width
                anchors.left: parent.left
                anchors.leftMargin: 6 * root.s
                anchors.verticalCenter: parent.verticalCenter
                readonly property string icon: userRep.count > root.userIndex && userRep.itemAt(root.userIndex) ? userRep.itemAt(root.userIndex).uicon : ""
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: root.accent }
                        GradientStop { position: 0.55; color: root.accent2 }
                        GradientStop { position: 1.0; color: root.accent3 }
                    }
                    Text {
                        anchors.centerIn: parent
                        text: root.userLabel.length ? root.userLabel.charAt(0).toUpperCase() : "?"
                        color: "white"
                        font { family: root.fontFamily; pixelSize: parent.height * 0.48; weight: Font.Bold }
                    }
                }
                Image {
                    id: avatarImg
                    anchors.fill: parent
                    source: avatar.icon.indexOf(".face.icon") >= 0 && avatar.icon.indexOf("/usr/share/sddm/faces") === 0 ? "" : avatar.icon
                    fillMode: Image.PreserveAspectCrop
                    visible: false
                    smooth: true
                    mipmap: true
                }
                // round clip without effects: draw the picture through a Canvas
                Canvas {
                    anchors.fill: parent
                    visible: avatarImg.status === Image.Ready
                    onVisibleChanged: requestPaint()
                    onPaint: {
                        var ctx = getContext("2d"); ctx.reset()
                        ctx.beginPath(); ctx.arc(width / 2, height / 2, width / 2, 0, Math.PI * 2); ctx.clip()
                        var iw = avatarImg.sourceSize.width, ih = avatarImg.sourceSize.height, k = Math.max(width / iw, height / ih)
                        ctx.drawImage(avatarImg, (width - iw * k) / 2, (height - ih * k) / 2, iw * k, ih * k)
                    }
                }
            }

            TextInput {
                id: pw
                anchors.left: avatar.right
                anchors.leftMargin: 14 * root.s
                anchors.right: goBtn.left
                anchors.rightMargin: 8 * root.s
                anchors.verticalCenter: parent.verticalCenter
                echoMode: TextInput.Password
                passwordCharacter: "\u25CF"
                passwordMaskDelay: 0
                color: root.textCol
                selectionColor: root.accent
                font { family: root.fontFamily; pixelSize: (text.length ? 15 : 17) * root.s; letterSpacing: text.length ? 4 * root.s : 0 }
                horizontalAlignment: TextInput.AlignHCenter
                clip: true
                enabled: !root.busy
                cursorVisible: false
                cursorDelegate: Item {}
                onTextChanged: { if (text.length) root.failed = false; rim.requestPaint() }
                onActiveFocusChanged: rim.requestPaint()
                Keys.onReturnPressed: root.doLogin()
                Keys.onEnterPressed: root.doLogin()
                Keys.onEscapePressed: text = ""

                Text {
                    anchors.centerIn: parent
                    visible: !pw.text.length
                    text: root.busy ? "signing in…"
                        : root.failed ? "wrong password (" + root.attempts + ")"
                        : keyboard.capsLock ? root.glyph(0xF0A9B) + "  caps lock is on"
                        : root.glyph(0xF033E) + "  Enter Password"
                    color: root.failed ? root.red : keyboard.capsLock ? root.yellow : Qt.rgba(0.96, 0.96, 0.97, 0.6)
                    font { family: root.fontFamily; pixelSize: 16 * root.s }
                }
            }

            // submit arrow
            Rectangle {
                id: goBtn
                width: parent.height - 14 * root.s
                height: width
                radius: width / 2
                anchors.right: parent.right
                anchors.rightMargin: 7 * root.s
                anchors.verticalCenter: parent.verticalCenter
                color: goMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, pw.text.length ? 0.09 : 0.0)
                Behavior on color { ColorAnimation { duration: 150 } }
                scale: goMouse.pressed ? 0.9 : 1
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: 1
                    text: root.glyph(0xF0054)
                    color: pw.text.length ? root.textCol : root.faint
                    font { family: root.fontFamily; pixelSize: 22 * root.s }
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
                MouseArea { id: goMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.doLogin() }
            }
        }

        // ── bottom left: session picker ─────────────────────────────────
        Item {
            id: sessionPicker
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.leftMargin: 28 * root.s
            anchors.bottomMargin: 22 * root.s
            width: sesPill.width
            height: sesPill.height
            property bool open: false

            Rectangle {
                id: sesPill
                width: sesRow.implicitWidth + 30 * root.s
                height: 38 * root.s
                radius: height / 2
                color: sesMouse.containsMouse || sessionPicker.open ? Qt.rgba(28 / 255, 28 / 255, 30 / 255, 0.75) : root.pillCol
                border.color: sessionPicker.open ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.6) : root.rimCol
                border.width: 1
                Behavior on color { ColorAnimation { duration: 150 } }
                Row {
                    id: sesRow
                    anchors.centerIn: parent
                    spacing: 10 * root.s
                    Text { text: root.glyph(0xF0379); color: root.subtle; font { family: root.fontFamily; pixelSize: 15 * root.s } }
                    Text { text: root.sessionName; color: root.subtle; font { family: root.fontFamily; pixelSize: 14 * root.s } }
                    Text { text: sessionPicker.open ? root.glyph(0xF0143) : root.glyph(0xF0140); color: root.faint; font { family: root.fontFamily; pixelSize: 14 * root.s } }
                }
                MouseArea { id: sesMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                    onClicked: sessionPicker.open = !sessionPicker.open }
            }

            Rectangle {
                id: sesMenu
                anchors.left: sesPill.left
                anchors.bottom: sesPill.top
                anchors.bottomMargin: 10 * root.s
                width: Math.max(240 * root.s, sesList.implicitWidth + 16 * root.s)
                height: sesList.implicitHeight + 16 * root.s
                radius: 18 * root.s
                color: Qt.rgba(22 / 255, 22 / 255, 26 / 255, 0.88)
                border.color: root.rimCol
                border.width: 1
                visible: opacity > 0
                opacity: sessionPicker.open ? 1 : 0
                transform: Translate { y: sessionPicker.open ? 0 : 8 * root.s; Behavior on y { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
                Behavior on opacity { NumberAnimation { duration: 180 } }
                Column {
                    id: sesList
                    anchors.centerIn: parent
                    width: parent.width - 16 * root.s
                    spacing: 2 * root.s
                    Repeater {
                        model: sessionModel
                        delegate: Rectangle {
                            width: sesList.width
                            height: 36 * root.s
                            radius: height / 2
                            readonly property bool current: index === root.sessionIndex
                            color: current ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.28) : itemMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.08) : "transparent"
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 16 * root.s
                                text: model.name
                                color: parent.current ? root.textCol : root.subtle
                                font { family: root.fontFamily; pixelSize: 14 * root.s; weight: parent.current ? Font.DemiBold : Font.Normal }
                            }
                            MouseArea { id: itemMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.sessionIndex = index; sessionPicker.open = false; pw.forceActiveFocus() } }
                        }
                    }
                }
            }
        }

        // ── bottom right: battery + power ───────────────────────────────
        Row {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.rightMargin: 28 * root.s
            anchors.bottomMargin: 22 * root.s
            spacing: 8 * root.s
            layoutDirection: Qt.LeftToRight

            Text {
                id: battery
                anchors.verticalCenter: parent.verticalCenter
                property int cap: -1
                property string status: ""
                visible: cap >= 0
                rightPadding: 10 * root.s
                text: {
                    var i = status === "Charging" ? 0xF0084 : cap <= 15 ? 0xF007A : cap <= 50 ? 0xF007E : cap <= 85 ? 0xF0080 : 0xF0079
                    return root.glyph(i) + "  " + cap + "%"
                }
                color: root.subtle
                font { family: root.fontFamily; pixelSize: 15 * root.s }
                function read(path, cb) {
                    var x = new XMLHttpRequest()
                    x.onreadystatechange = function () { if (x.readyState === XMLHttpRequest.DONE && x.responseText) cb(x.responseText.trim()) }
                    try { x.open("GET", path); x.send() } catch (e) {}
                }
                function refresh() {
                    read("file:///sys/class/power_supply/BAT0/capacity", function (t) { battery.cap = parseInt(t) })
                    read("file:///sys/class/power_supply/BAT0/status", function (t) { battery.status = t })
                }
                Timer { interval: 30000; running: true; repeat: true; triggeredOnStart: true; onTriggered: battery.refresh() }
            }

            Repeater {
                model: [
                    { icon: 0xF0904, tip: "Sleep", act: "suspend", ok: sddm.canSuspend },
                    { icon: 0xF0709, tip: "Restart", act: "reboot", ok: sddm.canReboot },
                    { icon: 0xF0425, tip: "Shut down", act: "poweroff", ok: sddm.canPowerOff }
                ]
                delegate: Rectangle {
                    visible: modelData.ok
                    width: 38 * root.s
                    height: width
                    radius: width / 2
                    color: pMouse.containsMouse ? Qt.rgba(28 / 255, 28 / 255, 30 / 255, 0.8) : root.pillCol
                    border.color: pMouse.containsMouse ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.7) : root.rimCol
                    border.width: 1
                    y: pMouse.containsMouse ? -3 * root.s : 0
                    Behavior on y { NumberAnimation { duration: 180; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: 150 } }
                    Text {
                        anchors.centerIn: parent
                        text: root.glyph(modelData.icon)
                        color: pMouse.containsMouse ? (modelData.act === "poweroff" ? root.red : root.textCol) : root.subtle
                        font { family: root.fontFamily; pixelSize: 17 * root.s }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.top
                        anchors.bottomMargin: 8 * root.s
                        text: modelData.tip
                        color: root.subtle
                        opacity: pMouse.containsMouse ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        font { family: root.fontFamily; pixelSize: 12 * root.s }
                    }
                    MouseArea {
                        id: pMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.act === "suspend" ? sddm.suspend() : modelData.act === "reboot" ? sddm.reboot() : sddm.powerOff()
                    }
                }
            }
        }
    }

    // fade to black on success so the hand-off to Hyprland is smooth
    Rectangle {
        id: outroVeil
        anchors.fill: parent
        color: "#0e0e14"
        opacity: 0
        NumberAnimation on opacity { id: outro; running: false; to: 1; duration: 450; easing.type: Easing.InCubic }
    }

    // clicking anywhere closes the session menu and returns focus to the password
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: { sessionPicker.open = false; pw.forceActiveFocus() }
    }
}
