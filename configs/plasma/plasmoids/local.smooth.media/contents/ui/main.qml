import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

PlasmoidItem {
    id: root
    LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    Mpris.Mpris2Model {
        id: mpris2Model
    }

    readonly property var player: mpris2Model.currentPlayer
    readonly property bool isPlaying: player != null && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool isPaused: player != null && player.playbackStatus === Mpris.PlaybackStatus.Paused
    readonly property string rawTrack: (player && player.track) ? player.track.toString().trim() : ""
    readonly property string rawArtist: (player && player.artist) ? player.artist.toString().trim() : ""
    readonly property string rawAlbum: (player && player.album) ? player.album.toString().trim() : ""
    readonly property bool hasMedia: player != null && (isPlaying || isPaused)
    readonly property string artUrl: (player && player.artUrl) ? player.artUrl.toString() : ""
    readonly property string trackTitle: rawTrack.length > 0 ? rawTrack : ((player && player.identity) ? player.identity.toString() : qsTr("Nothing Playing"))
    readonly property string trackArtist: rawArtist.length > 0 ? rawArtist : rawAlbum
    // Guard against absurd INT64_MAX live-stream lengths (> 48h treated as non-seekable live stream)
    readonly property real trackLengthUs: (player && player.length > 0 && player.length < 172800000000) ? player.length : 0
    readonly property real trackPosUs: (player && player.position >= 0) ? player.position : 0

    property bool seekHold: false
    property int wheelAccum: 0
    // Explicit artSource + reload trigger handles reused local paths (e.g. firefox-mpris)
    // and transient Image.Error races before the browser finishes flushing the PNG.
    property string artSource: ""
    property int artRetries: 0

    function reloadArt(resetRetries) {
        if (resetRetries) root.artRetries = 0;
        artRetryTimer.stop();
        const url = root.hasMedia ? root.artUrl : "";
        if (url.length === 0) {
            root.artSource = "";
            return;
        }
        root.artSource = "";
        Qt.callLater(() => {
            if (root.hasMedia && root.artUrl === url) {
                root.artSource = url;
            }
        });
    }

    function scheduleArtRetry() {
        if (!root.hasMedia || root.artUrl.length === 0 || root.artRetries >= 4) return;
        root.artRetries += 1;
        artRetryTimer.restart();
    }

    function formatUs(us) {
        if (!us || us < 0) return "0:00";
        const total = Math.floor(us / 1000000);
        const h = Math.floor(total / 3600);
        const m = Math.floor((total % 3600) / 60);
        const s = total % 60;
        const ss = s < 10 ? "0" + s : "" + s;
        if (h > 0) return h + ":" + (m < 10 ? "0" + m : "" + m) + ":" + ss;
        return m + ":" + ss;
    }

    function resetSeekState() {
        root.seekHold = false;
        seekHoldTimer.stop();
        root.wheelAccum = 0;
    }

    onExpandedChanged: {
        if (root.expanded && root.player) root.player.updatePosition();
        if (root.expanded && root.hasMedia && root.artUrl.length > 0 && root.artSource !== root.artUrl) {
            root.reloadArt(true);
        }
    }
    onPlayerChanged: {
        root.resetSeekState();
        root.reloadArt(true);
        if (root.expanded && root.player) root.player.updatePosition();
    }
    onHasMediaChanged: root.reloadArt(true)
    onArtUrlChanged: root.reloadArt(true)
    onRawTrackChanged: {
        root.seekHold = false;
        seekHoldTimer.stop();
        if (root.artUrl.length > 0) root.reloadArt(true);
    }

    Component.onCompleted: root.reloadArt(true)

    Timer {
        id: artRetryTimer
        interval: 250
        repeat: false
        onTriggered: root.reloadArt(false)
    }

    Timer {
        id: seekHoldTimer
        interval: 220
        repeat: false
        onTriggered: root.seekHold = false
    }

    preferredRepresentation: compactRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: root.hasMedia ? root.trackTitle : (root.player && root.player.identity ? root.player.identity : qsTr("Media Controls"))
    toolTipSubText: root.hasMedia ? root.trackArtist : (root.player ? qsTr("Stopped") : qsTr("No active media player"))

    compactRepresentation: Rectangle {
        id: compactRoot
        implicitWidth: compactRow.implicitWidth + 8
        implicitHeight: 50
        Layout.minimumWidth: implicitWidth
        Layout.preferredWidth: implicitWidth
        Layout.fillHeight: true
        radius: 16
        color: "transparent"
        border.width: 1
        border.color: activeFocus ? "#8833a7ff" : "transparent"
        Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: root.hasMedia ? (root.trackTitle + (root.trackArtist ? ", " + root.trackArtist : "")) : qsTr("Media Controls")
        Accessible.onPressAction: root.expanded = !root.expanded
        Keys.onReturnPressed: root.expanded = !root.expanded
        Keys.onSpacePressed: root.expanded = !root.expanded

        MouseArea {
            id: compactMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
            onWheel: wheel => {
                if (!root.player || !root.player.canControl || wheel.angleDelta.y === 0) return;
                const dy = wheel.inverted ? -wheel.angleDelta.y : wheel.angleDelta.y;
                root.wheelAccum += dy;
                while (root.wheelAccum >= 120) {
                    root.wheelAccum -= 120;
                    root.player.changeVolume(0.05, true);
                }
                while (root.wheelAccum <= -120) {
                    root.wheelAccum += 120;
                    root.player.changeVolume(-0.05, true);
                }
            }
        }

        RowLayout {
            id: compactRow
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8

            Item {
                Layout.preferredWidth: root.hasMedia ? 36 : 26
                Layout.preferredHeight: root.hasMedia ? 36 : 26
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    anchors.fill: parent
                    radius: root.hasMedia ? 8 : 6
                    color: root.hasMedia ? "#2b2b2b" : "transparent"
                    visible: !root.hasMedia || thumbImg.status !== Image.Ready
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: root.hasMedia ? 0 : 1
                        width: 18
                        height: width
                        source: root.hasMedia ? "media-optical-symbolic" : "media-playback-start-symbolic"
                        isMask: true
                        color: "#f2f2f2"
                    }
                }

                Rectangle {
                    id: thumbMask
                    anchors.fill: parent
                    radius: 8
                    color: "white"
                    visible: false
                    layer.enabled: true
                }

                // Keep Image visible (opacity: 0) with cache: false so Qt 6 scenegraph never
                // drops texture updates or serves stale reused firefox-mpris paths.
                Image {
                    id: thumbImg
                    anchors.fill: parent
                    source: root.hasMedia ? root.artSource : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(72, 72)
                    cache: false
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    opacity: 0
                    onStatusChanged: {
                        if (status === Image.Ready) {
                            root.artRetries = 0;
                            artRetryTimer.stop();
                        } else if (status === Image.Error && root.artSource.length > 0) {
                            root.scheduleArtRetry();
                        }
                    }
                }

                MultiEffect {
                    anchors.fill: parent
                    source: thumbImg
                    maskEnabled: true
                    maskSource: thumbMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 0.15
                    visible: root.hasMedia && thumbImg.status === Image.Ready
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: "transparent"
                    border.width: 1
                    border.color: "#1fffffff"
                    visible: root.hasMedia
                }
            }

            ColumnLayout {
                visible: root.hasMedia
                spacing: 0
                Layout.maximumWidth: 168
                Layout.alignment: Qt.AlignVCenter

                Text {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    color: "#f2f2f2"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    renderType: Text.QtRendering
                }
                Text {
                    visible: root.trackArtist.length > 0
                    Layout.fillWidth: true
                    text: root.trackArtist
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    color: "#9a9a9a"
                    font.family: "Inter"
                    font.pixelSize: 10
                    font.weight: Font.Normal
                    renderType: Text.QtRendering
                }
            }

            RowLayout {
                visible: root.hasMedia && root.player != null && root.player.canControl
                spacing: 2
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    readonly property bool canAct: !!(root.player && root.player.canGoPrevious)
                    Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                    color: cPrev.pressed && canAct ? "#33ffffff" : (cPrev.containsMouse && canAct ? "#24ffffff" : "transparent")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : "transparent"
                    opacity: canAct ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: canAct
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Previous track")
                    Accessible.onPressAction: if (root.player && canAct) root.player.Previous()
                    Keys.onReturnPressed: if (root.player && canAct) root.player.Previous()
                    Keys.onSpacePressed: if (root.player && canAct) root.player.Previous()
                    PlasmaComponents3.ToolTip.text: qsTr("Previous track")
                    PlasmaComponents3.ToolTip.visible: cPrev.containsMouse && canAct
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon { anchors.centerIn: parent; width: 14; height: 14; source: "media-skip-backward-symbolic"; isMask: true; color: "#f2f2f2" }
                    MouseArea { id: cPrev; anchors.fill: parent; enabled: parent.canAct; hoverEnabled: true; cursorShape: parent.canAct ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.player && parent.canAct) root.player.Previous() }
                }

                Rectangle {
                    readonly property bool canAct: !!(root.player && (root.isPlaying ? root.player.canPause : root.player.canPlay))
                    Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                    color: cToggle.pressed && canAct ? "#33ffffff" : (cToggle.containsMouse && canAct ? "#24ffffff" : "transparent")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : "transparent"
                    opacity: canAct ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: canAct
                    Accessible.role: Accessible.Button; Accessible.name: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                    Accessible.onPressAction: if (root.player && canAct) root.player.PlayPause()
                    Keys.onReturnPressed: if (root.player && canAct) root.player.PlayPause()
                    Keys.onSpacePressed: if (root.player && canAct) root.player.PlayPause()
                    PlasmaComponents3.ToolTip.text: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                    PlasmaComponents3.ToolTip.visible: cToggle.containsMouse && canAct
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: root.isPlaying ? 0 : 1
                        width: 14; height: 14
                        source: root.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        isMask: true
                        color: "#f2f2f2"
                    }
                    MouseArea { id: cToggle; anchors.fill: parent; enabled: parent.canAct; hoverEnabled: true; cursorShape: parent.canAct ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.player && parent.canAct) root.player.PlayPause() }
                }

                Rectangle {
                    readonly property bool canAct: !!(root.player && root.player.canGoNext)
                    Layout.preferredWidth: 24; Layout.preferredHeight: 24; radius: 12
                    color: cNext.pressed && canAct ? "#33ffffff" : (cNext.containsMouse && canAct ? "#24ffffff" : "transparent")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : "transparent"
                    opacity: canAct ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: canAct
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Next track")
                    Accessible.onPressAction: if (root.player && canAct) root.player.Next()
                    Keys.onReturnPressed: if (root.player && canAct) root.player.Next()
                    Keys.onSpacePressed: if (root.player && canAct) root.player.Next()
                    PlasmaComponents3.ToolTip.text: qsTr("Next track")
                    PlasmaComponents3.ToolTip.visible: cNext.containsMouse && canAct
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon { anchors.centerIn: parent; width: 14; height: 14; source: "media-skip-forward-symbolic"; isMask: true; color: "#f2f2f2" }
                    MouseArea { id: cNext; anchors.fill: parent; enabled: parent.canAct; hoverEnabled: true; cursorShape: parent.canAct ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.player && parent.canAct) root.player.Next() }
                }
            }
        }
    }

    fullRepresentation: Item {
        id: fullRoot
        implicitWidth: 320
        implicitHeight: fullCol.implicitHeight + 32
        Layout.minimumWidth: 300
        Layout.preferredWidth: 320
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight

        Timer {
            interval: 1000
            repeat: true
            running: root.expanded && root.isPlaying && root.player != null
            onTriggered: if (root.player && !root.seekHold && !seekSlider.pressed) root.player.updatePosition()
        }

        ColumnLayout {
            id: fullCol
            anchors { fill: parent; margins: 16 }
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Item {
                    readonly property bool canRaisePlayer: !!(root.player && root.player.canRaise)
                    Layout.preferredWidth: 72
                    Layout.preferredHeight: 72
                    activeFocusOnTab: canRaisePlayer
                    Accessible.role: Accessible.Button
                    Accessible.name: canRaisePlayer ? qsTr("Bring %1 to front").arg(root.player.identity || qsTr("player")) : qsTr("Album artwork")
                    Accessible.onPressAction: if (canRaisePlayer) { root.player.Raise(); root.expanded = false; }
                    Keys.onReturnPressed: if (canRaisePlayer) { root.player.Raise(); root.expanded = false; }
                    Keys.onSpacePressed: if (canRaisePlayer) { root.player.Raise(); root.expanded = false; }
                    PlasmaComponents3.ToolTip.text: canRaisePlayer ? qsTr("Open %1").arg(root.player.identity || qsTr("player")) : ""
                    PlasmaComponents3.ToolTip.visible: artMouse.containsMouse && canRaisePlayer
                    PlasmaComponents3.ToolTip.delay: 400

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: "#2b2b2b"
                        visible: !root.hasMedia || popImg.status !== Image.Ready
                        Kirigami.Icon { anchors.centerIn: parent; width: 28; height: 28; source: "media-optical-symbolic"; isMask: true; color: "#9a9a9a" }
                    }
                    Rectangle {
                        id: popMask
                        anchors.fill: parent
                        radius: 12
                        color: "white"
                        visible: false
                        layer.enabled: true
                    }
                    // Gated on root.expanded so popup artwork is never decoded/retained while closed.
                    Image {
                        id: popImg
                        anchors.fill: parent
                        source: (root.expanded && root.hasMedia) ? root.artSource : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(144, 144)
                        cache: false
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        opacity: 0
                        onStatusChanged: {
                            if (status === Image.Ready) {
                                root.artRetries = 0;
                                artRetryTimer.stop();
                            } else if (status === Image.Error && root.expanded && root.artSource.length > 0) {
                                root.scheduleArtRetry();
                            }
                        }
                    }
                    MultiEffect {
                        anchors.fill: parent
                        source: popImg
                        maskEnabled: true
                        maskSource: popMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 0.15
                        visible: root.expanded && root.hasMedia && popImg.status === Image.Ready
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: artMouse.pressed && parent.canRaisePlayer ? "#24ffffff" : (artMouse.containsMouse && parent.canRaisePlayer ? "#17ffffff" : "transparent")
                        border.width: 1
                        border.color: parent.activeFocus ? "#9933a7ff" : (artMouse.containsMouse && parent.canRaisePlayer ? "#2effffff" : "#1fffffff")
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                        Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    }
                    MouseArea {
                        id: artMouse
                        anchors.fill: parent
                        enabled: parent.canRaisePlayer
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.player.Raise();
                            root.expanded = false;
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Text {
                        Layout.fillWidth: true
                        text: root.hasMedia ? root.trackTitle : qsTr("Nothing Playing")
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        maximumLineCount: 2
                        wrapMode: Text.Wrap
                        color: "#f2f2f2"
                        font.family: "Inter"
                        font.pixelSize: 14
                        font.weight: Font.DemiBold
                        renderType: Text.QtRendering
                    }
                    Text {
                        visible: root.hasMedia && root.trackArtist.length > 0
                        Layout.fillWidth: true
                        text: root.trackArtist
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: "#9a9a9a"
                        font.family: "Inter"
                        font.pixelSize: 11
                        renderType: Text.QtRendering
                    }
                    Text {
                        id: playerIdentity
                        visible: !!(root.player && root.player.identity)
                        Layout.fillWidth: true
                        text: root.player ? root.player.identity : ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: "#33a7ff"
                        font.family: "Inter"
                        font.pixelSize: 10
                        font.weight: Font.Medium
                        renderType: Text.QtRendering
                    }
                }
            }

            ColumnLayout {
                visible: root.hasMedia && root.trackLengthUs > 1000000
                Layout.fillWidth: true
                spacing: 2

                PlasmaComponents3.Slider {
                    id: seekSlider
                    Layout.fillWidth: true
                    enabled: !!(root.player && root.player.canSeek)
                    from: 0
                    to: Math.max(1, root.trackLengthUs)
                    stepSize: 1000000
                    snapMode: PlasmaComponents3.Slider.NoSnap
                    Accessible.name: qsTr("Seek position")
                    PlasmaComponents3.ToolTip.text: root.formatUs(seekSlider.value)
                    PlasmaComponents3.ToolTip.visible: seekSlider.pressed
                    onMoved: {
                        if (root.player && root.player.canSeek) {
                            root.seekHold = true;
                            seekHoldTimer.restart();
                            root.player.position = Math.round(value);
                        }
                    }
                }

                Binding {
                    target: seekSlider
                    property: "value"
                    value: root.trackPosUs
                    when: !seekSlider.pressed && !root.seekHold
                    restoreMode: Binding.RestoreNone
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: root.formatUs(seekSlider.value); color: "#9a9a9a"; font.family: "Inter"; font.pixelSize: 10; font.features: ({ "tnum": 1 }); renderType: Text.QtRendering }
                    Item { Layout.fillWidth: true }
                    Text { text: root.formatUs(root.trackLengthUs); color: "#9a9a9a"; font.family: "Inter"; font.pixelSize: 10; font.features: ({ "tnum": 1 }); renderType: Text.QtRendering }
                }
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: 14

                Rectangle {
                    readonly property bool canAct: !!(root.player && root.player.canGoPrevious)
                    Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                    color: pPrev.pressed && canAct ? "#33ffffff" : (pPrev.containsMouse && canAct ? "#24ffffff" : "#14ffffff")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : (pPrev.containsMouse && canAct ? "#29ffffff" : "#12ffffff")
                    opacity: canAct ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: canAct
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Previous track")
                    Accessible.onPressAction: if (root.player && canAct) root.player.Previous()
                    Keys.onReturnPressed: if (root.player && canAct) root.player.Previous()
                    Keys.onSpacePressed: if (root.player && canAct) root.player.Previous()
                    PlasmaComponents3.ToolTip.text: qsTr("Previous track")
                    PlasmaComponents3.ToolTip.visible: pPrev.containsMouse && canAct
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: "media-skip-backward-symbolic"; isMask: true; color: "#f2f2f2" }
                    MouseArea { id: pPrev; anchors.fill: parent; enabled: parent.canAct; hoverEnabled: true; cursorShape: parent.canAct ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.player && parent.canAct) root.player.Previous() }
                }

                Rectangle {
                    id: pToggleBtn
                    readonly property bool canAct: !!(root.player && (root.isPlaying ? root.player.canPause : root.player.canPlay))
                    Layout.preferredWidth: 42; Layout.preferredHeight: 42; radius: 21
                    color: pToggle.pressed && canAct ? "#005fa8" : (pToggle.containsMouse && canAct ? "#0064b3" : "#0078d4")
                    border.width: 1
                    border.color: activeFocus ? "#b35cb8ff" : "#33a7ff"
                    opacity: canAct ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: canAct
                    Accessible.role: Accessible.Button; Accessible.name: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                    Accessible.onPressAction: if (root.player && canAct) root.player.PlayPause()
                    Keys.onReturnPressed: if (root.player && canAct) root.player.PlayPause()
                    Keys.onSpacePressed: if (root.player && canAct) root.player.PlayPause()
                    PlasmaComponents3.ToolTip.text: root.isPlaying ? qsTr("Pause") : qsTr("Play")
                    PlasmaComponents3.ToolTip.visible: pToggle.containsMouse && canAct
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon {
                        id: pToggleIcon
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: root.isPlaying ? 0 : 1
                        width: 20; height: 20
                        source: root.isPlaying ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                        isMask: true
                        color: "#ffffff"
                    }
                    MouseArea { id: pToggle; anchors.fill: parent; enabled: parent.canAct; hoverEnabled: true; cursorShape: parent.canAct ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.player && parent.canAct) root.player.PlayPause() }
                }

                Rectangle {
                    readonly property bool canAct: !!(root.player && root.player.canGoNext)
                    Layout.preferredWidth: 34; Layout.preferredHeight: 34; radius: 17
                    color: pNext.pressed && canAct ? "#33ffffff" : (pNext.containsMouse && canAct ? "#24ffffff" : "#14ffffff")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : (pNext.containsMouse && canAct ? "#29ffffff" : "#12ffffff")
                    opacity: canAct ? 1.0 : 0.35
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: canAct
                    Accessible.role: Accessible.Button; Accessible.name: qsTr("Next track")
                    Accessible.onPressAction: if (root.player && canAct) root.player.Next()
                    Keys.onReturnPressed: if (root.player && canAct) root.player.Next()
                    Keys.onSpacePressed: if (root.player && canAct) root.player.Next()
                    PlasmaComponents3.ToolTip.text: qsTr("Next track")
                    PlasmaComponents3.ToolTip.visible: pNext.containsMouse && canAct
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon { anchors.centerIn: parent; width: 18; height: 18; source: "media-skip-forward-symbolic"; isMask: true; color: "#f2f2f2" }
                    MouseArea { id: pNext; anchors.fill: parent; enabled: parent.canAct; hoverEnabled: true; cursorShape: parent.canAct ? Qt.PointingHandCursor : Qt.ArrowCursor; onClicked: if (root.player && parent.canAct) root.player.Next() }
                }
            }
        }
    }
}
