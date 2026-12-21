import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation

    property var gamesByTime: []
    property real totalHours: 0
    property real todayHours: 0
    property real weekHours: 0
    property real bestSession: 0
    property real maxGameHours: 0.001
    property real maxDayHours: 0.001
    property var daysList: []
    property var runnersList: []

    readonly property var runnerColors: [
        Kirigami.Theme.highlightColor,
        "#38bdf8",
        "#a78bfa",
        "#f472b6",
        "#34d399"
    ]

    function formatPlaytime(hours) {
        if (!hours || hours <= 0) return "0m"
            var mins = Math.round(hours * 60)
            if (mins < 1) return Math.round(hours * 3600) + "s"
                if (mins < 60) return mins + "m"
                    return hours.toFixed(1) + "h"
    }

    function formatAgo(epoch) {
        if (!epoch || epoch <= 0) return "Never"
            var diff = Math.max(0, Math.floor(Date.now() / 1000) - epoch)
            if (diff < 60) return "Just now"
                if (diff < 3600) return Math.floor(diff / 60) + "m ago"
                    if (diff < 86400) return Math.floor(diff / 3600) + "h ago"
                        return Math.floor(diff / 86400) + "d ago"
    }

    Plasma5Support.DataSource {
        id: pollSource
        engine: "executable"
        connectedSources: ["/home/sheriff/.local/bin/lutris-query"]
        interval: 6000
        onNewData: function(sourceName, data) {
            var out = (data["stdout"] || "").trim()
            if (out !== "") {
                try {
                    var parsed = JSON.parse(out)
                    var list = parsed.games || []
                    var st = parsed.stats || {}

                    var mxG = 0.001
                    for (var i = 0; i < list.length; i++) {
                        if (list[i].playtime > mxG) mxG = list[i].playtime
                    }
                    list.sort(function(a, b) { return b.playtime - a.playtime })

                    var dList = st.days || []
                    var mxD = 0.001
                    for (var j = 0; j < dList.length; j++) {
                        if (dList[j].hours > mxD) mxD = dList[j].hours
                    }

                    root.totalHours = st.total_hours || 0
                    root.todayHours = st.today_hours || 0
                    root.weekHours = st.week_hours || 0
                    root.bestSession = st.best_session || 0
                    root.maxGameHours = mxG
                    root.maxDayHours = mxD
                    root.daysList = dList
                    root.runnersList = st.runners || []
                    root.gamesByTime = list
                } catch (e) {}
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 16
        implicitWidth: Kirigami.Units.gridUnit * 22
        implicitHeight: Kirigami.Units.gridUnit * 22

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.mediumSpacing

            // Header
            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    text: "Game Stats"
                    font.bold: true
                    Layout.fillWidth: true
                }
                PlasmaComponents3.Label {
                    text: "Total: " + root.formatPlaytime(root.totalHours)
                    color: Kirigami.Theme.highlightColor
                    font.bold: true
                }
            }

            // 3 Playnite-Style Metric Pills (Today / 7 Days / Best Session)
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                Repeater {
                    model: [
                        { title: "Today", val: root.formatPlaytime(root.todayHours) },
                        { title: "Last 7d", val: root.formatPlaytime(root.weekHours) },
                        { title: "Best Run", val: root.formatPlaytime(root.bestSession) }
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        height: metricCol.implicitHeight + Kirigami.Units.smallSpacing * 2
                        radius: 6
                        color: Qt.rgba(1, 1, 1, 0.05)
                        border.width: 1
                        border.color: Qt.rgba(1, 1, 1, 0.08)

                        ColumnLayout {
                            id: metricCol
                            anchors.centerIn: parent
                            spacing: 1
                            PlasmaComponents3.Label {
                                text: modelData.title
                                opacity: 0.65
                                font.pointSize: Kirigami.Theme.smallFont.pointSize - 1
                                Layout.alignment: Qt.AlignHCenter
                            }
                            PlasmaComponents3.Label {
                                text: modelData.val
                                font.bold: true
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }
            }

            // 7-Day Activity Bar Chart
            Rectangle {
                Layout.fillWidth: true
                height: Kirigami.Units.gridUnit * 5.5
                radius: 6
                color: Qt.rgba(0, 0, 0, 0.22)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.07)

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.smallSpacing
                    spacing: Kirigami.Units.smallSpacing

                    Repeater {
                        model: root.daysList
                        delegate: Item {
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 3

                                Item {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: Math.min(parent.width * 0.65, 18)
                                        radius: 3
                                        height: modelData.hours > 0
                                        ? Math.max(4, parent.height * (modelData.hours / root.maxDayHours))
                                        : 2
                                        color: modelData.hours > 0
                                        ? Kirigami.Theme.highlightColor
                                        : Qt.rgba(1, 1, 1, 0.12)
                                        Behavior on height { NumberAnimation { duration: 200 } }
                                    }
                                }

                                PlasmaComponents3.Label {
                                    text: modelData.label
                                    opacity: 0.7
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize - 1
                                    Layout.alignment: Qt.AlignHCenter
                                }
                            }

                            MouseArea {
                                id: barHover
                                anchors.fill: parent
                                hoverEnabled: true
                            }
                            PlasmaComponents3.ToolTip.text: modelData.date + ": " + root.formatPlaytime(modelData.hours)
                            PlasmaComponents3.ToolTip.visible: barHover.containsMouse
                        }
                    }
                }
            }

            // Runner Split Bar (Linux vs Wine vs Steam)
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: root.runnersList.length > 0 && root.totalHours > 0

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    clip: true
                    color: Qt.rgba(1, 1, 1, 0.08)

                    RowLayout {
                        anchors.fill: parent
                        spacing: 1
                        Repeater {
                            model: root.runnersList
                            delegate: Rectangle {
                                required property var modelData
                                required property int index
                                Layout.fillHeight: true
                                Layout.preferredWidth: Math.max(4, parent.width * (modelData.hours / Math.max(root.totalHours, 0.001)))
                                color: root.runnerColors[index % root.runnerColors.length]
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Kirigami.Units.mediumSpacing
                    Repeater {
                        model: root.runnersList
                        delegate: RowLayout {
                            required property var modelData
                            required property int index
                            spacing: 4
                            Rectangle {
                                width: 7; height: 7; radius: 3.5
                                color: root.runnerColors[index % root.runnerColors.length]
                            }
                            PlasmaComponents3.Label {
                                text: modelData.name + " " + Math.round((modelData.hours / Math.max(root.totalHours, 0.001)) * 100) + "%"
                                opacity: 0.75
                                font.pointSize: Kirigami.Theme.smallFont.pointSize - 1
                            }
                        }
                    }
                }
            }

            // Most Played Games List
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Kirigami.Units.smallSpacing
                clip: true
                model: root.gamesByTime

                delegate: ColumnLayout {
                    required property var modelData
                    width: ListView.view.width
                    spacing: 3

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 5
                        Rectangle {
                            visible: modelData.running
                            width: 7; height: 7; radius: 3.5
                            color: "#4ade80"
                        }
                        PlasmaComponents3.Label {
                            text: modelData.name
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        PlasmaComponents3.Label {
                            text: root.formatPlaytime(modelData.playtime) + "  •  " + (modelData.running ? "Playing" : root.formatAgo(modelData.lastplayed))
                            color: modelData.running ? "#4ade80" : Kirigami.Theme.textColor
                            opacity: modelData.running ? 1.0 : 0.75
                            font.pointSize: Kirigami.Theme.smallFont.pointSize
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 5
                        radius: 2.5
                        color: Qt.rgba(1, 1, 1, 0.1)

                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            color: modelData.running ? "#4ade80" : Kirigami.Theme.highlightColor
                            width: parent.width * Math.max(0.04, modelData.playtime / root.maxGameHours)
                        }
                    }
                }
            }
        }
    }
}
