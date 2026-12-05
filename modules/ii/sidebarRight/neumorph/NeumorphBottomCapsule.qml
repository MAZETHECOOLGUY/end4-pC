import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

/**
 * Bottom recessed action capsule directly inspired by the sunken bottom bar
 * in the reference design:
 * - Left: Wide debossed capsule for Screenshot Region Snip
 * - Right: Raised circular tactile button for Color Picker
 */
NeumorphSurface {
    id: root

    implicitHeight: 58
    radius: 29
    elevation: 5

    Timer {
        id: regionDelayTimer
        interval: 90
        repeat: false
        onTriggered: GlobalStates.regionSelectorOpen = true
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: 8
            rightMargin: 8
            topMargin: 7
            bottomMargin: 7
        }
        spacing: 10

        // Wide recessed capsule well (inspired by the reference's sunken "upload" capsule)
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            NeumorphSurface {
                anchors.fill: parent
                radius: height / 2
                inset: true
                hovered: snipMa.containsMouse
                active: snipMa.pressed
                surfaceColor: snipMa.pressed
                    ? NeumorphTheme.surfaceInsetDeep
                    : (snipMa.containsMouse
                        ? ColorUtils.mix(NeumorphTheme.surfaceInset, NeumorphTheme.surface, 0.55)
                        : NeumorphTheme.surfaceInset)

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 9

                    NeumorphIcon {
                        iconName: "screenshot"
                        fallbackSymbol: "screenshot_region"
                        iconSize: 22
                        active: snipMa.containsMouse || snipMa.pressed
                    }

                    StyledText {
                        text: Translation.tr("Screenshot")
                        font.family: Appearance.font.family.expressive
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        font.letterSpacing: 0.4
                        color: snipMa.containsMouse ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary
                    }
                }
            }

            MouseArea {
                id: snipMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    GlobalStates.sidebarRightOpen = false
                    regionDelayTimer.restart()
                }
            }

            StyledToolTip {
                text: Translation.tr("Snip screen region")
                extraVisibleCondition: snipMa.containsMouse
            }
        }

        // Right circular raised button: Color Picker
        Item {
            Layout.preferredWidth: 44
            Layout.preferredHeight: 44

            NeumorphSurface {
                anchors.fill: parent
                radius: 22
                elevation: 3.5
                pressed: pickerMa.pressed
                hovered: pickerMa.containsMouse
                active: pickerMa.pressed
                surfaceColor: pickerMa.pressed
                    ? NeumorphTheme.surfaceInset
                    : (pickerMa.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)

                NeumorphIcon {
                    anchors.centerIn: parent
                    iconName: "colorpicker"
                    fallbackSymbol: "colorize"
                    iconSize: 24
                    active: pickerMa.containsMouse || pickerMa.pressed
                }
            }

            MouseArea {
                id: pickerMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    GlobalStates.sidebarRightOpen = false
                    Quickshell.execDetached(["hyprpicker", "-a"])
                }
            }

            StyledToolTip {
                text: Translation.tr("Pick color (#RRGGBB)")
                extraVisibleCondition: pickerMa.containsMouse
            }
        }
    }
}
