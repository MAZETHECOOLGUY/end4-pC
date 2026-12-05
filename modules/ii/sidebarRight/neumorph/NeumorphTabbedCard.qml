import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarRight.todo
import qs.modules.ii.sidebarRight.pomodoro

/**
 * Unified dark neumorphic tabbed card for Notifications, Calendar, To-Do, and Timer.
 * Strictly capped below 50% of sidebar height (default <=42%) via maxSectionHeight.
 */
NeumorphSurface {
    id: root

    property real maxSectionHeight: 360
    property int currentTab: 0 // 0: Notifications, 1: Calendar, 2: To-Do, 3: Timer

    readonly property var tabs: [
        { id: "notifications", label: Translation.tr("Notifs"), icon: "notifications", symbol: "notifications" },
        { id: "calendar",      label: Translation.tr("Calendar"), icon: "calendar", symbol: "calendar_month" },
        { id: "todo",          label: Translation.tr("To-Do"), icon: "todo", symbol: "done_outline" },
        { id: "timer",         label: Translation.tr("Timer"), icon: "timer", symbol: "schedule" }
    ]

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumHeight: 160
    Layout.maximumHeight: Math.max(180, root.maxSectionHeight)

    radius: NeumorphTheme.radiusCard
    elevation: 5

    ColumnLayout {
        anchors {
            fill: parent
            margins: 10
        }
        spacing: 8

        // Recessed pill tab bar with animated raised Matugen-accented active pill
        NeumorphSurface {
            id: tabTrack
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            inset: true
            radius: 13
            surfaceColor: NeumorphTheme.surfaceInsetDeep

            readonly property real slotWidth: (width - 6) / root.tabs.length

            // Sliding raised indicator pill
            NeumorphSurface {
                id: activeIndicator
                y: 3
                x: 3 + root.currentTab * tabTrack.slotWidth
                width: tabTrack.slotWidth
                height: parent.height - 6
                radius: 10
                elevation: 2.8
                active: true
                accentBorder: false
                surfaceColor: NeumorphTheme.surfaceRaised

                Behavior on x {
                    NumberAnimation {
                        duration: 210
                        easing.type: Easing.OutCubic
                    }
                }
            }

            RowLayout {
                anchors {
                    fill: parent
                    margins: 3
                }
                spacing: 0

                Repeater {
                    model: root.tabs
                    delegate: Item {
                        required property int index
                        required property var modelData
                        readonly property bool selected: root.currentTab === index

                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            NeumorphIcon {
                                iconName: modelData.icon
                                fallbackSymbol: modelData.symbol
                                iconSize: 16
                                active: selected
                                inactiveOpacity: 0.72
                            }

                            StyledText {
                                text: modelData.label
                                font.family: Appearance.font.family.main
                                font.pixelSize: 11
                                font.weight: selected ? Font.DemiBold : Font.Normal
                                color: selected ? NeumorphTheme.textPrimary : NeumorphTheme.textMuted
                            }

                            // Compact unread count dot/badge on Notifications tab
                            Rectangle {
                                visible: index === 0 && Notifications.list.length > 0
                                implicitWidth: Math.max(15, countLabel.implicitWidth + 6)
                                implicitHeight: 15
                                radius: 7.5
                                color: selected ? NeumorphTheme.accent : NeumorphTheme.surfaceRaised

                                StyledText {
                                    id: countLabel
                                    anchors.centerIn: parent
                                    text: Notifications.list.length > 99 ? "99+" : `${Notifications.list.length}`
                                    font.family: Appearance.font.family.monospace
                                    font.pixelSize: 9
                                    font.weight: Font.Bold
                                    color: selected ? NeumorphTheme.onAccent : NeumorphTheme.textSecondary
                                }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.currentTab = index
                        }
                    }
                }
            }
        }

        // Recessed content area
        NeumorphSurface {
            Layout.fillWidth: true
            Layout.fillHeight: true
            inset: true
            radius: 15
            surfaceColor: NeumorphTheme.surfaceInset

            ClippingRectangle {
                anchors {
                    fill: parent
                    margins: 6
                }
                radius: 11
                color: "transparent"

                StackLayout {
                    id: tabStack
                    anchors.fill: parent
                    currentIndex: root.currentTab

                    // Tab 0: Notifications
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        NotificationListView {
                            id: notifView
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                bottom: notifFooter.top
                                bottomMargin: 6
                            }
                            clip: true
                            popup: false
                        }

                        // Compact empty state
                        Column {
                            anchors.centerIn: notifView
                            visible: Notifications.list.length === 0
                            spacing: 6

                            NeumorphIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                iconName: "notifications"
                                fallbackSymbol: "notifications_none"
                                iconSize: 38
                                inactiveOpacity: 0.55
                            }

                            StyledText {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Translation.tr("All caught up")
                                font.family: Appearance.font.family.main
                                font.pixelSize: 12
                                color: NeumorphTheme.textMuted
                            }
                        }

                        // Compact bottom action row for notifications
                        RowLayout {
                            id: notifFooter
                            anchors {
                                left: parent.left
                                right: parent.right
                                bottom: parent.bottom
                            }
                            height: 28
                            spacing: 8

                            MiniActionPill {
                                iconName: Notifications.silent ? "dnd" : "notifications"
                                fallbackSymbol: Notifications.silent ? "notifications_paused" : "notifications_active"
                                label: Notifications.silent ? Translation.tr("Silent") : Translation.tr("Active")
                                active: Notifications.silent
                                onClicked: Notifications.silent = !Notifications.silent
                            }

                            StyledText {
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignHCenter
                                text: Notifications.list.length === 1
                                    ? Translation.tr("1 notification")
                                    : Translation.tr("%1 notifications").arg(Notifications.list.length)
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: 10
                                color: NeumorphTheme.textMuted
                            }

                            MiniActionPill {
                                fallbackSymbol: "delete_sweep"
                                label: Translation.tr("Clear")
                                enabled: Notifications.list.length > 0
                                opacity: enabled ? 1.0 : 0.4
                                onClicked: Notifications.discardAllNotifications()
                            }
                        }
                    }

                    // Tab 1: Compact Neumorph Calendar (lazy-loaded on demand for minimal idle item count)
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Loader {
                            anchors.fill: parent
                            active: root.currentTab === 1
                            sourceComponent: NeumorphCalendar {}
                        }
                    }

                    // Tab 2: Existing To-Do Widget
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Loader {
                            anchors.fill: parent
                            active: root.currentTab === 2
                            sourceComponent: TodoWidget {}
                        }
                    }

                    // Tab 3: Existing Pomodoro / Timer Widget
                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true

                        Loader {
                            anchors.fill: parent
                            active: root.currentTab === 3
                            sourceComponent: PomodoroWidget {}
                        }
                    }
                }
            }
        }
    }

    component MiniActionPill: Item {
        id: pill
        property string iconName: ""
        property string fallbackSymbol: ""
        property string label: ""
        property bool active: false
        signal clicked()

        implicitWidth: pillRow.implicitWidth + 16
        implicitHeight: 26

        NeumorphSurface {
            anchors.fill: parent
            radius: 13
            elevation: 2.0
            pressed: pillMa.pressed
            hovered: pillMa.containsMouse
            active: pill.active
            surfaceColor: pillMa.pressed ? NeumorphTheme.surfaceInset : NeumorphTheme.surfaceRaised

            RowLayout {
                id: pillRow
                anchors.centerIn: parent
                spacing: 4

                NeumorphIcon {
                    visible: pill.iconName.length > 0
                    iconName: pill.iconName
                    fallbackSymbol: pill.fallbackSymbol
                    iconSize: 14
                    active: pill.active
                }

                MaterialSymbol {
                    visible: pill.iconName.length === 0 && pill.fallbackSymbol.length > 0
                    text: pill.fallbackSymbol
                    iconSize: 14
                    color: pill.active ? NeumorphTheme.accent : NeumorphTheme.textSecondary
                }

                StyledText {
                    text: pill.label
                    font.family: Appearance.font.family.main
                    font.pixelSize: 10
                    font.weight: Font.Medium
                    color: pill.active ? NeumorphTheme.accent : NeumorphTheme.textSecondary
                }
            }
        }

        MouseArea {
            id: pillMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pill.clicked()
        }
    }
}
