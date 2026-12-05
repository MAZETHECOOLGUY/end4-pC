import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.modules.common

/**
 * High-performance wallpaper-dynamic Neumorphic tactile surface (Dark & Light mode).
 *
 * Optimization notes:
 * - Zero offscreen FBOs / zero MultiEffect blur passes.
 * - Extruded mode uses Qt 6 analytical SDF RectangularShadow (cached: false -> 0 VRAM textures).
 * - Inset/pressed mode uses a single pre-compiled analytical SDF fragment shader (neumorph_inset.frag.qsb).
 */
Item {
    id: root

    property real radius: NeumorphTheme.radiusCard
    property real elevation: 4.5
    property real insetDepth: 6.0
    property real insetBlur: 12.0
    property bool inset: false
    property bool pressed: false
    property bool hovered: false
    property bool active: false
    property bool accentBorder: false
    property color surfaceColor: isSunken
        ? NeumorphTheme.surfaceInset
        : (hovered ? NeumorphTheme.surfaceHover : NeumorphTheme.surface)

    default property alias content: contentContainer.data

    readonly property bool isSunken: inset || pressed
    property real effectiveElevation: isSunken ? 0 : elevation

    Behavior on effectiveElevation {
        NumberAnimation {
            duration: 160
            easing.type: Easing.OutCubic
        }
    }

    // Top-left soft highlight shadow (extruded state, analytical SDF, zero VRAM cache)
    RectangularShadow {
        anchors.fill: body
        visible: root.effectiveElevation > 0.1
        radius: root.radius
        blur: Math.max(1, root.effectiveElevation * 2.2)
        spread: 0.2
        offset: Qt.vector2d(-root.effectiveElevation * 0.78, -root.effectiveElevation * 0.78)
        color: NeumorphTheme.shadowLight
        opacity: Math.min(1.0, root.effectiveElevation / Math.max(0.5, root.elevation))
        cached: false
    }

    // Bottom-right soft drop shadow (extruded state, analytical SDF, zero VRAM cache)
    RectangularShadow {
        anchors.fill: body
        visible: root.effectiveElevation > 0.1
        radius: root.radius
        blur: Math.max(1, root.effectiveElevation * 2.5)
        spread: 0.35
        offset: Qt.vector2d(root.effectiveElevation * 0.92, root.effectiveElevation * 0.98)
        color: NeumorphTheme.shadowDark
        opacity: Math.min(1.0, root.effectiveElevation / Math.max(0.5, root.elevation))
        cached: false
    }

    // Main clay body
    ClippingRectangle {
        id: body
        anchors.fill: parent
        radius: root.radius
        color: root.surfaceColor

        Behavior on color {
            ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        // Concave (sunken) vs convex (raised) subtle directional matte gradient
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop {
                    position: 0.0
                    color: root.isSunken ? NeumorphTheme.concaveTopShade : NeumorphTheme.convexTopSheen
                }
                GradientStop {
                    position: 0.52
                    color: "transparent"
                }
                GradientStop {
                    position: 1.0
                    color: root.isSunken ? NeumorphTheme.concaveBottomSheen : NeumorphTheme.convexBottomShade
                }
            }
        }

        // Subtle wallpaper-accent cavity warmth when active & pressed-in (no outline glow)
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: NeumorphTheme.accentSoft
            opacity: (root.active && root.isSunken) ? 0.32 : 0.0
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
        }

        // Child content sits inside the cavity
        Item {
            id: contentContainer
            anchors.fill: parent
        }

        // Single-pass analytical SDF inset cavity shadow (zero FBOs, zero Gaussian blur passes)
        ShaderEffect {
            id: insetShader
            anchors.fill: parent
            opacity: root.isSunken ? 1.0 : 0.0
            visible: opacity > 0.01 && width > 2 && height > 2

            Behavior on opacity {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            property vector2d uSize: Qt.vector2d(width, height)
            property real uRadius: root.radius
            property real uDepth: root.insetDepth
            property real uBlur: root.insetBlur
            property color uDarkColor: NeumorphTheme.insetDarkShadow
            property color uLightColor: NeumorphTheme.insetLightShadow

            fragmentShader: Qt.resolvedUrl("shaders/neumorph_inset.frag.qsb")
        }

        // Crisp machined bevel rim
        Rectangle {
            anchors.fill: parent
            radius: root.radius
            color: "transparent"
            border.width: 1
            border.color: root.accentBorder
                ? NeumorphTheme.accentBorder
                : (root.isSunken ? NeumorphTheme.rimInset : NeumorphTheme.rimLight)

            Behavior on border.color {
                ColorAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
        }
    }
}
