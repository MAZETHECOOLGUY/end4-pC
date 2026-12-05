import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell.Widgets
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

/**
 * Compact dark neumorphic media card inspired by the reference image:
 * - Rounded square album art nestled in a recessed well
 * - Track title, artist, and recessed Matugen progress groove
 * - Iconic sculpted peanut / metaball-shaped Prev / Play-Pause / Next control
 */
NeumorphSurface {
    id: root

    implicitHeight: 116
    radius: NeumorphTheme.radiusCard
    elevation: 5

    readonly property var player: MprisController.activePlayer
    readonly property string artUrl: MprisController.activeTrack?.artUrl ?? ""
    readonly property string trackTitle: player
        ? (MprisController.activeTrack?.title || Translation.tr("Unknown Title"))
        : Translation.tr("No media playing")
    readonly property string trackArtist: player
        ? (MprisController.activeTrack?.artist || player.identity || "")
        : Translation.tr("Ready to play")
    readonly property bool isPlaying: MprisController.isPlaying

    property real trackProgress: 0.0

    function refreshProgress() {
        if (player && player.length > 0) {
            trackProgress = Math.max(0, Math.min(1, player.position / player.length))
        } else {
            trackProgress = 0
        }
    }

    Timer {
        interval: 1000
        running: GlobalStates.sidebarRightOpen && root.player !== null && root.isPlaying
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshProgress()
    }

    onPlayerChanged: refreshProgress()

    RowLayout {
        anchors {
            fill: parent
            margins: 12
        }
        spacing: 14

        // Square rounded album art nestled inside a recessed neumorphic well
        NeumorphSurface {
            Layout.preferredWidth: 92
            Layout.preferredHeight: 92
            Layout.alignment: Qt.AlignVCenter
            inset: true
            radius: 16
            surfaceColor: NeumorphTheme.surfaceInsetDeep

            ClippingRectangle {
                anchors {
                    fill: parent
                    margins: 4
                }
                radius: 13
                color: NeumorphTheme.surfaceInset

                Image {
                    id: coverArt
                    anchors.fill: parent
                    source: root.artUrl
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                    asynchronous: true
                    visible: status === Image.Ready
                }

                NeumorphIcon {
                    anchors.centerIn: parent
                    visible: coverArt.status !== Image.Ready
                    iconName: "music"
                    fallbackSymbol: "music_note"
                    iconSize: 44
                    active: root.isPlaying
                }
            }
        }

        // Right column: metadata + recessed progress bar + sculpted peanut transport control
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    text: root.trackTitle
                    font.family: Appearance.font.family.main
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: NeumorphTheme.textPrimary
                    elide: Text.ElideRight
                }

                StyledText {
                    Layout.fillWidth: true
                    text: root.trackArtist
                    font.family: Appearance.font.family.main
                    font.pixelSize: 11
                    color: NeumorphTheme.textMuted
                    elide: Text.ElideRight
                }
            }

            // Recessed progress groove
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 7

                NeumorphSurface {
                    anchors.fill: parent
                    inset: true
                    insetDepth: 1.8
                    insetBlur: 3.5
                    radius: 3.5
                    surfaceColor: NeumorphTheme.surfaceInsetDeep
                }

                Rectangle {
                    anchors {
                        left: parent.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: 1.5
                    }
                    height: 4
                    width: Math.max(0, (parent.width - 3) * root.trackProgress)
                    radius: 2
                    color: NeumorphTheme.accent
                    visible: root.player !== null && root.trackProgress > 0.005

                    Behavior on width {
                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Iconic sculpted peanut / metaball transport control (inspired by reference)
            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Item {
                    id: peanutContainer
                    Layout.preferredWidth: 116
                    Layout.preferredHeight: 38

                    // Lightweight analytical dual shadows under the twin peanut lobes (zero FBOs)
                    RectangularShadow {
                        x: 2; y: 2; width: 34; height: 34; radius: 17
                        blur: 9; spread: 0.2; offset: Qt.vector2d(-2.5, -2.5)
                        color: NeumorphTheme.shadowLight; cached: false
                    }
                    RectangularShadow {
                        x: 2; y: 2; width: 34; height: 34; radius: 17
                        blur: 10; spread: 0.3; offset: Qt.vector2d(3.2, 3.8)
                        color: NeumorphTheme.shadowDark; cached: false
                    }
                    RectangularShadow {
                        x: 80; y: 2; width: 34; height: 34; radius: 17
                        blur: 9; spread: 0.2; offset: Qt.vector2d(-2.5, -2.5)
                        color: NeumorphTheme.shadowLight; cached: false
                    }
                    RectangularShadow {
                        x: 80; y: 2; width: 34; height: 34; radius: 17
                        blur: 10; spread: 0.3; offset: Qt.vector2d(3.2, 3.8)
                        color: NeumorphTheme.shadowDark; cached: false
                    }

                    // Sculpted twin-lobe peanut with smooth concave waist (Prev + Play/Pause)
                    Shape {
                        id: peanutVisual
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        antialiasing: true

                        ShapePath {
                            strokeWidth: 1
                            strokeColor: NeumorphTheme.rimLight
                            fillGradient: LinearGradient {
                                x1: 0; y1: 0; x2: 116; y2: 38
                                GradientStop { position: 0.0; color: NeumorphTheme.peanutTopLeft }
                                GradientStop { position: 1.0; color: NeumorphTheme.peanutBottomRight }
                            }

                            // Smooth figure-8 / peanut silhouette: left lobe (cx=19,r=18) -> pinched waist -> right lobe (cx=97,r=18)
                            startX: 19; startY: 1
                            PathCubic { x: 58; y: 7;  control1X: 34; control1Y: 1;  control2X: 44; control2Y: 7 }
                            PathCubic { x: 97; y: 1;  control1X: 72; control1Y: 7;  control2X: 82; control2Y: 1 }
                            PathArc   { x: 97; y: 37; radiusX: 18; radiusY: 18; useLargeArc: false; direction: PathArc.Clockwise }
                            PathCubic { x: 58; y: 31; control1X: 82; control1Y: 37; control2X: 72; control2Y: 31 }
                            PathCubic { x: 19; y: 37; control1X: 44; control1Y: 31; control2X: 34; control2Y: 37 }
                            PathArc   { x: 19; y: 1;  radiusX: 18; radiusY: 18; useLargeArc: false; direction: PathArc.Clockwise }
                        }
                    }

                    // Left lobe: Previous track
                    Item {
                        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                        width: parent.width * 0.45

                        MaterialSymbol {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: -4
                            text: "skip_previous"
                            iconSize: 19
                            fill: 1
                            color: prevMa.containsMouse ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary
                            scale: prevMa.pressed ? 0.86 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }
                        }

                        MouseArea {
                            id: prevMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MprisController.previous()
                        }
                    }

                    // Right lobe: Play / Pause (Matugen accented when playing)
                    Item {
                        anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                        width: parent.width * 0.55

                        MaterialSymbol {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: 8
                            text: root.isPlaying ? "pause" : "play_arrow"
                            iconSize: 21
                            fill: 1
                            color: root.isPlaying
                                ? NeumorphTheme.accent
                                : (playMa.containsMouse ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary)
                            scale: playMa.pressed ? 0.86 : 1.0
                            Behavior on scale { NumberAnimation { duration: 100 } }
                        }

                        MouseArea {
                            id: playMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: MprisController.togglePlaying()
                        }
                    }
                }

                // Companion raised circular Next track pill
                Item {
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36

                    NeumorphSurface {
                        anchors.fill: parent
                        radius: 18
                        elevation: 3.5
                        pressed: nextMa.pressed
                        hovered: nextMa.containsMouse
                        surfaceColor: nextMa.pressed ? NeumorphTheme.surfaceInset : (nextMa.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)

                        MaterialSymbol {
                            anchors.centerIn: parent
                            text: "skip_next"
                            iconSize: 19
                            fill: 1
                            color: nextMa.containsMouse ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary
                        }
                    }

                    MouseArea {
                        id: nextMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: MprisController.next()
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
