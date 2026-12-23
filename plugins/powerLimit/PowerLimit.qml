import QtQuick
import Quickshell.Io
import qs.Common
import qs.Services
import qs.DCommon.Widgets
import qs.Modules.Plugins

// Quick settings tile for the power-limit command (files/power-limit.sh).
// Keep minimum, maximum and fallback in step with that script.
PluginComponent {
    id: root

    readonly property int minimum: 8
    readonly property int maximum: 70
    readonly property int fallback: 25
    readonly property var presets: [10, 15, 25, 40, 55, 70]

    readonly property string source: BatteryService.isPluggedIn ? "plugged" : "battery"
    readonly property int plugged: saved("plugged")
    readonly property int battery: saved("battery")
    readonly property int current: source === "plugged" ? plugged : battery

    signal refused

    function saved(name) {
        const watts = parseInt(config.content.match(new RegExp("^" + name + "=(\\d+)$", "m"))?.[1] ?? "");
        return watts >= minimum && watts <= maximum ? watts : fallback;
    }

    function apply(name, watts) {
        if (watts === saved(name))
            return;
        Proc.runCommand("power-limit-" + name, ["sh", "-c", 'exec pkexec power-limit set "$1" "$2" 2>&1', "sh", name, String(watts)], (output, code) => {
            if (code !== 0) {
                ToastService.showError("Power limit not changed", output.trim());
                root.refused();
            }
            config.reload();
        }, 0, 30000);
    }

    ccWidgetIcon: "speed"
    ccWidgetPrimaryText: "Power Limit"
    ccWidgetSecondaryText: source === "plugged" ? current + " W" : current + " W on battery"
    ccWidgetIsActive: current !== fallback
    ccWidgetIsToggle: false
    ccDetailHeight: 240

    FileView {
        id: config

        property string content: ""

        path: "/etc/power-limit.conf"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: content = text()
        onLoadFailed: content = ""
    }

    ccDetailContent: Component {
        Item {
            id: detail

            property real lastEnergy: -1
            property real lastTime: 0
            property int usage: -1

            Timer {
                interval: 1500
                running: true
                repeat: true
                triggeredOnStart: true
                onTriggered: energy.reload()
            }

            FileView {
                id: energy

                path: "/sys/class/powercap/intel-rapl:0/energy_uj"
                printErrors: false
                onLoaded: {
                    const value = parseInt(text());
                    const now = Date.now();
                    if (detail.lastEnergy >= 0 && value >= detail.lastEnergy && now > detail.lastTime)
                        detail.usage = Math.round((value - detail.lastEnergy) / (now - detail.lastTime) / 1000);
                    detail.lastEnergy = value;
                    detail.lastTime = now;
                }
            }

            Column {
                anchors.fill: parent
                anchors.margins: Theme.spacingM
                spacing: Theme.spacingM

                Repeater {
                    model: [
                        {
                            "name": "plugged",
                            "label": "Plugged in"
                        },
                        {
                            "name": "battery",
                            "label": "On battery"
                        }
                    ]

                    Column {
                        id: row

                        required property var modelData
                        readonly property int savedWatts: modelData.name === "plugged" ? root.plugged : root.battery
                        readonly property bool inUse: root.source === modelData.name

                        width: parent.width
                        spacing: Theme.spacingXS

                        Item {
                            width: parent.width
                            height: label.implicitHeight

                            StyledText {
                                id: label
                                text: row.modelData.label
                                color: row.inUse ? Theme.surfaceText : Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSizeMedium
                                font.weight: row.inUse ? Theme.fontWeightMedium : Font.Normal
                            }

                            StyledText {
                                anchors.right: parent.right
                                text: slider.value + " W"
                                color: label.color
                                font.pixelSize: Theme.fontSizeMedium
                            }
                        }

                        DSlider {
                            id: slider

                            width: parent.width
                            minimum: root.minimum
                            maximum: root.maximum
                            unit: " W"
                            showValue: false
                            value: row.savedWatts
                            onSliderValueChanged: newValue => {
                                value = newValue;
                                // the wheel and arrow keys send many small steps
                                if (!isDragging)
                                    settle.restart();
                            }
                            onSliderDragFinished: finalValue => {
                                settle.stop();
                                root.apply(row.modelData.name, finalValue);
                            }

                            Timer {
                                id: settle
                                interval: 400
                                onTriggered: root.apply(row.modelData.name, slider.value)
                            }

                            Connections {
                                target: row
                                function onSavedWattsChanged() {
                                    slider.value = row.savedWatts;
                                }
                            }

                            Connections {
                                target: root
                                function onRefused() {
                                    slider.value = row.savedWatts;
                                }
                            }
                        }
                    }
                }

                DButtonGroup {
                    width: parent.width
                    fillWidth: true
                    size: "small"
                    checkEnabled: false
                    model: root.presets.map(watts => String(watts))
                    currentIndex: root.presets.indexOf(root.current)
                    onSelectionChanged: (index, selected) => {
                        if (selected)
                            root.apply(root.source, root.presets[index]);
                    }
                }

                StyledText {
                    text: detail.usage >= 0 ? "Using " + detail.usage + " W of " + root.current + " W" : "Measuring…"
                    color: Theme.surfaceVariantText
                    font.pixelSize: Theme.fontSizeSmall
                }
            }
        }
    }
}
