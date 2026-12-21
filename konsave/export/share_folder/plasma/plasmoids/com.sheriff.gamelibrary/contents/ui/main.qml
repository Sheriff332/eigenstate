import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation

    property var allGames: []
    property var filteredGames: []
    property string searchQuery: ""
    property string sortMode: "recent" // recent | top | az

    function rebuildFilter() {
        var q = root.searchQuery.trim().toLowerCase()
        var out = []
        for (var i = 0; i < root.allGames.length; i++) {
            var g = root.allGames[i]
            if (q === "" || g.name.toLowerCase().indexOf(q) !== -1 || g.runner.toLowerCase().indexOf(q) !== -1) {
                out.push(g)
            }
        }
        if (root.sortMode === "top") {
            out.sort(function(a, b) { return b.playtime - a.playtime })
        } else if (root.sortMode === "az") {
            out.sort(function(a, b) { return a.name.localeCompare(b.name) })
        } else {
            out.sort(function(a, b) {
                if (a.running !== b.running) return a.running ? -1 : 1
                    return b.lastplayed - a.lastplayed
            })
        }
        root.filteredGames = out
    }

    onSearchQueryChanged: rebuildFilter()
    onSortModeChanged: rebuildFilter()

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
                    root.allGames = parsed.games || []
                    root.rebuildFilter()
                } catch (e) {}
            }
        }
    }

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            disconnectSource(sourceName)
        }
        function run(cmd) { connectSource(cmd + " # " + Date.now()) }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        Layout.minimumHeight: Kirigami.Units.gridUnit * 18
        implicitWidth: Kirigami.Units.gridUnit * 16
        implicitHeight: Kirigami.Units.gridUnit * 32

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.smallSpacing

            // Compact Header
            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    text: "Library (" + root.filteredGames.length + ")"
                    font.bold: true
                    Layout.fillWidth: true
                }
                PlasmaComponents3.ToolButton {
                    text: root.sortMode === "recent" ? "Recent" : (root.sortMode === "top" ? "Top" : "A-Z")
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    onClicked: {
                        if (root.sortMode === "recent") root.sortMode = "top"
                            else if (root.sortMode === "top") root.sortMode = "az"
                                else root.sortMode = "recent"
                    }
                }
                PlasmaComponents3.ToolButton {
                    icon.name: "net.lutris.Lutris"
                    PlasmaComponents3.ToolTip.text: "Open Lutris"
                    PlasmaComponents3.ToolTip.visible: hovered
                    onClicked: exec.run("nohup lutris >/dev/null 2>&1 &")
                }
            }

            // Compact Search Bar
            PlasmaComponents3.TextField {
                id: searchField
                Layout.fillWidth: true
                placeholderText: "Search games..."
                clearButtonShown: true
                onTextChanged: root.searchQuery = text
            }

            // Vertical Responsive Cover Grid (1 column when narrow, wraps if widened!)
            GridView {
                id: grid
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                readonly property int cols: Math.max(1, Math.floor(width / (Kirigami.Units.gridUnit * 11)))
                cellWidth: Math.floor(width / cols)
                cellHeight: Math.round(cellWidth * 1.32)
                model: root.filteredGames

                delegate: Item {
                    required property var modelData
                    width: grid.cellWidth
                    height: grid.cellHeight

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: Kirigami.Units.smallSpacing / 2
                        radius: Kirigami.Units.smallSpacing
                        color: Qt.rgba(0, 0, 0, 0.35)
                        border.width: (cardMouse.containsMouse || modelData.running) ? 2 : 1
                        border.color: modelData.running
                        ? "#4ade80"
                        : (cardMouse.containsMouse ? Kirigami.Theme.highlightColor : Qt.rgba(1, 1, 1, 0.14))

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Image {
                            anchors.fill: parent
                            anchors.margins: 2
                            source: modelData.cover
                            fillMode: Image.PreserveAspectCrop
                            visible: modelData.cover !== ""
                            asynchronous: true
                        }

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Kirigami.Units.iconSizes.huge
                            height: width
                            source: "applications-games"
                            visible: modelData.cover === ""
                            opacity: 0.6
                        }

                        // RUNNING pill badge
                        Rectangle {
                            visible: modelData.running
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: Kirigami.Units.smallSpacing
                            radius: height / 2
                            width: runRow.implicitWidth + Kirigami.Units.smallSpacing * 2
                            height: runRow.implicitHeight + 4
                            color: Qt.rgba(0, 0, 0, 0.78)
                            border.width: 1
                            border.color: "#4ade80"

                            RowLayout {
                                id: runRow
                                anchors.centerIn: parent
                                spacing: 4
                                Rectangle { width: 6; height: 6; radius: 3; color: "#4ade80" }
                                PlasmaComponents3.Label {
                                    text: cardMouse.containsMouse ? "FOCUS" : "RUNNING"
                                    font.bold: true
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize - 1
                                    color: "#4ade80"
                                }
                            }
                        }

                        // Bottom title gradient
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 2
                            height: titleCol.implicitHeight + Kirigami.Units.smallSpacing * 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: "transparent" }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.9) }
                            }

                            ColumnLayout {
                                id: titleCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: Kirigami.Units.smallSpacing
                                spacing: 0

                                PlasmaComponents3.Label {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    font.bold: true
                                    elide: Text.ElideRight
                                    color: "#ffffff"
                                }
                                PlasmaComponents3.Label {
                                    text: modelData.runner
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    opacity: 0.75
                                    color: "#ffffff"
                                }
                            }
                        }

                        MouseArea {
                            id: cardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.running) {
                                    var safeName = modelData.name.replace(/"/g, '\\"')
                                    var safeSlug = modelData.slug.replace(/"/g, '\\"')
                                    exec.run("bash -c 'WID=$(kdotool search --name \"" + safeName + "\" | head -n1); " +
                                    "[ -z \"$WID\" ] && WID=$(kdotool search --class \"" + safeSlug + "\" | head -n1); " +
                                    "if [ -n \"$WID\" ]; then kdotool windowactivate \"$WID\"; else nohup lutris lutris:rungameid/" + modelData.id + " >/dev/null 2>&1 & fi'")
                                } else {
                                    exec.run("nohup lutris lutris:rungameid/" + modelData.id + " >/dev/null 2>&1 &")
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
