import QtQuick
import QtQuick.Shapes
import Qt5Compat.GraphicalEffects
import IslandBackend
import "../theme"

Item {
    id: root

    readonly property var userConfig: UserConfig

    property string lyricText: ""
    property string currentArtUrl: ""
    property var cavaLevels: []
    // cooked: art on the left, equaliser on the right, clock in the middle
    property bool compactMedia: false
    property real compactShown: compactMedia ? 1 : 0
    Behavior on compactShown { NumberAnimation { duration: 460; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
    readonly property real compactReveal: compactShown * (1 - clampedProgress)

    // cooked idle view
    property bool idleInfo: false
    property bool weatherReady: false
    property string weatherGlyph: ""
    property string weatherColor: "#f4c542"
    property string weatherTemp: ""
    property int batteryLevel: 100
    property bool batteryCharging: false
    property real idleShown: idleInfo ? 1 : 0
    Behavior on idleShown { NumberAnimation { duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.5 } }
    readonly property real idleReveal: Math.max(0, idleShown * (1 - clampedProgress))
    readonly property color batteryColor: batteryCharging ? "#34c759"
        : batteryLevel <= 15 ? "#ff3b30"
        : batteryLevel <= 30 ? "#ffcc00"
        : "#f5f5f7"
    property string timeText: ""
    property var configSource: null
    readonly property var activeConfig: configSource || userConfig
    property string textFontFamily: activeConfig.textFontFamily
    property string timeFontFamily: activeConfig.timeFontFamily
    property bool showCondition: false
    property bool showSecondaryText: true
    property bool recordingActive: false
    property real transitionProgress: 0
    property int textPixelSize: userConfig.bodyFontSize
    property real minimumWidth: 220
    property real maximumWidth: minimumWidth
    property real horizontalPadding: 14
    property real coverSize: 24
    property real coverRadius: 7
    property real visualSpacing: 35
    property real hiddenLeftPadding: 18
    property real hiddenRightPadding: 16
    property string activeLyricText: lyricText
    property string previousLyricText: ""
    property real lyricChangeProgress: 1
    property int recordingDotSpacing: 12

    readonly property real clampedProgress: Math.max(0, Math.min(1, transitionProgress))
    readonly property bool lyricMostlyVisible: clampedProgress > 0.92
    readonly property real textWidth: Math.max(0, width - horizontalPadding * 2)
    readonly property real lyricTextWidth: Math.max(
        0,
        textWidth - coverSize - cavaBars.implicitWidth - visualSpacing * 2
    )
    readonly property real centeredX: horizontalPadding
    readonly property real lyricHiddenLeftX: -textWidth - hiddenLeftPadding
    readonly property real timeHiddenRightX: width + hiddenRightPadding
    readonly property real lyricEntryDistance: Math.max(0, centeredX - lyricHiddenLeftX)
    readonly property real timeExitDistance: Math.max(0, timeHiddenRightX - centeredX)
    readonly property real dragDistance: Math.max(lyricEntryDistance, timeExitDistance)
    readonly property real lyricX: centeredX - (1 - clampedProgress) * dragDistance
    readonly property real timeX: centeredX + clampedProgress * dragDistance
    readonly property real lyricBaselineY: lyricBaselineGuide.y + lyricBaselineGuide.baselineOffset
    readonly property real timeBaselineY: timeBaselineGuide.y + timeBaselineGuide.baselineOffset
    readonly property real visibleLyricWidth: Math.min(lyricTextWidth, Math.max(0, lyricMetrics.advanceWidth))
    readonly property real visibleTimeWidth: Math.min(textWidth, Math.max(0, timeMetrics.advanceWidth))
    readonly property real timeRecordingDotX: Math.max(
        4,
        timeX + (textWidth - visibleTimeWidth) / 2 - recordingDotSpacing - timeRecordingIndicator.width
    )
    readonly property real preferredWidth: Math.max(
        minimumWidth,
        Math.min(
            Math.max(minimumWidth, maximumWidth),
            lyricMetrics.advanceWidth
                + horizontalPadding * 2
                + coverSize
                + cavaBars.implicitWidth
                + visualSpacing * 2
        )
    )

    onLyricTextChanged: {
        if (lyricText === activeLyricText) return;

        if (activeLyricText === "" || !lyricMostlyVisible) {
            lyricChangeAnimation.stop();
            previousLyricText = "";
            activeLyricText = lyricText;
            lyricChangeProgress = 1;
            return;
        }

        previousLyricText = activeLyricText;
        activeLyricText = lyricText;
        lyricChangeProgress = 0;
        lyricChangeAnimation.restart();
    }

    onShowConditionChanged: {
        if (showCondition) return;
        lyricChangeAnimation.stop();
        previousLyricText = "";
        activeLyricText = lyricText;
        lyricChangeProgress = 1;
    }

    onTransitionProgressChanged: {
        if (lyricMostlyVisible) return;
        lyricChangeAnimation.stop();
        previousLyricText = "";
        activeLyricText = lyricText;
        lyricChangeProgress = 1;
    }

    anchors.fill: parent
    clip: true
    opacity: showCondition ? 1 : 0

    Behavior on opacity {
        NumberAnimation {
            duration: showCondition ? 220 : 140
            easing.type: Easing.InOutQuad
        }
    }

    TextMetrics {
        id: lyricMetrics
        font.family: textFontFamily
        font.pixelSize: textPixelSize
        font.weight: Font.DemiBold
        text: activeLyricText !== "" ? activeLyricText : lyricText
    }

    TextMetrics {
        id: timeMetrics
        font.family: timeFontFamily
        font.pixelSize: textPixelSize + 1
        font.weight: Font.Bold
        text: timeText
    }

    Text {
        id: lyricBaselineGuide
        anchors.verticalCenter: parent.verticalCenter
        text: "Ag国"
        opacity: 0
        font.pixelSize: textPixelSize
        font.family: textFontFamily
        font.weight: Font.DemiBold
        font.letterSpacing: -0.15
        wrapMode: Text.NoWrap
    }

    Text {
        id: timeBaselineGuide
        anchors.verticalCenter: parent.verticalCenter
        text: "00:00"
        opacity: 0
        font.pixelSize: textPixelSize + 1
        font.family: timeFontFamily
        font.weight: Font.Bold
        font.letterSpacing: -0.25
        wrapMode: Text.NoWrap
    }

    SequentialAnimation {
        id: lyricChangeAnimation

        NumberAnimation {
            target: root
            property: "lyricChangeProgress"
            from: 0
            to: 1
            duration: 260
            easing.type: Easing.OutCubic
        }

        ScriptAction {
            script: root.previousLyricText = ""
        }
    }

    Item {
        id: lyricContent

        x: root.lyricX
        width: root.textWidth
        height: parent.height
        opacity: root.clampedProgress

        Rectangle {
            id: coverFrame

            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: root.coverSize
            height: root.coverSize
            radius: root.coverRadius
            color: "#22ffffff"
            antialiasing: true

            Rectangle {
                id: coverMask

                anchors.fill: parent
                radius: root.coverRadius
                antialiasing: true
                visible: false
                layer.enabled: true
            }

            Image {
                anchors.fill: parent
                source: root.currentArtUrl
                fillMode: Image.PreserveAspectCrop
                visible: source.toString() !== ""
                sourceSize: Qt.size(root.coverSize * 2, root.coverSize * 2)
                layer.enabled: true
                layer.effect: OpacityMask {
                    maskSource: coverMask
                }
            }
        }

        Item {
            id: lyricViewport

            anchors.left: coverFrame.right
            anchors.leftMargin: root.visualSpacing
            anchors.right: cavaBars.left
            anchors.rightMargin: root.visualSpacing
            height: parent.height
            clip: true

            Text {
                visible: root.previousLyricText !== ""
                y: root.lyricBaselineY - baselineOffset - 14 * root.lyricChangeProgress
                width: parent.width
                text: root.previousLyricText
                color: "white"
                opacity: 1 - root.lyricChangeProgress
                font.pixelSize: root.textPixelSize
                font.family: root.textFontFamily
                font.weight: Font.DemiBold
                font.letterSpacing: -0.15
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }

            Text {
                visible: root.activeLyricText !== ""
                y: root.lyricBaselineY - baselineOffset
                    + (root.previousLyricText !== "" ? 12 * (1 - root.lyricChangeProgress) : 0)
                width: parent.width
                text: root.activeLyricText
                color: "white"
                opacity: root.previousLyricText !== "" ? root.lyricChangeProgress : 1
                font.pixelSize: root.textPixelSize
                font.family: root.textFontFamily
                font.weight: Font.DemiBold
                font.letterSpacing: -0.15
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }

        SwipeCavaBars {
            id: cavaBars

            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            levels: root.cavaLevels
            barCount: 5
            barWidth: 3
            barSpacing: 3
            minimumBarHeight: 4
            barColor: "white"
        }
    }

    Text {
        visible: timeText !== "" && showSecondaryText
        x: timeX
        y: timeBaselineY - baselineOffset
        width: textWidth
        text: timeText
        color: "white"
        opacity: 1 - clampedProgress
        font.pixelSize: textPixelSize + 1
        font.family: timeFontFamily
        font.weight: Font.Bold
        font.letterSpacing: -0.25
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        wrapMode: Text.NoWrap
    }

    Item {
        id: compactArt
        readonly property real size: 24
        x: 10 - (1 - root.compactReveal) * 14
        anchors.verticalCenter: parent.verticalCenter
        width: size
        height: size
        opacity: Math.max(0, Math.min(1, root.compactReveal))
        scale: 0.55 + 0.45 * Math.max(0, Math.min(1.1, root.compactReveal))
        visible: opacity > 0.01

        Rectangle {
            id: compactArtMask
            anchors.fill: parent
            radius: 8
            visible: false
            layer.enabled: true
        }

        Rectangle {
            anchors.fill: parent
            radius: 8
            color: "#22ffffff"
            Text {
                anchors.centerIn: parent
                visible: compactArtImage.status !== Image.Ready
                text: "\uf001"
                color: Tk.accent2
                font.pixelSize: 12
                font.family: "JetBrainsMono Nerd Font"
            }
        }

        Image {
            id: compactArtImage
            anchors.fill: parent
            source: root.currentArtUrl
            fillMode: Image.PreserveAspectCrop
            visible: source.toString() !== "" && status === Image.Ready
            sourceSize: Qt.size(64, 64)
            asynchronous: true
            layer.enabled: true
            layer.effect: OpacityMask { maskSource: compactArtMask }
        }

        // gentle sway so it feels alive
        SequentialAnimation on rotation {
            running: compactArt.visible
            loops: Animation.Infinite
            NumberAnimation { to: 4; duration: 1800; easing.type: Easing.InOutSine }
            NumberAnimation { to: -4; duration: 1800; easing.type: Easing.InOutSine }
        }
    }

    Row {
        id: compactBars
        readonly property int count: 4
        x: root.width - width - 13 + (1 - root.compactReveal) * 14
        anchors.verticalCenter: parent.verticalCenter
        height: 16
        spacing: 2.5
        opacity: Math.max(0, Math.min(1, root.compactReveal))
        visible: opacity > 0.01

        Repeater {
            model: compactBars.count
            delegate: Rectangle {
                readonly property real lv: {
                    const l = root.cavaLevels;
                    if (!l || !l.length) return 0;
                    const i = Math.floor(index * l.length / compactBars.count);
                    const v = Number(l[i]);
                    return isFinite(v) ? Math.max(0, Math.min(1, v)) : 0;
                }
                width: 3
                height: 4 + 12 * lv
                radius: 1.5
                anchors.verticalCenter: parent.verticalCenter
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Tk.accent2 }
                    GradientStop { position: 1.0; color: Tk.accent }
                }
                Behavior on height { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
            }
        }
    }

    // ── idle: weather (left) ──
    Row {
        id: idleWeather
        x: 14 - (1 - root.idleReveal) * 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        opacity: Math.min(1, root.idleReveal) * (root.weatherReady ? 1 : 0)
        visible: opacity > 0.01

        Text {
            id: idleWeatherGlyph
            anchors.verticalCenter: parent.verticalCenter
            text: root.weatherGlyph
            color: root.weatherColor
            font.pixelSize: 15
            font.family: "JetBrainsMono Nerd Font"
            SequentialAnimation on anchors.verticalCenterOffset {
                running: idleWeather.visible
                loops: Animation.Infinite
                NumberAnimation { to: -1.5; duration: 2200; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.5; duration: 2200; easing.type: Easing.InOutSine }
            }
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.weatherTemp
            color: "#d1d1d6"
            font.pixelSize: root.textPixelSize - 1
            font.family: root.timeFontFamily
            font.weight: Font.DemiBold
        }
    }

    // ── idle: battery ring (right) ──
    Row {
        id: idleBattery
        x: root.width - width - 13 + (1 - root.idleReveal) * 16
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        opacity: Math.min(1, root.idleReveal)
        visible: opacity > 0.01

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.batteryLevel + "%"
            color: root.batteryCharging ? "#34c759" : "#d1d1d6"
            font.pixelSize: root.textPixelSize - 1
            font.family: root.timeFontFamily
            font.weight: Font.DemiBold
        }

        Item {
            width: 18
            height: 18
            anchors.verticalCenter: parent.verticalCenter

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "#2effffff"; strokeWidth: 2.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc { centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: 0; sweepAngle: 360 }
                }
                ShapePath {
                    strokeColor: root.batteryColor; strokeWidth: 2.5; fillColor: "transparent"; capStyle: ShapePath.RoundCap
                    PathAngleArc {
                        centerX: 9; centerY: 9; radiusX: 7.5; radiusY: 7.5; startAngle: -90
                        sweepAngle: 360 * Math.max(0.02, Math.min(1, root.batteryLevel / 100))
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.batteryCharging
                text: "\uf0e7"
                color: "#34c759"
                font.pixelSize: 8
                font.family: "JetBrainsMono Nerd Font"
            }
        }
    }

    RecordingIndicator {
        id: timeRecordingIndicator
        active: root.recordingActive
            && root.showSecondaryText
            && root.timeText !== ""
            && root.clampedProgress < 0.001
        contentOpacity: 1 - root.clampedProgress
        x: root.timeRecordingDotX
        anchors.verticalCenter: parent.verticalCenter
    }
}
