import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

/**
 * Reference-inspired minimalist date/time header with twin uptime pill badges
 * and 3 raised circular neumorphic action buttons (Reload, Settings, Power).
 */
NeumorphSurface {
    id: root

    implicitHeight: 98
    radius: NeumorphTheme.radiusCard
    elevation: 5

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 18
            rightMargin: 14
            topMargin: 12
            bottomMargin: 12
        }
        spacing: 12

        // Left: Clean geometric Date + Time stack (reference 9/08 + 6 PM aesthetic)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: -2

            StyledText {
                text: Qt.locale().toString(DateTime.clock.date, "M/dd")
                font.family: Appearance.font.family.expressive
                font.pixelSize: 25
                font.weight: Font.DemiBold
                font.letterSpacing: 1.0
                color: NeumorphTheme.textPrimary
            }

            StyledText {
                text: DateTime.time
                font.family: Appearance.font.family.expressive
                font.pixelSize: 20
                font.weight: Font.Light
                font.letterSpacing: 1.2
                color: NeumorphTheme.textSecondary
            }
        }

        // Right: Outlined twin micro-pill uptime badge + 3 raised circular tactile buttons
        ColumnLayout {
            Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
            spacing: 10

            // Outlined micro-badge inspired by the reference's "R 24" pill
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 4

                Rectangle {
                    implicitWidth: upBadgeText.implicitWidth + 12
                    implicitHeight: 20
                    radius: 10
                    color: "transparent"
                    border.width: 1
                    border.color: NeumorphTheme.pillOutline

                    StyledText {
                        id: upBadgeText
                        anchors.centerIn: parent
                        text: "UP"
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: NeumorphTheme.accent
                    }
                }

                Rectangle {
                    implicitWidth: uptimeText.implicitWidth + 14
                    implicitHeight: 20
                    radius: 10
                    color: "transparent"
                    border.width: 1
                    border.color: NeumorphTheme.pillOutline

                    StyledText {
                        id: uptimeText
                        anchors.centerIn: parent
                        text: DateTime.uptime
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: 10
                        color: NeumorphTheme.textSecondary
                    }
                }
            }

            // 3 raised circular tactile buttons: Reload, Settings, Power
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: 10

                HeaderCircleButton {
                    iconName: "reload"
                    fallbackSymbol: "restart_alt"
                    tooltipText: WM.compositor === "niri"
                        ? Translation.tr("Reload Niri & Quickshell")
                        : Translation.tr("Reload Hyprland & Quickshell")
                    onClicked: {
                        if (WM.compositor === "niri") {
                            Quickshell.execDetached(["niri", "msg", "action", "reload-config"])
                        } else {
                            Quickshell.execDetached(["hyprctl", "reload"])
                        }
                        Quickshell.reload(true)
                    }
                }

                HeaderCircleButton {
                    iconName: "settings"
                    fallbackSymbol: "settings"
                    active: GlobalStates.settingsOpen
                    tooltipText: Translation.tr("Settings")
                    onClicked: {
                        GlobalStates.sidebarRightOpen = false
                        GlobalStates.settingsOpen = !GlobalStates.settingsOpen
                    }
                }

                HeaderCircleButton {
                    iconName: "power"
                    fallbackSymbol: "mode_off_on"
                    tooltipText: Translation.tr("Session")
                    onClicked: {
                        GlobalStates.sidebarRightOpen = false
                        GlobalStates.sessionOpen = true
                    }
                }
            }
        }
    }

    component HeaderCircleButton: Item {
        id: btn
        required property string iconName
        property string fallbackSymbol: ""
        property string tooltipText: ""
        property bool active: false
        signal clicked()

        implicitWidth: 36
        implicitHeight: 36

        NeumorphSurface {
            anchors.fill: parent
            radius: width / 2
            elevation: 3.5
            inset: btn.active
            pressed: ma.pressed
            hovered: ma.containsMouse
            active: btn.active
            surfaceColor: (btn.active || ma.pressed) ? NeumorphTheme.surfaceInset : (ma.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)

            NeumorphIcon {
                anchors.centerIn: parent
                iconName: btn.iconName
                fallbackSymbol: btn.fallbackSymbol
                iconSize: 22
                active: btn.active
            }
        }

        MouseArea {
            id: ma
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }

        StyledToolTip {
            text: btn.tooltipText
            extraVisibleCondition: ma.containsMouse && btn.tooltipText.length > 0
        }
    }
}
