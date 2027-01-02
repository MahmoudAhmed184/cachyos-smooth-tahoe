import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents3
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    property date now: new Date()
    property int viewYear: now.getFullYear()
    property int viewMonth: now.getMonth()

    function pad2(n) { return n < 10 ? "0" + n : "" + n; }
    function msToNextMinute(d) {
        return Math.max(500, (60 - d.getSeconds()) * 1000 - d.getMilliseconds() + 40);
    }
    function msToNextSecond(d) {
        return Math.max(50, 1000 - d.getMilliseconds() + 20);
    }
    function stepMonth(delta) {
        let m = root.viewMonth + delta;
        let y = root.viewYear;
        while (m < 0) { m += 12; y--; }
        while (m > 11) { m -= 12; y++; }
        root.viewYear = y;
        root.viewMonth = m;
    }
    function jumpToday() {
        root.now = new Date();
        root.viewYear = root.now.getFullYear();
        root.viewMonth = root.now.getMonth();
        if (todayBtn.activeFocus) nextBtn.forceActiveFocus();
    }

    // Primitive day key so secondTimer ticks do NOT rebuild calendar cells every second.
    readonly property string todayKey: now.getFullYear() + "-" + now.getMonth() + "-" + now.getDate()
    readonly property bool isCurrentMonth: viewYear === now.getFullYear() && viewMonth === now.getMonth()
    readonly property string timeStr: pad2(now.getHours()) + ":" + pad2(now.getMinutes())
    readonly property string secStr: pad2(now.getSeconds())
    readonly property string shortDateStr: Qt.formatDate(now, "ddd d MMM")
    readonly property string fullDateStr: Qt.formatDate(now, "dddd, d MMMM yyyy")
    readonly property string monthTitle: Qt.formatDate(new Date(viewYear, viewMonth, 1), "MMMM yyyy")
    readonly property int weekStart: Qt.locale().firstDayOfWeek
    readonly property var dayHeaders: {
        const out = [];
        for (let i = 0; i < 7; i++) {
            const dow = (root.weekStart + i) % 7;
            out.push(Qt.locale().dayName(dow, Locale.ShortFormat).slice(0, 2).toUpperCase());
        }
        return out;
    }
    readonly property var cells: root.buildCells(root.viewYear, root.viewMonth, root.todayKey, root.weekStart)

    function buildCells(y, m, key, firstDow) {
        const parts = key.split("-");
        const todayY = parseInt(parts[0], 10);
        const todayM = parseInt(parts[1], 10);
        const todayD = parseInt(parts[2], 10);
        const first = new Date(y, m, 1);
        const startOffset = (first.getDay() - firstDow + 7) % 7;
        const daysInMonth = new Date(y, m + 1, 0).getDate();
        const prevDays = new Date(y, m, 0).getDate();
        const out = [];
        for (let i = 0; i < 42; i++) {
            let day, cy = y, cm = m, inMonth = true;
            if (i < startOffset) {
                day = prevDays - startOffset + 1 + i;
                cm = m - 1; if (cm < 0) { cm = 11; cy = y - 1; }
                inMonth = false;
            } else if (i >= startOffset + daysInMonth) {
                day = i - startOffset - daysInMonth + 1;
                cm = m + 1; if (cm > 11) { cm = 0; cy = y + 1; }
                inMonth = false;
            } else {
                day = i - startOffset + 1;
            }
            const dow = (firstDow + (i % 7)) % 7;
            const isToday = (cy === todayY && cm === todayM && day === todayD);
            out.push({ day: day, inMonth: inMonth, isToday: isToday, isWeekend: dow === 0 || dow === 6 });
        }
        return out;
    }

    // Minute-aligned timer when popup is closed (zero polling overhead)
    Timer {
        id: minuteTimer
        repeat: false
        running: !root.expanded
        interval: root.msToNextMinute(new Date())
        onTriggered: {
            root.now = new Date();
            if (!root.expanded) {
                interval = root.msToNextMinute(root.now);
                restart();
            }
        }
    }

    // Wall-clock-aligned second timer ONLY while Calendar popup is open
    Timer {
        id: secondTimer
        repeat: false
        interval: root.msToNextSecond(new Date())
        running: root.expanded
        onTriggered: {
            root.now = new Date();
            if (root.expanded) {
                interval = root.msToNextSecond(root.now);
                restart();
            }
        }
    }

    onExpandedChanged: {
        root.now = new Date();
        if (root.expanded) {
            root.viewYear = root.now.getFullYear();
            root.viewMonth = root.now.getMonth();
            secondTimer.interval = root.msToNextSecond(root.now);
            secondTimer.restart();
        } else {
            minuteTimer.interval = root.msToNextMinute(root.now);
            minuteTimer.restart();
        }
    }

    preferredRepresentation: compactRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    toolTipMainText: root.timeStr + ":" + root.secStr
    toolTipSubText: root.fullDateStr

    compactRepresentation: Rectangle {
        id: compactRoot
        implicitWidth: Math.max(82, col.implicitWidth + 14)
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
        Accessible.name: root.timeStr + ", " + root.fullDateStr
        Accessible.onPressAction: root.expanded = !root.expanded
        Keys.onReturnPressed: root.expanded = !root.expanded
        Keys.onSpacePressed: root.expanded = !root.expanded

        MouseArea {
            id: compactMouse
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.expanded = !root.expanded
        }

        Column {
            id: col
            anchors.centerIn: parent
            spacing: 1

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.timeStr
                color: "#f2f2f2"
                font.family: "Inter"
                font.pixelSize: 15
                font.weight: Font.DemiBold
                font.letterSpacing: -0.25
                font.features: ({ "tnum": 1 })
                lineHeight: 1.0
                renderType: Text.QtRendering
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.shortDateStr
                color: "#b0b0b0"
                font.family: "Inter"
                font.pixelSize: 10
                font.weight: Font.Medium
                font.letterSpacing: 0.25
                font.features: ({ "tnum": 1 })
                lineHeight: 1.0
                renderType: Text.QtRendering
            }
        }
    }

    fullRepresentation: Item {
        id: fullRoot
        implicitWidth: 316
        implicitHeight: calCol.implicitHeight + 36
        Layout.minimumWidth: 304
        Layout.preferredWidth: 316
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        focus: true
        Keys.onLeftPressed: root.stepMonth(-1)
        Keys.onRightPressed: root.stepMonth(1)

        ColumnLayout {
            id: calCol
            anchors { fill: parent; margins: 18 }
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Item {
                    Layout.fillWidth: true
                    implicitHeight: bigTime.implicitHeight
                    Text {
                        id: bigTime
                        anchors.left: parent.left
                        text: root.timeStr
                        color: "#f2f2f2"
                        font.family: "Inter"
                        font.pixelSize: 30
                        font.weight: Font.Medium
                        font.letterSpacing: -0.6
                        font.features: ({ "tnum": 1 })
                        renderType: Text.QtRendering
                    }
                    Text {
                        id: secText
                        anchors.left: bigTime.right
                        anchors.leftMargin: 3
                        anchors.baseline: bigTime.baseline
                        text: ":" + root.secStr
                        color: "#33a7ff"
                        font.family: "Inter"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        font.features: ({ "tnum": 1 })
                        renderType: Text.QtRendering
                    }
                }

                Text {
                    text: root.fullDateStr
                    color: "#9a9a9a"
                    font.family: "Inter"
                    font.pixelSize: 12
                    font.weight: Font.Normal
                    renderType: Text.QtRendering
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: "#12ffffff"
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    Layout.fillWidth: true
                    text: root.monthTitle
                    color: "#f2f2f2"
                    font.family: "Inter"
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    renderType: Text.QtRendering
                }

                Rectangle {
                    id: prevBtn
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: prevMouse.pressed ? "#33ffffff" : (prevMouse.containsMouse ? "#24ffffff" : "#14ffffff")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : (prevMouse.containsMouse ? "#29ffffff" : "#12ffffff")
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Previous month")
                    Accessible.onPressAction: root.stepMonth(-1)
                    Keys.onReturnPressed: root.stepMonth(-1)
                    Keys.onSpacePressed: root.stepMonth(-1)
                    PlasmaComponents3.ToolTip.text: qsTr("Previous month")
                    PlasmaComponents3.ToolTip.visible: prevMouse.containsMouse
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        source: LayoutMirroring.enabled ? "go-next-symbolic" : "go-previous-symbolic"
                        isMask: true
                        color: "#f2f2f2"
                    }
                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.stepMonth(-1)
                    }
                }

                Rectangle {
                    id: todayBtn
                    enabled: !root.isCurrentMonth
                    Layout.preferredWidth: todayLabel.implicitWidth + 18
                    Layout.preferredHeight: 26
                    radius: 13
                    color: !root.isCurrentMonth
                        ? (todayMouse.pressed ? "#005fa8" : (todayMouse.containsMouse ? "#0064b3" : "#0078d4"))
                        : "#10ffffff"
                    border.width: 1
                    border.color: activeFocus ? "#b35cb8ff" : (!root.isCurrentMonth ? "#33a7ff" : "#12ffffff")
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: !root.isCurrentMonth
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Jump to today")
                    Accessible.ignored: root.isCurrentMonth
                    Accessible.onPressAction: if (!root.isCurrentMonth) root.jumpToday()
                    Keys.onReturnPressed: if (!root.isCurrentMonth) root.jumpToday()
                    Keys.onSpacePressed: if (!root.isCurrentMonth) root.jumpToday()
                    PlasmaComponents3.ToolTip.text: qsTr("Jump to current month")
                    PlasmaComponents3.ToolTip.visible: todayMouse.containsMouse && !root.isCurrentMonth
                    PlasmaComponents3.ToolTip.delay: 400
                    Text {
                        id: todayLabel
                        anchors.centerIn: parent
                        text: qsTr("Today")
                        color: !root.isCurrentMonth ? "#ffffff" : "#adadad"
                        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                        font.family: "Inter"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        renderType: Text.QtRendering
                    }
                    MouseArea {
                        id: todayMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.isCurrentMonth
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.jumpToday()
                    }
                }

                Rectangle {
                    id: nextBtn
                    Layout.preferredWidth: 26
                    Layout.preferredHeight: 26
                    radius: 13
                    color: nextMouse.pressed ? "#33ffffff" : (nextMouse.containsMouse ? "#24ffffff" : "#14ffffff")
                    border.width: 1
                    border.color: activeFocus ? "#9933a7ff" : (nextMouse.containsMouse ? "#29ffffff" : "#12ffffff")
                    Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: qsTr("Next month")
                    Accessible.onPressAction: root.stepMonth(1)
                    Keys.onReturnPressed: root.stepMonth(1)
                    Keys.onSpacePressed: root.stepMonth(1)
                    PlasmaComponents3.ToolTip.text: qsTr("Next month")
                    PlasmaComponents3.ToolTip.visible: nextMouse.containsMouse
                    PlasmaComponents3.ToolTip.delay: 400
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        source: LayoutMirroring.enabled ? "go-previous-symbolic" : "go-next-symbolic"
                        isMask: true
                        color: "#f2f2f2"
                    }
                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.stepMonth(1)
                    }
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                columnSpacing: 2
                rowSpacing: 4

                Repeater {
                    model: root.dayHeaders
                    delegate: Text {
                        required property string modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 18
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: modelData
                        color: "#9a9a9a"
                        font.family: "Inter"
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.5
                        renderType: Text.QtRendering
                    }
                }

                Repeater {
                    model: 42
                    delegate: Item {
                        required property int index
                        readonly property var cell: root.cells[index]
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30

                        Rectangle {
                            anchors.centerIn: parent
                            width: 28; height: 28; radius: 14
                            color: cell.isToday ? "#0078d4" : "transparent"
                            border.width: 1
                            border.color: cell.isToday ? "#33a7ff" : "transparent"
                            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                            Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }

                            Text {
                                id: dayLabel
                                anchors.centerIn: parent
                                text: cell.day
                                color: cell.isToday
                                    ? "#ffffff"
                                    : (cell.inMonth
                                        ? (cell.isWeekend ? "#d4d4d4" : "#f2f2f2")
                                        : "#7a7a7a")
                                Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                                font.family: "Inter"
                                font.pixelSize: 12
                                font.weight: cell.isToday ? Font.Bold : Font.Normal
                                font.features: ({ "tnum": 1 })
                                renderType: Text.QtRendering
                            }
                        }
                    }
                }
            }
        }
    }
}
