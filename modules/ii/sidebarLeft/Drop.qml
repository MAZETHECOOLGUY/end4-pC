pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarRight.neumorph
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects

Item {
    id: root

    property real padding: 6
    property bool qrExpanded: true
    property string feedTab: "received" // "received" | "shared"
    property string toastText: ""
    property bool toastVisible: false
    readonly property bool neumorph: Config.options.sidebar.quickToggles.style === "neumorph"

    function iconForFile(name, mime) {
        const m = (mime || "").toLowerCase()
        const n = (name || "").toLowerCase()
        if (m.startsWith("video/") || /\.(mp4|mkv|webm|mov|avi)$/.test(n)) return "movie"
        if (m.startsWith("audio/") || /\.(mp3|flac|wav|ogg|m4a)$/.test(n)) return "audio_file"
        if (/\.(zip|tar|gz|xz|7z|rar|zst)$/.test(n)) return "folder_zip"
        if (/\.(pdf|doc|docx|txt|md|json|csv)$/.test(n)) return "description"
        if (/\.(apk)$/.test(n)) return "android"
        return "draft"
    }

    Connections {
        target: DropService
        function onCopied(label) {
            root.toastText = label || Translation.tr("Copied")
            root.toastVisible = true
            toastTimer.restart()
        }
        function onItemReceived(item) {
            root.feedTab = "received"
        }
    }

    Timer {
        id: toastTimer
        interval: 1500
        repeat: false
        onTriggered: root.toastVisible = false
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: 8

        // Server control card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: serverCol.implicitHeight + 22
            radius: root.neumorph ? NeumorphTheme.radiusTile : Appearance.rounding.normal
            color: root.neumorph ? "transparent" : Appearance.colors.colLayer2
            border.width: root.neumorph ? 0 : 1
            border.color: DropService.running ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

            NeumorphSurface {
                visible: root.neumorph
                anchors.fill: parent
                radius: NeumorphTheme.radiusTile
                elevation: 4.0
                insetDepth: 5.0
                insetBlur: 10.0
                inset: DropService.running
                active: DropService.running
                surfaceColor: DropService.running ? NeumorphTheme.surfaceInset : NeumorphTheme.surfaceRaised
            }

            ColumnLayout {
                id: serverCol
                anchors {
                    fill: parent
                    margins: 11
                }
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Rectangle {
                        width: 10
                        height: 10
                        radius: 5
                        color: DropService.running ? Appearance.colors.colPrimary : Appearance.colors.colSubtext
                        opacity: DropService.running ? 1.0 : 0.45
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        StyledText {
                            Layout.fillWidth: true
                            text: DropService.running
                                ? Translation.tr("Drop active")
                                : Translation.tr("Drop offline")
                            font.pixelSize: Appearance.font.pixelSize.normal
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnLayer1
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: DropService.running
                                ? `${DropService.lanIp || "..."}:${DropService.activePort}`
                                : Translation.tr("Start to transfer files with your phone")
                            font.family: DropService.running ? Appearance.font.family.monospace : Appearance.font.family.main
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                            elide: Text.ElideRight
                        }
                    }

                    RippleButton {
                        implicitHeight: 34
                        implicitWidth: toggleRow.implicitWidth + 24
                        buttonRadius: Appearance.rounding.full
                        colBackground: DropService.running ? Appearance.colors.colErrorContainer : Appearance.colors.colPrimary
                        colBackgroundHover: DropService.running ? Appearance.colors.colErrorContainer : Appearance.colors.colPrimaryHover
                        onClicked: DropService.toggle()

                        contentItem: RowLayout {
                            id: toggleRow
                            anchors.centerIn: parent
                            spacing: 5
                            MaterialSymbol {
                                text: DropService.running ? "stop" : "play_arrow"
                                iconSize: 17
                                fill: 1
                                color: DropService.running ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnPrimary
                            }
                            StyledText {
                                text: DropService.running ? Translation.tr("Stop") : Translation.tr("Start")
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: DropService.running ? Appearance.colors.colOnErrorContainer : Appearance.colors.colOnPrimary
                            }
                        }
                    }
                }

                // Utility row when running
                RowLayout {
                    Layout.fillWidth: true
                    visible: DropService.running
                    spacing: 4

                    RippleButton {
                        implicitHeight: 28
                        implicitWidth: qrToggleRow.implicitWidth + 14
                        buttonRadius: Appearance.rounding.full
                        colBackground: root.qrExpanded ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer1
                        onClicked: root.qrExpanded = !root.qrExpanded
                        contentItem: RowLayout {
                            id: qrToggleRow
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol {
                                text: "qr_code_2"
                                iconSize: 15
                                color: root.qrExpanded ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                            }
                            StyledText {
                                text: root.qrExpanded ? Translation.tr("Hide QR") : Translation.tr("Show QR")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: root.qrExpanded ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1
                            }
                        }
                    }

                    RippleButton {
                        implicitHeight: 28
                        implicitWidth: copyUrlRow.implicitWidth + 14
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colLayer1
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        onClicked: DropService.copyText(DropService.serverUrl, Translation.tr("URL copied"))
                        contentItem: RowLayout {
                            id: copyUrlRow
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol {
                                text: "link"
                                iconSize: 15
                                color: Appearance.colors.colOnLayer1
                            }
                            StyledText {
                                text: Translation.tr("Copy URL")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colOnLayer1
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    RippleButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.full
                        colBackground: "transparent"
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        onClicked: DropService.refreshIp()
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "refresh"
                            iconSize: 16
                            color: Appearance.colors.colOnLayer1
                        }
                        StyledToolTip { text: Translation.tr("Refresh LAN / hotspot IP") }
                    }

                    RippleButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.full
                        colBackground: "transparent"
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        onClicked: DropService.openDropFolder()
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "folder_open"
                            iconSize: 16
                            color: Appearance.colors.colOnLayer1
                        }
                        StyledToolTip { text: Translation.tr("Open ~/Downloads/Drop") }
                    }
                }

                // Error banner
                Rectangle {
                    Layout.fillWidth: true
                    visible: DropService.errorMessage.length > 0
                    implicitHeight: errText.implicitHeight + 12
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colErrorContainer

                    StyledText {
                        id: errText
                        anchors {
                            fill: parent
                            margins: 6
                        }
                        wrapMode: Text.WordWrap
                        text: DropService.errorMessage
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnErrorContainer
                    }
                }
            }
        }

        // Collapsible QR Code Card
        Rectangle {
            Layout.fillWidth: true
            visible: DropService.running && root.qrExpanded
            implicitHeight: qrCol.implicitHeight + 20
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2

            ColumnLayout {
                id: qrCol
                anchors {
                    fill: parent
                    margins: 10
                }
                spacing: 6

                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 168
                    implicitHeight: 168
                    radius: Appearance.rounding.small
                    color: "#ffffff"

                    Image {
                        anchors.fill: parent
                        anchors.margins: 6
                        source: DropService.qrPath
                        cache: false
                        smooth: false
                        fillMode: Image.PreserveAspectFit
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Translation.tr("Scan with your phone camera on the same Wi-Fi or hotspot")
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                    wrapMode: Text.WordWrap
                }

                RippleButton {
                    Layout.alignment: Qt.AlignHCenter
                    implicitHeight: 24
                    implicitWidth: ufwRow.implicitWidth + 14
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colLayer1
                    colBackgroundHover: Appearance.colors.colLayer1Hover
                    onClicked: DropService.copyText(`sudo ufw allow ${DropService.activePort}/tcp`, Translation.tr("ufw command copied"))
                    contentItem: RowLayout {
                        id: ufwRow
                        anchors.centerIn: parent
                        spacing: 4
                        MaterialSymbol {
                            text: "shield"
                            iconSize: 13
                            color: Appearance.colors.colSubtext
                        }
                        StyledText {
                            text: `ufw: sudo ufw allow ${DropService.activePort}/tcp`
                            font.family: Appearance.font.family.monospace
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colSubtext
                        }
                    }
                    StyledToolTip { text: Translation.tr("Click to copy firewall rule if phone cannot connect") }
                }
            }
        }

        // Active live transfer progress bar
        Rectangle {
            id: transferCard
            readonly property var trData: DropService.activeTransfer
            readonly property real pct: (trData && trData.total > 0) ? Math.min(1, trData.received / trData.total) : 0

            Layout.fillWidth: true
            visible: trData !== null
            implicitHeight: progCol.implicitHeight + 18
            radius: Appearance.rounding.normal
            color: Appearance.colors.colPrimaryContainer

            ColumnLayout {
                id: progCol
                anchors {
                    fill: parent
                    margins: 9
                }
                spacing: 5

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    MaterialSymbol {
                        text: "downloading"
                        iconSize: 16
                        color: Appearance.colors.colOnPrimaryContainer
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: transferCard.trData?.name ?? ""
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.DemiBold
                        color: Appearance.colors.colOnPrimaryContainer
                        elide: Text.ElideRight
                    }
                    StyledText {
                        text: `${Math.round(transferCard.pct * 100)}%`
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        font.weight: Font.Bold
                        color: Appearance.colors.colOnPrimaryContainer
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: ColorUtils.transparentize(Appearance.colors.colOnPrimaryContainer, 0.78)
                    clip: true

                    Rectangle {
                        width: parent.width * transferCard.pct
                        height: parent.height
                        radius: 3
                        color: Appearance.colors.colPrimary
                        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    text: transferCard.trData
                        ? `${DropService.formatBytes(transferCard.trData.received)} / ${DropService.formatBytes(transferCard.trData.total)} · ${DropService.formatBytes(transferCard.trData.speedBps)}/s`
                        : ""
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colOnPrimaryContainer
                    opacity: 0.82
                }
            }
        }

        // Quick send buttons + text input
        ColumnLayout {
            Layout.fillWidth: true
            visible: DropService.running
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                RippleButton {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    buttonRadius: Appearance.rounding.small
                    colBackground: Appearance.colors.colPrimaryContainer
                    colBackgroundHover: Appearance.colors.colPrimaryContainerHover
                    onClicked: {
                        root.feedTab = "shared"
                        DropService.pickFiles()
                    }
                    contentItem: RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol {
                            text: "upload_file"
                            iconSize: 18
                            color: Appearance.colors.colOnPrimaryContainer
                        }
                        StyledText {
                            text: Translation.tr("Send files")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnPrimaryContainer
                        }
                    }
                }

                RippleButton {
                    Layout.fillWidth: true
                    implicitHeight: 36
                    buttonRadius: Appearance.rounding.small
                    colBackground: Appearance.colors.colSecondaryContainer
                    colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                    onClicked: {
                        root.feedTab = "shared"
                        DropService.shareClipboard()
                    }
                    contentItem: RowLayout {
                        anchors.centerIn: parent
                        spacing: 6
                        MaterialSymbol {
                            text: "content_paste_go"
                            iconSize: 18
                            color: Appearance.colors.colOnSecondaryContainer
                        }
                        StyledText {
                            text: Translation.tr("Clipboard")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnSecondaryContainer
                        }
                    }
                }
            }

            // Send text / link bar
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 38
                radius: Appearance.rounding.small
                color: Appearance.colors.colLayer2
                border.width: 1
                border.color: textSendInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 4
                    }
                    spacing: 4

                    TextInput {
                        id: textSendInput
                        Layout.fillWidth: true
                        verticalAlignment: TextInput.AlignVCenter
                        color: Appearance.colors.colOnLayer1
                        selectionColor: Appearance.colors.colPrimary
                        selectedTextColor: Appearance.colors.colOnPrimary
                        font.pixelSize: Appearance.font.pixelSize.small
                        clip: true
                        onAccepted: {
                            if (text.trim().length > 0) {
                                root.feedTab = "shared"
                                DropService.sendText(text)
                                text = ""
                            }
                        }

                        StyledText {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            visible: textSendInput.text.length === 0
                            text: Translation.tr("Send a link or text to phone...")
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colSubtext
                        }
                    }

                    RippleButton {
                        enabled: textSendInput.text.trim().length > 0
                        implicitWidth: 30
                        implicitHeight: 30
                        buttonRadius: Appearance.rounding.small
                        colBackground: enabled ? Appearance.colors.colPrimary : "transparent"
                        onClicked: {
                            root.feedTab = "shared"
                            DropService.sendText(textSendInput.text)
                            textSendInput.text = ""
                        }
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "send"
                            iconSize: 16
                            color: enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                        }
                    }
                }
            }
        }

        // Received / Shared tabs
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            RippleButton {
                Layout.fillWidth: true
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                colBackground: root.feedTab === "received" ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2
                onClicked: root.feedTab = "received"
                contentItem: StyledText {
                    anchors.centerIn: parent
                    text: DropService.receivedItems.length > 0
                        ? Translation.tr("Received (%1)").arg(DropService.receivedItems.length)
                        : Translation.tr("Received")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: root.feedTab === "received" ? Font.DemiBold : Font.Normal
                    color: root.feedTab === "received"
                        ? Appearance.colors.colOnSecondaryContainer
                        : Appearance.colors.colOnLayer1
                }
            }

            RippleButton {
                Layout.fillWidth: true
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                colBackground: root.feedTab === "shared" ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2
                onClicked: root.feedTab = "shared"
                contentItem: StyledText {
                    anchors.centerIn: parent
                    text: DropService.sharedItems.length > 0
                        ? Translation.tr("Shared (%1)").arg(DropService.sharedItems.length)
                        : Translation.tr("Shared")
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.weight: root.feedTab === "shared" ? Font.DemiBold : Font.Normal
                    color: root.feedTab === "shared"
                        ? Appearance.colors.colOnSecondaryContainer
                        : Appearance.colors.colOnLayer1
                }
            }
        }

        // Feed list area
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Received items list
            ListView {
                id: receivedList
                anchors.fill: parent
                visible: root.feedTab === "received"
                clip: true
                spacing: 6
                model: DropService.receivedItems

                delegate: Rectangle {
                    id: recCard
                    required property var modelData
                    width: receivedList.width
                    implicitHeight: recRow.implicitHeight + 16
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer2

                    RowLayout {
                        id: recRow
                        anchors {
                            fill: parent
                            margins: 8
                        }
                        spacing: 8

                        // Thumbnail or icon
                        Rectangle {
                            id: recThumbBox
                            implicitWidth: 44
                            implicitHeight: 44
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer1
                            clip: true

                            Image {
                                anchors.fill: parent
                                visible: recCard.modelData.kind === "file" && recCard.modelData.isImage
                                source: visible ? ("file://" + recCard.modelData.path) : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 96
                                sourceSize.height: 96
                            }

                            MaterialSymbol {
                                anchors.centerIn: parent
                                visible: !(recCard.modelData.kind === "file" && recCard.modelData.isImage)
                                text: recCard.modelData.kind === "text"
                                    ? "notes"
                                    : root.iconForFile(recCard.modelData.name, recCard.modelData.mime)
                                iconSize: 22
                                color: Appearance.colors.colPrimary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                text: recCard.modelData.kind === "file" ? recCard.modelData.name : recCard.modelData.text
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.Medium
                                color: Appearance.colors.colOnLayer1
                                elide: Text.ElideRight
                                maximumLineCount: recCard.modelData.kind === "text" ? 3 : 1
                                wrapMode: recCard.modelData.kind === "text" ? Text.WrapAnywhere : Text.NoWrap
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: recCard.modelData.kind === "file"
                                    ? DropService.formatBytes(recCard.modelData.size)
                                    : Translation.tr("Text from phone")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colSubtext
                            }
                        }

                        // Action buttons
                        RowLayout {
                            spacing: 2

                            RippleButton {
                                visible: recCard.modelData.kind === "text" || recCard.modelData.isImage
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: {
                                    if (recCard.modelData.kind === "text")
                                        DropService.copyText(recCard.modelData.text, Translation.tr("Text copied"))
                                    else
                                        DropService.copyImageFile(recCard.modelData.path)
                                }
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "content_copy"
                                    iconSize: 16
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledToolTip { text: Translation.tr("Copy") }
                            }

                            RippleButton {
                                visible: recCard.modelData.kind === "file"
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: DropService.openFile(recCard.modelData.path)
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "open_in_new"
                                    iconSize: 16
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledToolTip { text: Translation.tr("Open") }
                            }

                            RippleButton {
                                visible: recCard.modelData.kind === "file"
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: DropService.revealInFolder(recCard.modelData.path)
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "folder"
                                    iconSize: 16
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledToolTip { text: Translation.tr("Show in Dolphin") }
                            }

                            RippleButton {
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colErrorContainer
                                onClicked: DropService.deleteReceived(recCard.modelData.id)
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "delete"
                                    iconSize: 16
                                    color: Appearance.colors.colSubtext
                                }
                                StyledToolTip { text: Translation.tr("Delete") }
                            }
                        }
                    }
                }
            }

            // Shared items list
            ListView {
                id: sharedList
                anchors.fill: parent
                visible: root.feedTab === "shared"
                clip: true
                spacing: 6
                model: DropService.sharedItems

                delegate: Rectangle {
                    id: shCard
                    required property var modelData
                    width: sharedList.width
                    implicitHeight: shRow.implicitHeight + 16
                    radius: Appearance.rounding.normal
                    color: Appearance.colors.colLayer2

                    RowLayout {
                        id: shRow
                        anchors {
                            fill: parent
                            margins: 8
                        }
                        spacing: 8

                        Rectangle {
                            implicitWidth: 40
                            implicitHeight: 40
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer1

                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: shCard.modelData.kind === "text"
                                    ? "notes"
                                    : (shCard.modelData.isImage ? "image" : root.iconForFile(shCard.modelData.name, shCard.modelData.mime))
                                iconSize: 20
                                color: Appearance.colors.colPrimary
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                text: shCard.modelData.kind === "file" ? shCard.modelData.name : shCard.modelData.text
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.Medium
                                color: Appearance.colors.colOnLayer1
                                elide: Text.ElideRight
                                maximumLineCount: shCard.modelData.kind === "text" ? 2 : 1
                                wrapMode: shCard.modelData.kind === "text" ? Text.WrapAnywhere : Text.NoWrap
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: shCard.modelData.kind === "file"
                                    ? DropService.formatBytes(shCard.modelData.size)
                                    : Translation.tr("Shared text")
                                font.pixelSize: Appearance.font.pixelSize.smallest
                                color: Appearance.colors.colSubtext
                            }
                        }

                        RippleButton {
                            implicitWidth: 30
                            implicitHeight: 30
                            buttonRadius: Appearance.rounding.full
                            colBackground: "transparent"
                            colBackgroundHover: Appearance.colors.colLayer1Hover
                            onClicked: DropService.unshare(shCard.modelData.id)
                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                text: "close"
                                iconSize: 16
                                color: Appearance.colors.colSubtext
                            }
                            StyledToolTip { text: Translation.tr("Stop sharing") }
                        }
                    }
                }
            }

            PagePlaceholder {
                shown: (root.feedTab === "received" && DropService.receivedItems.length === 0)
                    || (root.feedTab === "shared" && DropService.sharedItems.length === 0)
                icon: root.feedTab === "received" ? "move_to_inbox" : "outbox"
                title: root.feedTab === "received"
                    ? Translation.tr("No received files yet")
                    : Translation.tr("Nothing shared yet")
                description: DropService.running
                    ? (root.feedTab === "received"
                        ? Translation.tr("Files sent from your phone save to ~/Downloads/Drop")
                        : Translation.tr("Drag & drop files here, or click Send files / Clipboard"))
                    : Translation.tr("Press Start above to connect your phone over hotspot or Wi-Fi")
                shape: MaterialShape.Shape.Cookie9Sided
            }
        }
    }

    // Drag-and-drop overlay across the whole panel
    DropArea {
        id: fileDropArea
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: (drop) => {
            if (drop.hasUrls && drop.urls.length > 0) {
                root.feedTab = "shared"
                DropService.sharePaths(drop.urls)
                drop.acceptProposedAction()
            }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Appearance.rounding.normal
            color: ColorUtils.transparentize(Appearance.colors.colPrimaryContainer, 0.12)
            border.width: 2
            border.color: Appearance.colors.colPrimary
            visible: fileDropArea.containsDrag
            z: 20

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8

                MaterialSymbol {
                    Layout.alignment: Qt.AlignHCenter
                    text: "upload_file"
                    iconSize: 42
                    color: Appearance.colors.colPrimary
                }
                StyledText {
                    Layout.alignment: Qt.AlignHCenter
                    text: Translation.tr("Drop files to share with your phone")
                    font.pixelSize: Appearance.font.pixelSize.normal
                    font.weight: Font.DemiBold
                    color: Appearance.colors.colOnPrimaryContainer
                }
            }
        }
    }

    // Copy / status toast
    Rectangle {
        z: 25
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
