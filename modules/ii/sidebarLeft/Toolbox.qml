pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarLeft.toolbox
import qs.modules.ii.sidebarRight.neumorph
import QtQuick
import QtQuick.Layouts

Item {
    id: root

    property real padding: 6
    property string toastText: ""
    property bool toastVisible: false
    readonly property bool neumorph: Config.options.sidebar.quickToggles.style === "neumorph"

    readonly property string activeTab: {
        const t = Persistent.states.toolbox.tab
        return (t === "encoders") ? "encoders" : "calc"
    }

    readonly property var tabs: [
        { key: "calc", icon: "calculate", label: Translation.tr("Calculator") },
        { key: "encoders", icon: "code", label: Translation.tr("Encoders & Gen") }
    ]

    function selectTab(key) {
        Persistent.states.toolbox.tab = key
        Qt.callLater(() => root.focusActiveTool())
    }

    function focusActiveTool() {
        if (root.activeTab === "calc") {
            calcTool.focusInput()
        } else {
            encodersTool.focusInput()
        }
    }

    onFocusChanged: (focus) => {
        if (focus) Qt.callLater(() => root.focusActiveTool())
    }

    Connections {
        target: ToolboxService
        function onCopied(label) {
            root.toastText = label || Translation.tr("Copied")
            root.toastVisible = true
            toastTimer.restart()
        }
    }

    Timer {
        id: toastTimer
        interval: 1400
        repeat: false
        onTriggered: root.toastVisible = false
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: 8

        // Top segmented tool switcher
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: root.tabs
                delegate: RippleButton {
                    id: tabBtn
                    required property var modelData
                    readonly property bool selected: root.activeTab === modelData.key

                    Layout.fillWidth: true
                    implicitHeight: 36
                    buttonRadius: root.neumorph ? 12 : Appearance.rounding.small
                    colBackground: root.neumorph
                        ? "transparent"
                        : (selected ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2)
                    colBackgroundHover: root.neumorph
                        ? "transparent"
                        : (selected ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer2Hover)
                    colRipple: root.neumorph
                        ? "transparent"
                        : (selected ? Appearance.colors.colPrimaryContainerActive : Appearance.colors.colLayer2Active)
                    onClicked: root.selectTab(modelData.key)

                    NeumorphSurface {
                        visible: root.neumorph
                        anchors.fill: parent
                        z: -1
                        radius: 12
                        elevation: 2.8
                        insetDepth: 4.0
                        insetBlur: 8.0
                        inset: tabBtn.selected
                        pressed: tabBtn.down
                        hovered: tabBtn.hovered
                        active: tabBtn.selected
                        surfaceColor: (tabBtn.selected || tabBtn.down)
                            ? NeumorphTheme.surfaceInset
                            : (tabBtn.hovered ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)
                    }

                    contentItem: RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        MaterialSymbol {
                            text: tabBtn.modelData.icon
                            iconSize: 18
                            fill: tabBtn.selected ? 1 : 0
                            color: root.neumorph
                                ? (tabBtn.selected ? NeumorphTheme.accent : NeumorphTheme.textSecondary)
                                : (tabBtn.selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1)
                        }
                        StyledText {
                            text: tabBtn.modelData.label
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: tabBtn.selected ? Font.DemiBold : Font.Normal
                            color: root.neumorph
                                ? (tabBtn.selected ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary)
                                : (tabBtn.selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1)
                        }
                    }
                }
            }
        }

        // Active tool stack
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            CalculatorTool {
                id: calcTool
                anchors.fill: parent
                visible: root.activeTab === "calc"
            }

            EncodersTool {
                id: encodersTool
                anchors.fill: parent
                visible: root.activeTab === "encoders"
            }
        }
    }

    // Floating copy toast
    Rectangle {
        z: 10
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: 16
        }
        implicitWidth: toastRow.implicitWidth + 20
        implicitHeight: toastRow.implicitHeight + 10
        radius: Appearance.rounding.full
        color: Appearance.colors.colPrimary
        opacity: root.toastVisible ? 1 : 0
        visible: opacity > 0
        scale: root.toastVisible ? 1.0 : 0.9

        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

        RowLayout {
            id: toastRow
            anchors.centerIn: parent
            spacing: 5

            MaterialSymbol {
                text: "check"
                iconSize: 15
                color: Appearance.colors.colOnPrimary
            }
            StyledText {
                text: root.toastText
                font.pixelSize: Appearance.font.pixelSize.smaller
                font.weight: Font.DemiBold
                color: Appearance.colors.colOnPrimary
            }
        }
    }
}
