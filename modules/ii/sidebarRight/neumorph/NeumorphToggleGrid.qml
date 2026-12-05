import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.models.quickToggles

/**
 * 2 (vertical rows) x 3 (horizontal columns) big dark neumorphic control tiles:
 * Row 1: Wi-Fi, Bluetooth, Keep Awake (Coffee)
 * Row 2: Night Light, Do Not Disturb, Audio/Mute
 * Right-click opens the corresponding in-sidebar dialog where available.
 */
Item {
    id: root

    signal openWifiDialog()
    signal openBluetoothDialog()
    signal openNightLightDialog()
    signal openAudioOutputDialog()

    implicitHeight: grid.implicitHeight

    NetworkToggle { id: networkModel }
    BluetoothToggle { id: bluetoothModel }
    IdleInhibitorToggle { id: coffeeModel }
    NightLightToggle { id: nightLightModel }
    NotificationToggle { id: notifModel }
    AudioToggle { id: audioModel }

    GridLayout {
        id: grid
        anchors.fill: parent
        columns: 3
        rows: 2
        columnSpacing: 11
        rowSpacing: 11

        // Row 1, Col 1: Wi-Fi
        NeumorphToggleTile {
            Layout.fillWidth: true
            iconName: "wifi"
            fallbackSymbol: networkModel.icon
            title: Translation.tr("Wi-Fi")
            subtitle: networkModel.toggled ? (Network.networkName || Translation.tr("On")) : Translation.tr("Off")
            active: networkModel.toggled
            hasMenu: true
            tooltipText: networkModel.tooltipText
            onTriggered: networkModel.mainAction()
            onAltTriggered: root.openWifiDialog()
        }

        // Row 1, Col 2: Bluetooth
        NeumorphToggleTile {
            Layout.fillWidth: true
            iconName: "bluetooth"
            fallbackSymbol: bluetoothModel.icon
            title: Translation.tr("Bluetooth")
            subtitle: bluetoothModel.toggled
                ? (BluetoothStatus.firstActiveDevice?.name ?? Translation.tr("On"))
                : Translation.tr("Off")
            active: bluetoothModel.toggled
            hasMenu: true
            tooltipText: bluetoothModel.tooltipText
            onTriggered: bluetoothModel.mainAction()
            onAltTriggered: root.openBluetoothDialog()
        }

        // Row 1, Col 3: Coffee (Keep Awake / Idle Inhibitor)
        NeumorphToggleTile {
            Layout.fillWidth: true
            iconName: "coffee"
            fallbackSymbol: "coffee"
            title: Translation.tr("Coffee")
            subtitle: coffeeModel.toggled ? Translation.tr("Awake") : Translation.tr("Idle")
            active: coffeeModel.toggled
            hasMenu: false
            tooltipText: coffeeModel.tooltipText
            onTriggered: coffeeModel.mainAction()
        }

        // Row 2, Col 1: Night Light
        NeumorphToggleTile {
            Layout.fillWidth: true
            iconName: "nightlight"
            fallbackSymbol: nightLightModel.icon
            title: Translation.tr("Night")
            subtitle: nightLightModel.toggled ? Translation.tr("Warm") : Translation.tr("Off")
            active: nightLightModel.toggled
            hasMenu: true
            tooltipText: nightLightModel.tooltipText
            onTriggered: nightLightModel.mainAction()
            onAltTriggered: root.openNightLightDialog()
        }

        // Row 2, Col 2: Do Not Disturb (active highlight when silent is ON)
        NeumorphToggleTile {
            Layout.fillWidth: true
            iconName: Notifications.silent ? "dnd" : "notifications"
            fallbackSymbol: Notifications.silent ? "notifications_paused" : "notifications_active"
            title: Translation.tr("DND")
            subtitle: Notifications.silent ? Translation.tr("Silent") : Translation.tr("Alerts")
            active: Notifications.silent
            hasMenu: false
            tooltipText: Translation.tr("Toggle Do Not Disturb")
            onTriggered: notifModel.mainAction()
        }

        // Row 2, Col 3: Audio / Mute
        NeumorphToggleTile {
            Layout.fillWidth: true
            iconName: audioModel.toggled ? "audio" : "audio_muted"
            fallbackSymbol: audioModel.icon
            title: Translation.tr("Audio")
            subtitle: audioModel.toggled
                ? `${Math.round((Audio.sink?.audio?.volume ?? 0) * 100)}%`
                : Translation.tr("Muted")
            active: audioModel.toggled
            hasMenu: true
            tooltipText: audioModel.tooltipText
            onTriggered: audioModel.mainAction()
            onAltTriggered: root.openAudioOutputDialog()
        }
    }

    component NeumorphToggleTile: Item {
        id: tile
        required property string iconName
        property string fallbackSymbol: ""
        required property string title
        property string subtitle: ""
        property bool active: false
        property bool hasMenu: false
        property string tooltipText: ""

        signal triggered()
        signal altTriggered()

        implicitHeight: 92
        scale: tileMa.pressed ? 0.975 : (tile.active ? 0.992 : 1.0)
        Behavior on scale {
            NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
        }

        NeumorphSurface {
            anchors.fill: parent
            radius: NeumorphTheme.radiusTile
            elevation: 5.2
            insetDepth: tileMa.pressed ? 7.5 : 6.0
            insetBlur: 13.0
            inset: tile.active
            pressed: tileMa.pressed
            hovered: tileMa.containsMouse
            active: tile.active
            accentBorder: false
            surfaceColor: (tile.active || tileMa.pressed)
                ? (tileMa.pressed ? NeumorphTheme.surfaceInsetDeep : NeumorphTheme.surfaceInset)
                : (tileMa.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)

            // Top-right recessed Matugen LED indicator pip
            Rectangle {
                anchors {
                    top: parent.top
                    right: parent.right
                    topMargin: tile.active ? 11 : 10
                    rightMargin: tile.active ? 9 : 10
                }
                width: tile.active ? 14 : 6
                height: 6
                radius: 3
                color: tile.active ? NeumorphTheme.accent : NeumorphTheme.ledInactive

                Behavior on width {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
                Behavior on color {
                    ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }

            // Subtle right-click menu indicator dot in bottom-right
            MaterialSymbol {
                visible: tile.hasMenu
                anchors {
                    bottom: parent.bottom
                    right: parent.right
                    bottomMargin: 7
                    rightMargin: 8
                }
                text: "more_horiz"
                iconSize: 13
                color: tileMa.containsMouse ? NeumorphTheme.textSecondary : NeumorphTheme.textMuted
                opacity: tileMa.containsMouse ? 0.9 : 0.45
            }

            ColumnLayout {
                anchors {
                    fill: parent
                    leftMargin: tile.active ? 13.5 : 12
                    rightMargin: tile.active ? 10.5 : 12
                    topMargin: tile.active ? 9.5 : 8
                    bottomMargin: tile.active ? 9.5 : 11
                }
                spacing: 1

                Behavior on anchors.leftMargin { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                Behavior on anchors.topMargin { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                NeumorphIcon {
                    Layout.alignment: Qt.AlignLeft
                    iconName: tile.iconName
                    fallbackSymbol: tile.fallbackSymbol
                    iconSize: 36
                    active: tile.active
                }

                Item { Layout.fillHeight: true }

                StyledText {
                    Layout.fillWidth: true
                    text: tile.title
                    font.family: Appearance.font.family.main
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: tile.active ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    Layout.rightMargin: tile.hasMenu ? 14 : 0
                    text: tile.subtitle
                    font.family: Appearance.font.family.main
                    font.pixelSize: 11
                    color: tile.active ? NeumorphTheme.accent : NeumorphTheme.textMuted
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: tileMa
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton && tile.hasMenu) {
                    tile.altTriggered()
                } else if (mouse.button === Qt.LeftButton) {
                    tile.triggered()
                }
            }
        }

        StyledToolTip {
            text: tile.tooltipText
            extraVisibleCondition: tileMa.containsMouse && tile.tooltipText.length > 0
        }
    }
}
