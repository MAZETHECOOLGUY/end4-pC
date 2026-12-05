import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarRight.bluetoothDevices
import qs.modules.ii.sidebarRight.nightLight
import qs.modules.ii.sidebarRight.volumeMixer
import qs.modules.ii.sidebarRight.wifiNetworks

/**
 * Full dark-mode Neumorphic Right Sidebar (3rd selectable variant).
 * Hybrid matte dark charcoal surfaces + dynamic Matugen wallpaper accents.
 *
 * Layout budget:
 * - Header (~10%)
 * - 2x3 Big Control Grid (~18%)
 * - Compact Media Card + Sliders (~21%)
 * - Tabbed Notifications / Calendar / To-Do / Timer (strictly <= 42% height)
 * - Bottom Recessed Action Capsule (~6%)
 */
Item {
    id: root

    property int sidebarWidth: Appearance.sizes.sidebarWidth
    property bool showAudioOutputDialog: false
    property bool showAudioInputDialog: false
    property bool showBluetoothDialog: false
    property bool showNightLightDialog: false
    property bool showWifiDialog: false

    implicitHeight: shellBackground.implicitHeight
    implicitWidth: shellBackground.implicitWidth

    Connections {
        target: GlobalStates
        function onRequestBluetoothDialog() {
            if (!BluetoothStatus.available) return
            root.showBluetoothDialog = true
            GlobalStates.sidebarRightOpen = true
        }
        function onSidebarRightOpenChanged() {
            if (!GlobalStates.sidebarRightOpen) {
                root.showWifiDialog = false
                root.showBluetoothDialog = false
                root.showAudioOutputDialog = false
                root.showAudioInputDialog = false
                root.showNightLightDialog = false
            }
        }
    }

    StyledRectangularShadow {
        target: shellBackground
    }

    // Outer dark matte neumorphic shell
    Rectangle {
        id: shellBackground
        anchors.fill: parent
        implicitHeight: parent.height - Appearance.sizes.hyprlandGapsOut * 2
        implicitWidth: root.sidebarWidth - Appearance.sizes.hyprlandGapsOut * 2
        radius: NeumorphTheme.radiusShell
        color: NeumorphTheme.shellBg
        border.width: 1
        border.color: NeumorphTheme.rimLight

        // Subtle inner top-to-bottom depth wash on outer shell
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: NeumorphTheme.convexTopSheen }
                GradientStop { position: 0.5; color: "transparent" }
                GradientStop { position: 1.0; color: NeumorphTheme.convexBottomShade }
            }
        }

        ColumnLayout {
            id: mainColumn
            anchors {
                fill: parent
                margins: 12
            }
            spacing: 11

            // 1. Reference-inspired Date/Time + Uptime Header with Reload/Settings/Power
            NeumorphHeader {
                Layout.fillWidth: true
            }

            // 2. 2 (vertical) x 3 (horizontal) Big Control Tiles
            NeumorphToggleGrid {
                Layout.fillWidth: true
                onOpenWifiDialog: root.showWifiDialog = true
                onOpenBluetoothDialog: root.showBluetoothDialog = true
                onOpenNightLightDialog: root.showNightLightDialog = true
                onOpenAudioOutputDialog: root.showAudioOutputDialog = true
            }

            // 3. Compact Media Card with square cover art + peanut-shaped control
            NeumorphMediaCard {
                Layout.fillWidth: true
            }

            // 4. Neumorphic Volume & Brightness Sliders
            NeumorphSliders {
                Layout.fillWidth: true
            }

            // 5. Combined Notifications + Calendar/To-Do/Timer card (strictly <= 42% of sidebar height)
            NeumorphTabbedCard {
                maxSectionHeight: Math.round(shellBackground.height * 0.42)
            }

            // Absorbs extra vertical space on tall monitors (1440p/4K) while keeping
            // the tabbed card <= 42% and pinning the bottom capsule cleanly
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                Layout.preferredHeight: 0
            }

            // 6. Bottom recessed action capsule (Screenshot + Color Picker)
            NeumorphBottomCapsule {
                Layout.fillWidth: true
            }
        }
    }

    // Existing in-sidebar dialogs triggered by right-clicking controls
    ToggleDialog {
        shownPropertyString: "showAudioOutputDialog"
        dialog: VolumeDialog { isSink: true }
    }
    ToggleDialog {
        shownPropertyString: "showAudioInputDialog"
        dialog: VolumeDialog { isSink: false }
    }
    ToggleDialog {
        shownPropertyString: "showBluetoothDialog"
        dialog: BluetoothDialog {}
        onShownChanged: {
            const adapter = Bluetooth.defaultAdapter
            if (!adapter) return
            if (!shown) {
                adapter.discovering = false
            } else {
                adapter.enabled = true
                adapter.discovering = true
            }
        }
    }
    ToggleDialog {
        shownPropertyString: "showNightLightDialog"
        dialog: NightLightDialog {}
    }
    ToggleDialog {
        shownPropertyString: "showWifiDialog"
        dialog: WifiDialog {}
        onShownChanged: {
            if (!shown) return
            Network.enableWifi()
            Network.rescanWifi()
        }
    }

    component ToggleDialog: Loader {
        id: toggleDialogLoader
        required property string shownPropertyString
        property alias dialog: toggleDialogLoader.sourceComponent
        readonly property bool shown: root[shownPropertyString]
        anchors.fill: parent
        z: 80

        onShownChanged: if (shown) toggleDialogLoader.active = true
        active: shown
        onActiveChanged: {
            if (active && item) {
                item.show = true
                item.forceActiveFocus()
            }
        }
        Connections {
            target: toggleDialogLoader.item
            function onDismiss() {
                toggleDialogLoader.item.show = false
                root[toggleDialogLoader.shownPropertyString] = false
            }
            function onVisibleChanged() {
                if (toggleDialogLoader.item && !toggleDialogLoader.item.visible && !root[toggleDialogLoader.shownPropertyString])
                    toggleDialogLoader.active = false
            }
        }
    }
}
