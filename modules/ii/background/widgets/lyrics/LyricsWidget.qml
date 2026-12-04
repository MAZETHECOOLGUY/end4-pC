pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas
import qs.modules.ii.background.widgets

/*
 * Floating transparent desktop lyrics widget.
 * Renders persistent per-line synced lyrics from LyricsService with
 * GPU-accelerated scale/opacity transitions, smooth cubic-bezier scrolling,
 * soft top/bottom edge fade, and free-form drag resizing.
 */
AbstractBackgroundWidget {
    id: root

    configEntryName: "lyrics"
    hoverEnabled: true
    needsColText: (root.configEntry.color ?? "") === ""

    readonly property real minWidth: 180
    readonly property real minHeight: 90
    readonly property real maxWidth: Math.max(400, root.scaledScreenWidth - 40)
    readonly property real maxHeight: Math.max(300, root.scaledScreenHeight - 40)

    property real boxWidth: root.configEntry.width ?? 520
    property real boxHeight: root.configEntry.height ?? 320
    property real resizeStartHeight: -1
    readonly property bool resizing: resizeStartHeight >= 0

    implicitWidth: boxWidth
    implicitHeight: boxHeight

    readonly property bool hasActiveLyrics: LyricsService.playing && LyricsService.synced
    readonly property bool unlocked: !Config.options.background.widgetsLocked
    readonly property bool showHoverOutline: root.unlocked && (root.containsMouse || root.dragging || root.resizing || root.selected)

    // Completely hide (including input hit-testing via visible: opacity > 0)
    // when locked and idle; stay hoverable/movable when unlocked.
    opacity: (GlobalStates.screenLocked && !visibleWhenLocked)
        ? 0
        : ((!root.hasActiveLyrics && !root.unlocked) ? 0 : 1)

    readonly property string fontFamily: root.configEntry.fontFamily || "YS Display"
    readonly property real fontScale: root.configEntry.fontScale ?? 1.0
    readonly property bool textShadow: root.configEntry.shadow ?? true
    readonly property int textAlignment: ({
        left: Text.AlignLeft,
        right: Text.AlignRight
    })[root.configEntry.alignment] ?? Text.AlignHCenter

    readonly property color textColor: {
        const c = root.configEntry.color ?? ""
        if (c === "") return root.colText
        if (c.startsWith("#") || c === "white" || c === "black") return c
        return Appearance.getColorFromName(c)
    }

    // Adapt visible line radius to widget height: 3, 5, or 7 lines
    readonly property int visibleRadius: {
        if (root.boxHeight < 165) return 1
        if (root.boxHeight < 250) return 2
        return 3
    }
    readonly property int visibleLineCount: visibleRadius * 2 + 1

    readonly property real activeFontSize: {
        const byHeight = root.boxHeight / (root.visibleLineCount * 1.65 + 1.0)
        const byWidth = root.boxWidth / 15.5
        return Math.round(Math.max(13, Math.min(72, Math.min(byHeight, byWidth) * root.fontScale)))
    }
    readonly property real lineSpacing: Math.round(Math.max(6, Math.min(24, root.activeFontSize * 0.45)))

    property real targetTrackY: 0
    property bool trackScrollAnimated: false
    property bool pendingInitialSnap: true

    function updateTrackPosition(animate) {
        const count = linesRepeater.count
        if (count === 0) return
        const rawIdx = LyricsService.activeIndex
        const idx = Math.max(0, Math.min(count - 1, rawIdx < 0 ? 0 : rawIdx))
        const item = linesRepeater.itemAt(idx)
        if (!item) return
        const nextY = Math.round(lyricsMaskContainer.height / 2 - (item.y + item.height / 2))
        root.trackScrollAnimated = animate
        root.targetTrackY = nextY
    }

    function resizeBy(dx, dy, startWidth) {
        if (root.resizeStartHeight < 0)
            root.resizeStartHeight = root.boxHeight
        root.boxWidth = Math.round(Math.max(root.minWidth, Math.min(root.maxWidth, startWidth + dx)))
        root.boxHeight = Math.round(Math.max(root.minHeight, Math.min(root.maxHeight, root.resizeStartHeight + dy)))
    }

    function commitSize() {
        if (root.resizeStartHeight < 0) return
        root.resizeStartHeight = -1
        root.configEntry.width = root.boxWidth
        root.configEntry.height = root.boxHeight
        root.boxWidth = Qt.binding(() => root.configEntry.width ?? 520)
        root.boxHeight = Qt.binding(() => root.configEntry.height ?? 320)
    }

    Connections {
        target: LyricsService
        function onLyricsLinesChanged() {
            root.pendingInitialSnap = true
            Qt.callLater(() => root.updateTrackPosition(false))
        }
        function onActiveIndexChanged() {
            const snap = root.pendingInitialSnap
            if (LyricsService.activeIndex >= 0)
                root.pendingInitialSnap = false
            Qt.callLater(() => root.updateTrackPosition(!snap))
        }
    }

    Component.onCompleted: Qt.callLater(() => root.updateTrackPosition(false))

    // Subtle outline shown ONLY on hover/drag/resize while widgets are unlocked
    Rectangle {
        id: hoverOutline
        anchors.fill: parent
        radius: Appearance.rounding?.large ?? 20
        color: ColorUtils.transparentize(root.textColor, 0.94)
        border.width: 1
        border.color: ColorUtils.transparentize(root.textColor, 0.65)
        opacity: root.showHoverOutline ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
        }

        // Minimal idle hint so you can locate/resize the widget when nothing is playing
        RowLayout {
            anchors.centerIn: parent
            spacing: 6
            visible: !root.hasActiveLyrics
            opacity: 0.75

            MaterialSymbol {
                text: "lyrics"
                iconSize: 18
                color: root.textColor
            }
            Text {
                text: Translation.tr("Lyrics")
                font.family: root.fontFamily
                font.pixelSize: 14
                font.weight: Font.Medium
                color: root.textColor
            }
        }
    }

    // Transparent floating lyrics viewport with shadow + soft edge fade
    Item {
        id: lyricsViewport
        anchors.fill: parent
        anchors.margins: 12
        opacity: root.hasActiveLyrics ? 1 : 0
        visible: opacity > 0

        Behavior on opacity {
            NumberAnimation { duration: 320; easing.type: Easing.OutCubic }
        }

        layer.enabled: root.textShadow
        layer.effect: DropShadow {
            radius: 10
            samples: 21
            verticalOffset: 2
            color: Qt.rgba(0, 0, 0, 0.55)
            transparentBorder: true
        }

        Item {
            id: lyricsMaskContainer
            anchors.fill: parent
            clip: true

            onWidthChanged: Qt.callLater(() => root.updateTrackPosition(false))
            onHeightChanged: Qt.callLater(() => root.updateTrackPosition(false))

            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: lyricsMaskContainer.width
                    height: lyricsMaskContainer.height
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.16; color: "white" }
                        GradientStop { position: 0.84; color: "white" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }

            Column {
                id: lyricsTrack
                width: parent.width
                spacing: root.lineSpacing
                y: root.targetTrackY

                onHeightChanged: Qt.callLater(() => root.updateTrackPosition(false))

                Behavior on y {
                    enabled: root.trackScrollAnimated
                    NumberAnimation {
                        duration: 540
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
                    }
                }

                Repeater {
                    id: linesRepeater
                    model: LyricsService.lyricsLines

                    onCountChanged: Qt.callLater(() => root.updateTrackPosition(false))

                    delegate: Item {
                        id: lineContainer
                        required property int index
                        required property var modelData

                        readonly property int currentIdx: LyricsService.activeIndex
                        readonly property bool isActive: currentIdx === index
                        readonly property int dist: currentIdx < 0 ? (index + 1) : Math.abs(index - currentIdx)

                        width: lyricsTrack.width
                        height: Math.max(Math.round(root.activeFontSize * 1.25), lineText.implicitHeight)

                        Text {
                            id: lineText
                            width: parent.width
                            anchors.verticalCenter: parent.verticalCenter
                            visible: lineContainer.dist <= root.visibleRadius + 2
                            text: lineContainer.modelData.text || "♪"
                            horizontalAlignment: root.textAlignment
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                            elide: Text.ElideRight

                            font.family: root.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: root.activeFontSize
                            color: root.textColor

                            transformOrigin: root.textAlignment === Text.AlignLeft
                                ? Item.Left
                                : (root.textAlignment === Text.AlignRight ? Item.Right : Item.Center)

                            scale: {
                                if (lineContainer.isActive) return 1.0
                                if (lineContainer.dist === 1) return 0.80
                                if (lineContainer.dist === 2) return 0.70
                                return 0.62
                            }

                            opacity: {
                                if (lineContainer.isActive) return 1.0
                                if (lineContainer.dist === 1) return 0.50
                                if (lineContainer.dist === 2) return 0.25
                                if (lineContainer.dist === 3) return 0.12
                                return 0.0
                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 480
                                    easing.type: Easing.BezierSpline
                                    easing.bezierCurve: [0.22, 1.0, 0.36, 1.0, 1.0, 1.0]
                                }
                            }

                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 420
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ResizeHandler {
        anchorItem: root
        hoverActive: root.containsMouse || root.resizing
        locked: Config.options.background.widgetsLocked
        currentWidth: root.boxWidth
        resizeMode: "diagonal"
        strokeCol: root.textColor
        onResizedXY: (dx, dy, startWidth) => root.resizeBy(dx, dy, startWidth)
        onResizeFinished: root.commitSize()
    }
}
