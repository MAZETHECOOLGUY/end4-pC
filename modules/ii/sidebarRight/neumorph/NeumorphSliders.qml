import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

/**
 * Dark neumorphic Volume and Brightness sliders with debossed track grooves,
 * Matugen accent fill, and raised tactile circular knobs.
 */
NeumorphSurface {
    id: root

    property var screen: root.QsWindow.window?.screen
    property var brightnessMonitor: Brightness.getMonitorForScreen(screen)

    implicitHeight: slidersCol.implicitHeight + 22
    radius: NeumorphTheme.radiusCard
    elevation: 5

    ColumnLayout {
        id: slidersCol
        anchors {
            fill: parent
            leftMargin: 14
            rightMargin: 14
            topMargin: 11
            bottomMargin: 11
        }
        spacing: 10

        // Volume Slider
        NeumorphSliderRow {
            Layout.fillWidth: true
            iconName: (Audio.sink?.audio?.muted ?? false) ? "audio_muted" : "audio"
            fallbackSymbol: (Audio.sink?.audio?.muted ?? false) ? "volume_off" : "volume_up"
            active: !(Audio.sink?.audio?.muted ?? false) && value > 0.01
            value: Math.max(0, Math.min(1, Audio.sink?.audio?.volume ?? 0))
            valueLabel: `${Math.round(value * 100)}%`
            onIconClicked: Audio.toggleMute()
            onValueEdited: newVal => {
                if (Audio.sink?.audio) {
                    if (Audio.sink.audio.muted && newVal > 0) Audio.sink.audio.muted = false
                    Audio.sink.audio.volume = newVal
                }
            }
        }

        // Brightness / Gamma Slider
        NeumorphSliderRow {
            Layout.fillWidth: true
            visible: root.brightnessMonitor !== null
            iconName: "brightness"
            fallbackSymbol: "brightness_medium"
            active: value > 0.05
            value: {
                if (!root.brightnessMonitor) return 0.5
                return Hyprsunset.gamma === 100
                    ? 0.3 + root.brightnessMonitor.brightness * 0.7
                    : (Hyprsunset.gamma - Hyprsunset.gammaLowerLimit) / (100 - Hyprsunset.gammaLowerLimit) * 0.3
            }
            valueLabel: {
                if (!root.brightnessMonitor) return "--"
                return Hyprsunset.gamma === 100
                    ? `${Math.round(root.brightnessMonitor.brightness * 100)}%`
                    : `γ${Hyprsunset.gamma}%`
            }
            onValueEdited: newVal => {
                if (!root.brightnessMonitor) return
                if (newVal >= 0.3) {
                    root.brightnessMonitor.setBrightness((newVal - 0.3) / 0.7)
                    if (Hyprsunset.gamma !== 100) Hyprsunset.setGamma(100)
                } else {
                    if (root.brightnessMonitor.brightness !== 0) root.brightnessMonitor.setBrightness(0)
                    Hyprsunset.setGamma(newVal / 0.3 * (100 - Hyprsunset.gammaLowerLimit) + Hyprsunset.gammaLowerLimit)
                }
            }
        }
    }

    component NeumorphSliderRow: RowLayout {
        id: row
        required property string iconName
        property string fallbackSymbol: ""
        property bool active: true
        property real value: 0.5
        property string valueLabel: ""

        signal iconClicked()
        signal valueEdited(real newValue)

        spacing: 10
        implicitHeight: 28

        Item {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28

            NeumorphIcon {
                anchors.centerIn: parent
                iconName: row.iconName
                fallbackSymbol: row.fallbackSymbol
                iconSize: 26
                active: row.active
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: row.iconClicked()
            }
        }

        // Recessed groove + glowing Matugen fill + raised tactile knob
        Item {
            id: trackArea
            Layout.fillWidth: true
            Layout.preferredHeight: 24

            readonly property real clampedValue: Math.max(0, Math.min(1, row.value))
            readonly property real knobSize: 18
            readonly property real usableWidth: Math.max(1, width - knobSize)

            // Recessed channel
            NeumorphSurface {
                id: groove
                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                height: 10
                radius: 5
                inset: true
                insetDepth: 2.0
                insetBlur: 4.0
                surfaceColor: NeumorphTheme.surfaceInsetDeep
            }

            // Crisp 10% accent progress fill nestled cleanly inside the recessed groove
            Rectangle {
                anchors {
                    left: groove.left
                    verticalCenter: groove.verticalCenter
                    leftMargin: 2
                }
                height: 6
                width: Math.max(4, (groove.width - 4) * trackArea.clampedValue)
                radius: 3
                color: row.active ? NeumorphTheme.accent : NeumorphTheme.textMuted
                opacity: row.active ? 0.92 : 0.45

                Behavior on color { ColorAnimation { duration: 150 } }
            }

            // Raised tactile circular knob
            NeumorphSurface {
                id: knob
                width: trackArea.knobSize
                height: trackArea.knobSize
                radius: width / 2
                y: (parent.height - height) / 2
                x: trackArea.usableWidth * trackArea.clampedValue
                elevation: sliderMa.pressed ? 2.0 : 3.5
                hovered: sliderMa.containsMouse
                active: sliderMa.pressed
                surfaceColor: NeumorphTheme.surfaceRaised
                scale: sliderMa.pressed ? 1.12 : (sliderMa.containsMouse ? 1.06 : 1.0)

                Behavior on scale {
                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                }

                // Subtle Matugen center dot on knob
                Rectangle {
                    anchors.centerIn: parent
                    width: 6
                    height: 6
                    radius: 3
                    color: row.active ? NeumorphTheme.accent : NeumorphTheme.textMuted
                }
            }

            MouseArea {
                id: sliderMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor

                function updateFromMouse(mx) {
                    const ratio = Math.max(0, Math.min(1, (mx - trackArea.knobSize / 2) / trackArea.usableWidth))
                    row.valueEdited(ratio)
                }

                onPressed: mouse => updateFromMouse(mouse.x)
                onPositionChanged: mouse => {
                    if (pressed) updateFromMouse(mouse.x)
                }
                onWheel: wheel => {
                    const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05
                    row.valueEdited(Math.max(0, Math.min(1, trackArea.clampedValue + delta)))
                }
            }
        }

        StyledText {
            Layout.preferredWidth: 36
            horizontalAlignment: Text.AlignRight
            text: row.valueLabel
            font.family: Appearance.font.family.monospace
            font.pixelSize: 11
            color: NeumorphTheme.textSecondary
        }
    }
}
