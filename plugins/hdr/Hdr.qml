import QtQuick
import Quickshell.Hyprland
import qs.Common
import qs.Modules.Plugins

// Quick settings switch for HDR on the laptop screen. The work is done by toggle_hdr() in hypr/screens.lua.
PluginComponent {
    id: root

    readonly property var panel: Hyprland.monitors.values.find(m => m.name === "eDP-1") ?? null
    readonly property bool on: (panel?.lastIpcObject?.colorManagementPreset ?? "").startsWith("hdr")

    ccWidgetIcon: on ? "hdr_on" : "hdr_off"
    ccWidgetPrimaryText: "HDR"
    ccWidgetSecondaryText: !panel ? "Laptop screen is off" : on ? "On, laptop screen" : "Off, laptop screen"
    ccWidgetIsActive: on

    onCcWidgetToggled: {
        if (!panel)
            return;
        Hyprland.dispatch("toggle_hdr()");
        refresh.restart();
    }

    Component.onCompleted: Hyprland.refreshMonitors()

    // the screen takes a moment to switch
    Timer {
        id: refresh
        interval: 400
        onTriggered: Hyprland.refreshMonitors()
    }
}
