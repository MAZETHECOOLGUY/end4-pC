import QtQuick
import qs.modules.common
import qs.modules.common.widgets

/**
 * High-performance 3D clay-embossed PNG icon renderer.
 * Uses a single-pass fragment shader (neumorph_icon.frag.qsb) with zero MultiEffect FBOs
 * to harmonize 3D clay icons with the wallpaper hue in both Dark & Light modes, plus
 * crisp Matugen accent tinting when active.
 */
Item {
    id: root

    property string iconName: ""
    property string fallbackSymbol: ""
    property real iconSize: 32
    property bool active: false
    property real inactiveOpacity: 0.90

    implicitWidth: iconSize
    implicitHeight: iconSize

    Image {
        id: clayImage
        anchors.centerIn: parent
        width: root.iconSize
        height: root.iconSize
        source: root.iconName.length > 0 ? NeumorphTheme.iconUrl(root.iconName) : ""
        sourceSize.width: Math.min(128, Math.round(root.iconSize * 2))
        sourceSize.height: Math.min(128, Math.round(root.iconSize * 2))
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        cache: true
        asynchronous: true
        visible: false
    }

    ShaderEffect {
        anchors.fill: clayImage
        visible: clayImage.status === Image.Ready
        opacity: root.active ? 1.0 : root.inactiveOpacity

        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
        }

        property variant uSource: clayImage
        property color uTintColor: root.active ? NeumorphTheme.accent : NeumorphTheme.iconBaseTint
        property real uTintStrength: root.active ? (NeumorphTheme.isDark ? 0.62 : 0.72) : (NeumorphTheme.isDark ? 0.24 : 0.34)
        property real uLightMode: NeumorphTheme.isDark ? 0.0 : 1.0
        property real uBrightness: root.active ? (NeumorphTheme.isDark ? 0.08 : -0.02) : 0.0

        fragmentShader: Qt.resolvedUrl("shaders/neumorph_icon.frag.qsb")
    }

    MaterialSymbol {
        anchors.centerIn: parent
        visible: clayImage.status !== Image.Ready && root.fallbackSymbol.length > 0
        text: root.fallbackSymbol
        iconSize: root.iconSize * 0.72
        color: root.active ? NeumorphTheme.accent : NeumorphTheme.textSecondary
    }
}
