import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarRight.neumorph

SidebarPop {
    id: root

    readonly property bool neumorph: Config.options.sidebar.quickToggles.style === "neumorph"

    property string icon: "apps"
    property string title: ""
    property string subtitle: ""
    property var decoShape: MaterialShape.Shape.Cookie9Sided
    property color colContainer: Appearance.colors.colPrimaryContainer
    property color colOnContainer: Appearance.colors.colOnPrimaryContainer
    property color colAccent: Appearance.colors.colPrimary
    property color colOnAccent: Appearance.colors.colOnPrimary
    property bool live: false

    signal clicked()

    implicitHeight: 112

    // Raised/pressed-in neumorphic clay surface when Neumorph style is active
    NeumorphSurface {
        visible: root.neumorph
        anchors.fill: parent
        radius: NeumorphTheme.radiusCard
        elevation: 5.0
        insetDepth: mouse.pressed ? 7.0 : 5.5
        insetBlur: 12.0
        inset: root.live
        pressed: mouse.pressed
        hovered: mouse.containsMouse
        active: root.live
        surfaceColor: (root.live || mouse.pressed)
            ? NeumorphTheme.surfaceInset
            : (mouse.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)
    }

    ClippingRectangle {
        id: card
        anchors.fill: parent
        radius: root.neumorph ? NeumorphTheme.radiusCard : Appearance.rounding.large
        color: root.neumorph
            ? "transparent"
            : (mouse.containsMouse ? ColorUtils.mix(root.colContainer, root.colAccent, 0.88) : root.colContainer)

        Behavior on color {
            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        // Subtle watermark shape in Neumorph mode, bold M3 shape in Classic/Android
        MaterialShape {
            shape: root.decoShape
            implicitSize: 118
            color: root.neumorph ? NeumorphTheme.accent : root.colAccent
            opacity: root.neumorph ? (NeumorphTheme.isDark ? 0.08 : 0.11) : 0.9
            anchors.right: parent.right
            anchors.rightMargin: -34
            anchors.top: parent.top
            anchors.topMargin: -34
        }

        // Recessed tactile icon well in top-right (Neumorph mode)
        NeumorphSurface {
            id: iconWell
            visible: root.neumorph
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 12
            anchors.topMargin: 12
            width: 44
            height: 44
            radius: 14
            inset: true
            insetDepth: 3.5
            insetBlur: 7.0
            surfaceColor: NeumorphTheme.surfaceInsetDeep

            MaterialSymbol {
                anchors.centerIn: parent
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                text: root.icon
                fill: 1
                iconSize: 24
                color: NeumorphTheme.accent
            }
        }

        MaterialSymbol {
            visible: !root.neumorph
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.top: parent.top
            anchors.topMargin: 12
            text: root.icon
            fill: 1
            iconSize: 30
            color: root.colOnAccent
        }

        Rectangle {
            visible: root.live
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: 14
            width: root.neumorph ? 14 : 10
            height: root.neumorph ? 6 : 10
            radius: root.neumorph ? 3 : 5
            color: root.neumorph ? NeumorphTheme.accent : root.colAccent
        }

        ColumnLayout {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 14
            }
            spacing: 1

            StyledText {
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: Appearance.font.pixelSize.larger
                font.weight: Font.DemiBold
                color: root.neumorph ? NeumorphTheme.textPrimary : root.colOnContainer
                elide: Text.ElideRight
            }

            StyledText {
                Layout.fillWidth: true
                text: root.subtitle
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.neumorph ? NeumorphTheme.textSecondary : root.colOnContainer
                opacity: root.neumorph ? 1.0 : 0.7
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.clicked()
        }
    }
}
