pragma ComponentBehavior: Bound
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Quickshell

Item { // Window
    id: root
    property var toplevel
    property var windowAddresses: HyprlandData.addresses
    property var windowByAddress: HyprlandData.windowByAddress
    property var windowData
    property var monitorData
    property var scale
    property bool restrictToWorkspace: true
    property real widthRatio: {
        const widgetWidth = widgetMonitor.transform & 1 ? widgetMonitor.height : widgetMonitor.width;
        const monitorWidth = monitorData.transform & 1 ? monitorData.height : monitorData.width;
        return (widgetWidth * monitorData.scale) / (monitorWidth * widgetMonitor.scale);
    }
    property real heightRatio: {
        const widgetHeight = widgetMonitor.transform & 1 ? widgetMonitor.width : widgetMonitor.height;
        const monitorHeight = monitorData.transform & 1 ? monitorData.width : monitorData.height;
        return (widgetHeight * monitorData.scale) / (monitorHeight * widgetMonitor.scale);
    }
    property real initX: {
        if (singleTiled) return xOffset;
        return (windowData?.at[0] - (monitorData?.x ?? 0) - monitorData?.reserved[0]) * widthRatio * root.scale + xOffset;
    }

    property real initY: {
        if (singleTiled) return yOffset;
        return Math.max((windowData?.at[1] - (monitorData?.y ?? 0) - monitorData?.reserved[1]) * heightRatio * root.scale, 0) + yOffset;
    }
    property real xOffset: 0
    property real yOffset: 0
    property var widgetMonitor
    property int widgetMonitorId: widgetMonitor.id
    property real workspaceWidth: 0
    property real workspaceHeight: 0

    property real tiledCount: {
        if (!windowData || windowData.floating || windowData.fullscreen) return 0;
        const wsId = windowData.workspace?.id;
        if (!wsId) return 0;
        let count = 0;
        for (const addr of root.windowAddresses) {
            const w = root.windowByAddress[addr];
            if (w && w.workspace?.id === wsId && !w.floating && !w.fullscreen) count++;
        }
        return count;
    }
    property bool singleTiled: tiledCount === 1

    property var targetWindowWidth: {
        if (singleTiled && root.workspaceWidth > 0) {
            return root.workspaceWidth;
        }
        return windowData?.size[0] * scale * widthRatio;
    }
    property var targetWindowHeight: {
        if (singleTiled && root.workspaceHeight > 0) {
            return root.workspaceHeight;
        }
        return windowData?.size[1] * scale * heightRatio;
    }
    property bool hovered: false
    property bool pressed: false
    property bool dragging: false

    property bool centerIcons: Config.options.overview.centerIcons
    property real iconGapRatio: 0.06
    property real iconToWindowRatio: centerIcons ? 0.35 : 0.15
    property real xwaylandIndicatorToIconRatio: 0.35
    property real iconToWindowRatioCompact: 0.6
    property string iconPath: SystemAppearance.iconPath(AppSearch.guessIcon(windowData?.class), "image-missing")
    property bool compactMode: Appearance.font.pixelSize.smaller * 4 > targetWindowHeight || Appearance.font.pixelSize.smaller * 4 > targetWindowWidth

    property bool indicateXWayland: windowData?.xwayland ?? false

    x: initX
    y: initY
    width: targetWindowWidth
    height: targetWindowHeight
    opacity: windowData.monitor == widgetMonitorId ? 1 : 0.4

    property real topLeftRadius
    property real topRightRadius
    property real bottomLeftRadius
    property real bottomRightRadius

    Behavior on x {
        enabled: !root.Drag.active && !root.dragging
        NumberAnimation {
            duration: Appearance.animation.elementMoveEnter.duration
            easing.type: Appearance.animation.elementMoveEnter.type
            easing.bezierCurve: Appearance.animation.elementMoveEnter.bezierCurve
        }
    }
    Behavior on y {
        enabled: !root.Drag.active && !root.dragging
        NumberAnimation {
            duration: Appearance.animation.elementMoveEnter.duration
            easing.type: Appearance.animation.elementMoveEnter.type
            easing.bezierCurve: Appearance.animation.elementMoveEnter.bezierCurve
        }
    }
    Behavior on width {
        NumberAnimation {
            duration: Appearance.animation.elementMoveEnter.duration
            easing.type: Appearance.animation.elementMoveEnter.type
            easing.bezierCurve: Appearance.animation.elementMoveEnter.bezierCurve
        }
    }
    Behavior on height {
        NumberAnimation {
            duration: Appearance.animation.elementMoveEnter.duration
            easing.type: Appearance.animation.elementMoveEnter.type
            easing.bezierCurve: Appearance.animation.elementMoveEnter.bezierCurve
        }
    }

    // Lightweight icons-only tile (no ScreencopyView capture, no OpacityMask FBO)
    Rectangle {
        id: windowTile
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomRightRadius: root.bottomRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        color: pressed ? Appearance.colors.colLayer2Active :
            hovered ? Appearance.colors.colLayer2Hover :
            Appearance.colors.colLayer2
        border.color: hovered
            ? Appearance.colors.colPrimary
            : ColorUtils.transparentize(Appearance.m3colors.m3outline, 0.72)
        border.width: 1

        Image {
            id: windowIcon
            property real baseSize: Math.min(root.targetWindowWidth, root.targetWindowHeight)
            anchors {
                top: root.centerIcons ? undefined : parent.top
                left: root.centerIcons ? undefined : parent.left
                centerIn: root.centerIcons ? parent : undefined
                margins: baseSize * root.iconGapRatio
            }
            property real iconSize: Math.max(16, baseSize * (root.compactMode ? root.iconToWindowRatioCompact : root.iconToWindowRatio))
            source: root.iconPath
            asynchronous: true
            cache: true
            width: iconSize
            height: iconSize
            sourceSize: Qt.size(Math.round(iconSize), Math.round(iconSize))
        }
    }
}