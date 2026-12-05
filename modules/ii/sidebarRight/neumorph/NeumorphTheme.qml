pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.functions

/**
 * Wallpaper-dynamic 60-30-10 Neumorphic Theme supporting both Dark & Light modes.
 *
 * 60% Dominant Base:     Wallpaper-tinted matte neutral shell & primary card clay (never dead black)
 * 30% Secondary Clay:    Elevated interactive tiles, recessed cavities, and hue-matched dual shadows
 * 10% Focal Accents:     Crisp Matugen primary/tertiary highlights on active states & key indicators
 */
Singleton {
    id: root

    readonly property bool isDark: Appearance.m3colors.darkmode

    // Helper: creates a balanced matte clay color carrying the wallpaper's hue & controlled chroma
    function clayTone(baseCol, tintCol, targetL, satFactor, minSat, maxSat) {
        const blended = ColorUtils.mix(baseCol, tintCol, 0.74)
        const c = Qt.color(blended)
        const hue = c.hslHue >= 0 ? c.hslHue : Qt.color(tintCol).hslHue
        const sat = Math.max(minSat, Math.min(maxSat, c.hslSaturation * satFactor))
        return Qt.hsla(hue >= 0 ? hue : 0.62, sat, targetL, 1.0)
    }

    // -------------------------------------------------------------------------
    // 60% DOMINANT BASE (matte wallpaper-infused neutral shell & card base)
    // -------------------------------------------------------------------------
    readonly property color shellBg: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainerLow, Appearance.m3colors.m3primaryContainer, 0.135, 1.15, 0.08, 0.24)
        : clayTone(Appearance.m3colors.m3surfaceContainerLow, Appearance.m3colors.m3primaryContainer, 0.875, 0.72, 0.04, 0.14)

    readonly property color surface: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainer, Appearance.m3colors.m3primaryContainer, 0.165, 1.10, 0.07, 0.22)
        : clayTone(Appearance.m3colors.m3surfaceContainer, Appearance.m3colors.m3surface, 0.905, 0.65, 0.03, 0.12)

    // -------------------------------------------------------------------------
    // 30% SECONDARY STRUCTURAL CLAY (elevated tiles + sunken cavities + shadows)
    // -------------------------------------------------------------------------
    readonly property color surfaceRaised: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainerHigh, Appearance.m3colors.m3secondaryContainer, 0.205, 1.18, 0.09, 0.26)
        : clayTone(Appearance.m3colors.m3surfaceContainerLowest, Appearance.m3colors.m3secondaryContainer, 0.942, 0.55, 0.02, 0.10)

    readonly property color surfaceHover: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainerHighest, Appearance.m3colors.m3secondaryContainer, 0.238, 1.15, 0.09, 0.26)
        : clayTone("#ffffff", Appearance.m3colors.m3secondaryContainer, 0.968, 0.45, 0.01, 0.08)

    readonly property color surfaceInset: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainerLowest, Appearance.m3colors.m3primaryContainer, 0.105, 1.25, 0.10, 0.28)
        : clayTone(Appearance.m3colors.m3surfaceContainerHigh, Appearance.m3colors.m3secondaryContainer, 0.832, 0.85, 0.05, 0.16)

    readonly property color surfaceInsetDeep: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainerLowest, Appearance.m3colors.m3primaryContainer, 0.082, 1.20, 0.08, 0.26)
        : clayTone(Appearance.m3colors.m3surfaceContainerHighest, Appearance.m3colors.m3secondaryContainer, 0.795, 0.90, 0.05, 0.18)

    // Hue-harmonized dual directional neumorphic shadows (extruded)
    readonly property color shadowLight: isDark
        ? ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3primary, "#ffffff", 0.35), 0.105)
        : Qt.rgba(1.0, 1.0, 1.0, 0.88)

    readonly property color shadowDark: isDark
        ? ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3surfaceContainerLowest, "#000000", 0.35), 0.76)
        : ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3onSurface, Appearance.m3colors.m3primary, 0.72), 0.17)

    // Inset cavity shader shadow colors
    readonly property color insetDarkShadow: isDark
        ? ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3surfaceContainerLowest, "#000000", 0.25), 0.88)
        : ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3onSurface, Appearance.m3colors.m3primary, 0.68), 0.24)

    readonly property color insetLightShadow: isDark
        ? ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3primary, "#ffffff", 0.30), 0.145)
        : Qt.rgba(1.0, 1.0, 1.0, 0.88)

    // Specular machined bevel rims
    readonly property color rimLight: isDark
        ? ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3primary, "#ffffff", 0.28), 0.11)
        : Qt.rgba(1.0, 1.0, 1.0, 0.72)

    readonly property color rimInset: isDark
        ? ColorUtils.applyAlpha(ColorUtils.mix(Appearance.m3colors.m3primary, "#ffffff", 0.20), 0.05)
        : ColorUtils.applyAlpha(Appearance.m3colors.m3onSurface, 0.06)

    readonly property color pillOutline: isDark
        ? ColorUtils.applyAlpha(Appearance.m3colors.m3onSurfaceVariant, 0.24)
        : ColorUtils.applyAlpha(Appearance.m3colors.m3onSurfaceVariant, 0.28)

    // Sculpted peanut transport gradient stops
    readonly property color peanutTopLeft: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainerHighest, Appearance.m3colors.m3secondaryContainer, 0.23, 1.12, 0.08, 0.24)
        : clayTone("#ffffff", Appearance.m3colors.m3surface, 0.96, 0.45, 0.01, 0.08)

    readonly property color peanutBottomRight: isDark
        ? clayTone(Appearance.m3colors.m3surfaceContainer, Appearance.m3colors.m3primaryContainer, 0.155, 1.10, 0.07, 0.22)
        : clayTone(Appearance.m3colors.m3surfaceContainerHigh, Appearance.m3colors.m3secondaryContainer, 0.865, 0.65, 0.03, 0.12)

    // Surface directional sheen stops
    readonly property color convexTopSheen: isDark ? Qt.rgba(1, 1, 1, 0.045) : Qt.rgba(1, 1, 1, 0.48)
    readonly property color convexBottomShade: isDark ? Qt.rgba(0, 0, 0, 0.14) : ColorUtils.applyAlpha(Appearance.m3colors.m3onSurface, 0.045)
    readonly property color concaveTopShade: isDark ? Qt.rgba(0, 0, 0, 0.30) : ColorUtils.applyAlpha(Appearance.m3colors.m3onSurface, 0.075)
    readonly property color concaveBottomSheen: isDark ? Qt.rgba(1, 1, 1, 0.055) : Qt.rgba(1, 1, 1, 0.55)

    // -------------------------------------------------------------------------
    // 10% VIVID ACCENT FOCAL POINTS & CONTRAST TYPOGRAPHY
    // -------------------------------------------------------------------------
    readonly property color accent: Appearance.colors.colPrimary
    readonly property color accentSecondary: Appearance.colors.colTertiary
    readonly property color onAccent: Appearance.colors.colOnPrimary
    readonly property color accentSoft: ColorUtils.transparentize(Appearance.colors.colPrimary, isDark ? 0.89 : 0.86)
    readonly property color accentBorder: ColorUtils.transparentize(Appearance.colors.colPrimary, isDark ? 0.68 : 0.60)
    readonly property color accentGlow: ColorUtils.transparentize(Appearance.colors.colPrimary, 0.68)

    // Subtle wallpaper-tinted base for inactive 3D clay icons
    readonly property color iconBaseTint: isDark
        ? ColorUtils.mix(Appearance.m3colors.m3onSurfaceVariant, Appearance.m3colors.m3secondary, 0.65)
        : ColorUtils.mix(Appearance.m3colors.m3onSurfaceVariant, Appearance.m3colors.m3primary, 0.72)

    readonly property color textPrimary: Appearance.m3colors.m3onSurface
    readonly property color textSecondary: Appearance.m3colors.m3onSurfaceVariant
    readonly property color textMuted: ColorUtils.transparentize(Appearance.m3colors.m3onSurfaceVariant, isDark ? 0.38 : 0.32)
    readonly property color ledInactive: isDark ? Qt.rgba(1, 1, 1, 0.13) : ColorUtils.applyAlpha(Appearance.m3colors.m3onSurface, 0.14)

    // Radii
    readonly property int radiusShell: 26
    readonly property int radiusCard: 20
    readonly property int radiusTile: 18
    readonly property int radiusControl: 14
    readonly property int radiusPill: 999

    function iconUrl(name) {
        return `file://${Directories.assetsPath}/icons/neumorph/${name}.png`
    }
}
