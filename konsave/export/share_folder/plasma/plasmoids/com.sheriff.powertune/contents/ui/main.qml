import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root
    preferredRepresentation: fullRepresentation

    property int powerPct: 50
    property bool gameMode: false
    property int currentHz: 60
    property string batWatt: "--"
    property string dgpuState: "--"
    property bool isDragging: false
    property bool pendingApply: false

    readonly property int liveSustained: Math.round(10 + powerPct * 22 / 100)
    readonly property int liveBurst: Math.round(14 + powerPct * 31 / 100)
    readonly property int liveTemp: Math.round(70 + powerPct * 15 / 100)
    readonly property string liveProfile: powerPct >= 67 ? "Perf" : (powerPct >= 34 ? "Balanced" : "Quiet")

    Plasma5Support.DataSource {
        id: pollSource
        engine: "executable"
        connectedSources: ["/usr/local/bin/powertune --poll"]
        interval: 2500
        onNewData: function(sourceName, data) {
            var out = (data["stdout"] || "").trim()
            if (out !== "") {
                var p = out.split("|")
                if (p.length >= 5) {
                    if (!root.isDragging && !root.pendingApply) {
                        var pct = parseInt(p[0])
                        if (!isNaN(pct)) root.powerPct = pct
                            root.gameMode = (p[1] === "1")
                    }
                    root.batWatt = p[2]
                    root.dgpuState = p[3]
                    var hz = parseInt(p[4])
                    if (!isNaN(hz)) root.currentHz = hz
                }
            }
        }
    }

    Plasma5Support.DataSource {
        id: exec
        engine: "executable"
        connectedSources: []
        onNewData: function(sourceName, data) {
            if (sourceName.indexOf("sudo /usr/local/bin/powertune ") !== -1) {
                root.pendingApply = false
            }
            disconnectSource(sourceName)
        }
        function run(cmd) { connectSource(cmd + " # " + Date.now()) }
    }

    Timer {
        id: applyTimer
        interval: 250
        onTriggered: {
            if (!root.isDragging) {
                root.pendingApply = true
                exec.run("sudo /usr/local/bin/powertune " + root.powerPct)
            }
        }
    }

    fullRepresentation: Item {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 18
        Layout.minimumHeight: Kirigami.Units.gridUnit * 10
        implicitWidth: Kirigami.Units.gridUnit * 20
        implicitHeight: Kirigami.Units.gridUnit * 11

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Kirigami.Units.largeSpacing
            spacing: Kirigami.Units.mediumSpacing

            RowLayout {
                Layout.fillWidth: true
                PlasmaComponents3.Label {
                    text: "Powertune • " + root.liveProfile
                    font.bold: true
                    Layout.fillWidth: true
                }
                PlasmaComponents3.Label {
                    text: root.batWatt + "  |  3050: " + root.dgpuState
                    opacity: 0.75
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                PlasmaComponents3.Slider {
                    id: slider
                    Layout.fillWidth: true
                    from: 0; to: 100; stepSize: 5
                    onMoved: {
                        root.powerPct = Math.round(value)
                        if (!pressed) applyTimer.restart()
                    }
                    onPressedChanged: {
                        root.isDragging = pressed
                        if (!pressed) {
                            applyTimer.stop()
                            root.pendingApply = true
                            exec.run("sudo /usr/local/bin/powertune " + root.powerPct)
                        }
                    }
                }

                Binding {
                    target: slider
                    property: "value"
                    value: root.powerPct
                    when: !slider.pressed && !applyTimer.running
                }

                PlasmaComponents3.Label {
                    text: root.liveSustained + "W sustained (" + root.liveBurst + "W burst) • " + root.liveTemp + "°C max"
                    opacity: 0.8
                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            // Sliding Capsule Switches
            RowLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.largeSpacing

                PlasmaComponents3.Switch {
                    id: hzSwitch
                    text: "144 Hz"
                    Layout.fillWidth: true
                    onToggled: {
                        var next = checked ? "1920x1080@144" : "1920x1080@60"
                        root.currentHz = checked ? 144 : 60
                        exec.run("kscreen-doctor output.eDP-1.mode." + next)
                    }
                }

                Binding {
                    target: hzSwitch
                    property: "checked"
                    value: root.currentHz >= 120
                    when: !hzSwitch.down
                }

                PlasmaComponents3.Switch {
                    id: gameSwitch
                    text: "Game Boost"
                    Layout.fillWidth: true
                    onToggled: {
                        root.gameMode = checked
                        var flag = checked ? "on" : "off"
                        var dnd = checked ? "true" : "false"
                        var baloo = checked ? "suspend" : "resume"
                        exec.run("sudo /usr/local/bin/powertune game " + flag +
                        " && qdbus6 org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.DBus.Properties.Set org.freedesktop.Notifications Inhibited " + dnd +
                        " && (balooctl6 " + baloo + " 2>/dev/null || true)")
                    }
                }

                Binding {
                    target: gameSwitch
                    property: "checked"
                    value: root.gameMode
                    when: !gameSwitch.down
                }
            }
        }
    }
}
