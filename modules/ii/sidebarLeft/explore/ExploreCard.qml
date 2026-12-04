pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Item {
    id: root

    required property var imageData
    required property real cardWidth

    property bool copyPending: false
    property bool showCopyFeedback: false
    property bool copySucceeded: true
    property string copyFeedbackText: Translation.tr("Copied")
    property string localPreviewPath: ""
    readonly property bool useManualPreview: Boolean(root.imageData.manualPreview)

    Process {
        id: previewDownloader
        property string destPath: `${Directories.explorePreviews}/thumb-${Qt.md5(root.imageData.previewUrl || root.imageData.fullUrl)}`
        running: !root.imageData.isGif && root.useManualPreview && root.localPreviewPath.length === 0
        command: [
            "bash", "-c",
            `mkdir -p '${StringUtils.shellSingleQuoteEscape(Directories.explorePreviews)}' && ([ -s '${StringUtils.shellSingleQuoteEscape(destPath)}' ] || curl -fsSL '${StringUtils.shellSingleQuoteEscape(root.imageData.previewUrl || root.imageData.fullUrl)}' -o '${StringUtils.shellSingleQuoteEscape(destPath)}' || curl -fsSL '${StringUtils.shellSingleQuoteEscape(root.imageData.fullUrl)}' -o '${StringUtils.shellSingleQuoteEscape(destPath)}')`
        ]
        onExited: (exitCode) => {
            if (exitCode === 0) {
                root.localPreviewPath = "file://" + previewDownloader.destPath
            }
        }
    }

    readonly property real loadedRatio: {
        if (root.imageData.isGif) {
            if (gifImage.status === Image.Ready && gifImage.implicitWidth > 0 && gifImage.implicitHeight > 0)
                return gifImage.implicitWidth / gifImage.implicitHeight
        } else {
            if (staticImage.status === Image.Ready && staticImage.implicitWidth > 0 && staticImage.implicitHeight > 0)
                return staticImage.implicitWidth / staticImage.implicitHeight
        }
        return 0
    }

    readonly property real effectiveRatio: {
        const raw = (root.imageData.aspectRatio > 0)
            ? root.imageData.aspectRatio
            : (root.loadedRatio > 0 ? root.loadedRatio : 1.0)
        return Math.max(0.45, Math.min(2.4, raw))
    }

    width: root.cardWidth
    height: Math.round(root.cardWidth / root.effectiveRatio)

    Behavior on height {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    scale: (cardMouse.pressed && cardMouse.pressedButtons === Qt.LeftButton) ? 0.96 : 1.0
    Behavior on scale {
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
    }

    Connections {
        target: ImageSearch
        function onImageCopied(imageId, ok, mode) {
            if (imageId !== root.imageData.id) return
            root.copyPending = false
            root.copySucceeded = ok
            if (!ok) {
                root.copyFeedbackText = Translation.tr("Copy failed")
            } else if (mode === "url") {
                root.copyFeedbackText = Translation.tr("URL copied")
            } else if (mode === "gif") {
                root.copyFeedbackText = Translation.tr("GIF copied")
            } else {
                root.copyFeedbackText = Translation.tr("Copied")
            }
            root.showCopyFeedback = true
            feedbackTimer.restart()
        }
    }

    Timer {
        id: feedbackTimer
        interval: 1200
        repeat: false
        onTriggered: root.showCopyFeedback = false
    }

    Rectangle {
        id: cardBg
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: Appearance.colors.colLayer2
        clip: true

        layer.enabled: true
        layer.effect: OpacityMask {
            maskSource: Rectangle {
                width: cardBg.width
                height: cardBg.height
                radius: cardBg.radius
            }
        }

        // Loading placeholder icon
        MaterialSymbol {
            anchors.centerIn: parent
            text: root.imageData.isGif ? "gif_box" : "image"
            iconSize: 28
            color: Appearance.colors.colSubtext
            opacity: 0.45
            visible: root.imageData.isGif
                ? (gifImage.status !== Image.Ready)
                : (staticImage.status !== Image.Ready)
        }

        Image {
            id: staticImage
            anchors.fill: parent
            visible: !root.imageData.isGif
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
            source: {
                if (root.imageData.isGif) return ""
                if (root.localPreviewPath.length > 0) return root.localPreviewPath
                if (root.useManualPreview) return ""
                return root.imageData.previewUrl || root.imageData.fullUrl
            }
            sourceSize.width: Math.max(160, Math.round(root.cardWidth * 2))
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            onStatusChanged: {
                if (status === Image.Error && root.localPreviewPath.length === 0 && !previewDownloader.running) {
                    previewDownloader.running = true
                }
            }
        }

        AnimatedImage {
            id: gifImage
            anchors.fill: parent
            visible: root.imageData.isGif
            asynchronous: true
            cache: true
            fillMode: Image.PreserveAspectCrop
            source: root.imageData.isGif ? (root.imageData.previewUrl || root.imageData.fullUrl) : ""
            playing: root.imageData.isGif && GlobalStates.sidebarLeftOpen
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        }

        // GIF badge
        Rectangle {
            visible: root.imageData.isGif
            anchors {
                top: parent.top
                left: parent.left
                margins: 6
            }
            implicitWidth: gifBadgeText.implicitWidth + 10
            implicitHeight: gifBadgeText.implicitHeight + 4
            radius: Appearance.rounding.verysmall
            color: Qt.rgba(0, 0, 0, 0.62)

            StyledText {
                id: gifBadgeText
                anchors.centerIn: parent
                text: "GIF"
                font.pixelSize: Appearance.font.pixelSize.smallest
                font.weight: Font.Bold
                color: "#ffffff"
            }
        }

        // Hover caption scrim
        Rectangle {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: Math.min(parent.height * 0.65, captionCol.implicitHeight + 20)
            opacity: (cardMouse.containsMouse && !root.showCopyFeedback && !root.copyPending) ? 1 : 0
            visible: opacity > 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.78) }
            }
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            ColumnLayout {
                id: captionCol
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    margins: 8
                }
                spacing: 1

                StyledText {
                    Layout.fillWidth: true
                    text: root.imageData.title || ""
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: Font.Medium
                    color: "#ffffff"
                    elide: Text.ElideRight
                    maximumLineCount: 2
                    wrapMode: Text.WordWrap
                    visible: text.length > 0
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.imageData.subtitle || ""
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Qt.rgba(1, 1, 1, 0.72)
                    elide: Text.ElideRight
                    visible: text.length > 0
                }
            }
        }

        // Copying / Copied feedback overlay
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.45)
            opacity: (root.copyPending || root.showCopyFeedback) ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.centerIn: parent
                radius: Appearance.rounding.full
                color: root.copyPending
                    ? Appearance.colors.colSecondaryContainer
                    : (root.copySucceeded ? Appearance.colors.colPrimary : Appearance.colors.colErrorContainer)
                implicitWidth: feedbackRow.implicitWidth + 18
                implicitHeight: feedbackRow.implicitHeight + 10

                RowLayout {
                    id: feedbackRow
                    anchors.centerIn: parent
                    spacing: 5

                    MaterialSymbol {
                        text: root.copyPending ? "progress_activity" : (root.copySucceeded ? "check" : "error")
                        iconSize: 16
                        color: root.copyPending
                            ? Appearance.colors.colOnSecondaryContainer
                            : (root.copySucceeded ? Appearance.colors.colOnPrimary : Appearance.colors.colOnErrorContainer)
                    }
                    StyledText {
                        text: root.copyPending ? Translation.tr("Copying...") : root.copyFeedbackText
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.DemiBold
                        color: root.copyPending
                            ? Appearance.colors.colOnSecondaryContainer
                            : (root.copySucceeded ? Appearance.colors.colOnPrimary : Appearance.colors.colOnErrorContainer)
                    }
                }
            }
        }

        MouseArea {
            id: cardMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.LeftButton) {
                    root.copyPending = true
                    ImageSearch.copyImage(root.imageData, "auto")
                } else if (mouse.button === Qt.RightButton) {
                    actionMenu.openAt(mouse.x, mouse.y)
                }
            }
        }
    }

    // Right-click action menu
    Popup {
        id: actionMenu
        padding: 6
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        function openAt(clickX, clickY) {
            const menuW = Math.max(176, menuCol.implicitWidth + 12)
            const menuH = menuCol.implicitHeight + 12
            x = Math.max(4, Math.min(clickX, root.width - menuW - 4))
            y = Math.max(4, Math.min(clickY, root.height - menuH - 4))
            open()
        }

        background: Rectangle {
            radius: Appearance.rounding.normal
            color: Appearance.m3colors.m3surfaceContainerHigh
            border.width: 1
            border.color: Appearance.colors.colLayer0Border
        }

        component ActionRow: RippleButton {
            id: actionBtn
            required property string iconName
            required property string labelText
            Layout.fillWidth: true
            implicitWidth: Math.max(164, rowContent.implicitWidth + 20)
            implicitHeight: 34
            buttonRadius: Appearance.rounding.small
            colBackground: "transparent"
            colBackgroundHover: Appearance.colors.colLayer2Hover
            colRipple: Appearance.colors.colLayer2Active

            contentItem: RowLayout {
                id: rowContent
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 8

                MaterialSymbol {
                    text: actionBtn.iconName
                    iconSize: 17
                    color: Appearance.colors.colOnLayer1
                }
                StyledText {
                    Layout.fillWidth: true
                    text: actionBtn.labelText
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnLayer1
                    elide: Text.ElideRight
                }
            }
        }

        contentItem: ColumnLayout {
            id: menuCol
            spacing: 2

            ActionRow {
                iconName: "content_copy"
                labelText: root.imageData.isGif ? Translation.tr("Copy GIF") : Translation.tr("Copy image")
                onClicked: {
                    actionMenu.close()
                    root.copyPending = true
                    ImageSearch.copyImage(root.imageData, "auto")
                }
            }

            ActionRow {
                visible: root.imageData.isGif
                iconName: "image"
                labelText: Translation.tr("Copy as PNG frame")
                onClicked: {
                    actionMenu.close()
                    root.copyPending = true
                    ImageSearch.copyImage(root.imageData, "png")
                }
            }

            ActionRow {
                iconName: "link"
                labelText: Translation.tr("Copy image URL")
                onClicked: {
                    actionMenu.close()
                    ImageSearch.copyImage(root.imageData, "url")
                }
            }

            ActionRow {
                iconName: "download"
                labelText: Translation.tr("Download")
                onClicked: {
                    actionMenu.close()
                    ImageSearch.downloadImage(root.imageData)
                }
            }

            ActionRow {
                iconName: "open_in_new"
                labelText: Translation.tr("Open in browser")
                onClicked: {
                    actionMenu.close()
                    Qt.openUrlExternally(root.imageData.sourceUrl || root.imageData.fullUrl)
                }
            }

            ActionRow {
                visible: !root.imageData.isGif
                iconName: "wallpaper"
                labelText: Translation.tr("Set as wallpaper")
                onClicked: {
                    actionMenu.close()
                    ImageSearch.setAsWallpaper(root.imageData)
                }
            }
        }
    }
}
