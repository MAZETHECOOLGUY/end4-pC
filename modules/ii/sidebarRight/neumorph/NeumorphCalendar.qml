import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "../calendar/calendar_layout.js" as CalendarLayout

/**
 * Compact dark-neumorphic month calendar sized to fit cleanly inside the <=42% tabbed card.
 */
Item {
    id: root

    property int monthShift: 0
    readonly property var viewingDate: CalendarLayout.getDateInXMonthsTime(monthShift)
    readonly property var calendarLayout: CalendarLayout.getCalendarLayout(viewingDate, monthShift === 0)

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: event => {
            if (event.angleDelta.y > 0) root.monthShift--
            else if (event.angleDelta.y < 0) root.monthShift++
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            leftMargin: 6
            rightMargin: 6
            topMargin: 2
            bottomMargin: 2
        }
        spacing: 4

        // Compact month header + nav pills
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            NeumorphSurface {
                Layout.preferredHeight: 26
                Layout.preferredWidth: monthTitle.implicitWidth + 22
                radius: 13
                elevation: 2.5
                pressed: monthMa.pressed
                hovered: monthMa.containsMouse
                active: root.monthShift !== 0
                surfaceColor: monthMa.pressed ? NeumorphTheme.surfaceInset : NeumorphTheme.surfaceRaised

                StyledText {
                    id: monthTitle
                    anchors.centerIn: parent
                    text: `${root.monthShift !== 0 ? "• " : ""}${root.viewingDate.toLocaleDateString(Qt.locale(), "MMMM yyyy")}`
                    font.family: Appearance.font.family.main
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                    color: root.monthShift !== 0 ? NeumorphTheme.accent : NeumorphTheme.textPrimary
                }

                MouseArea {
                    id: monthMa
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.monthShift = 0
                }
            }

            Item { Layout.fillWidth: true }

            NavCircle {
                symbol: "chevron_left"
                onClicked: root.monthShift--
            }
            NavCircle {
                symbol: "chevron_right"
                onClicked: root.monthShift++
            }
        }

        // Weekday headers
        RowLayout {
            Layout.fillWidth: true
            spacing: 2
            Repeater {
                model: CalendarLayout.weekDays
                delegate: Item {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 18

                    StyledText {
                        anchors.centerIn: parent
                        text: Translation.tr(modelData.day)
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                        color: modelData.today === 1 ? NeumorphTheme.accent : NeumorphTheme.textMuted
                    }
                }
            }
        }

        // 6 compact week rows
        Repeater {
            model: 6
            delegate: RowLayout {
                required property int index
                readonly property int weekIdx: index
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 2

                Repeater {
                    model: 7
                    delegate: Item {
                        required property int index
                        readonly property var cell: root.calendarLayout[weekIdx][index]
                        readonly property bool isToday: cell.today === 1
                        readonly property bool isCurrentMonth: cell.today === 0

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.maximumHeight: 28

                        NeumorphSurface {
                            visible: isToday
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 2, 28)
                            height: Math.min(parent.height, 24)
                            radius: 8
                            elevation: 2.0
                            active: true
                            accentBorder: true
                            surfaceColor: NeumorphTheme.surfaceRaised
                        }

                        StyledText {
                            anchors.centerIn: parent
                            text: cell.day
                            font.family: Appearance.font.family.numbers
                            font.pixelSize: 11
                            font.weight: isToday ? Font.Bold : Font.Normal
                            color: isToday
                                ? NeumorphTheme.accent
                                : (isCurrentMonth ? NeumorphTheme.textPrimary : NeumorphTheme.textMuted)
                            opacity: isCurrentMonth || isToday ? 1.0 : 0.42
                        }
                    }
                }
            }
        }
    }

    component NavCircle: Item {
        id: nav
        required property string symbol
        signal clicked()

        Layout.preferredWidth: 26
        Layout.preferredHeight: 26

        NeumorphSurface {
            anchors.fill: parent
            radius: 13
            elevation: 2.5
            pressed: navMa.pressed
            hovered: navMa.containsMouse
            surfaceColor: navMa.pressed ? NeumorphTheme.surfaceInset : NeumorphTheme.surfaceRaised

            MaterialSymbol {
                anchors.centerIn: parent
                text: nav.symbol
                iconSize: 16
                color: navMa.containsMouse ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary
            }
        }

        MouseArea {
            id: navMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: nav.clicked()
        }
    }
}
