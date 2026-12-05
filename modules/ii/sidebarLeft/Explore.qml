pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.ii.sidebarLeft.explore
import qs.modules.ii.sidebarRight.neumorph
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell

Item {
    id: root

    property real padding: 6
    property bool pullLoading: false
    property int pullLoadingGap: 75
    readonly property bool neumorph: Config.options.sidebar.quickToggles.style === "neumorph"

    // Incremental 2-column masonry state (avoids reloading existing cards on "Load more")
    property real leftEstHeight: 0
    property real rightEstHeight: 0
    property int syncedCount: 0
    property string syncedFirstId: ""

    ListModel { id: leftModel }
    ListModel { id: rightModel }

    function syncMasonry() {
        const list = ImageSearch.items ?? []
        const firstId = list.length > 0 ? String(list[0].id) : ""
        const reset = list.length === 0 || list.length < root.syncedCount || firstId !== root.syncedFirstId

        if (reset) {
            leftModel.clear()
            rightModel.clear()
            root.leftEstHeight = 0
            root.rightEstHeight = 0
            root.syncedCount = 0
            root.syncedFirstId = firstId
            masonryFlickable.contentY = 0
        }

        for (let i = root.syncedCount; i < list.length; ++i) {
            const it = list[i]
            const ratio = (it.aspectRatio > 0) ? Math.max(0.45, Math.min(2.4, it.aspectRatio)) : 1.0
            const estH = 1.0 / ratio
            const entry = {
                itemId: String(it.id ?? ""),
                title: String(it.title ?? ""),
                subtitle: String(it.subtitle ?? ""),
                imgWidth: Number(it.width) || 0,
                imgHeight: Number(it.height) || 0,
                aspectRatio: Number(it.aspectRatio) || 0,
                previewUrl: String(it.previewUrl ?? ""),
                fullUrl: String(it.fullUrl ?? ""),
                sourceUrl: String(it.sourceUrl ?? ""),
                isGif: Boolean(it.isGif),
                isNsfw: Boolean(it.isNsfw),
                manualPreview: Boolean(it.manualPreview),
                provider: String(it.provider ?? "")
            }
            if (root.leftEstHeight <= root.rightEstHeight) {
                leftModel.append(entry)
                root.leftEstHeight += estH
            } else {
                rightModel.append(entry)
                root.rightEstHeight += estH
            }
        }

        root.syncedCount = list.length
        root.syncedFirstId = firstId
    }

    function submitSearch(rawText) {
        const trimmed = (rawText ?? "").trim()
        if (trimmed === "/clear") {
            ImageSearch.clearItems()
            searchInput.clear()
            return
        }
        if (trimmed.startsWith("/key ")) {
            const keyVal = trimmed.slice(5).trim()
            if (keyVal.length > 0 && ImageSearch.currentProviderInfo.requiresKey) {
                ImageSearch.setApiKey(ImageSearch.currentProvider, keyVal)
                searchInput.clear()
            }
            return
        }
        ImageSearch.search(trimmed, 1, false)
    }

    Connections {
        target: ImageSearch
        function onItemsChanged() {
            root.syncMasonry()
        }
        function onRunningRequestsChanged() {
            if (ImageSearch.runningRequests === 0) {
                root.pullLoading = false
            }
        }
    }

    Component.onCompleted: {
        root.syncMasonry()
        ImageSearch.ensureInitialLoad()
    }

    onFocusChanged: (focus) => {
        if (focus) searchInput.forceActiveFocus()
    }

    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.NoModifier) {
            const step = masonryFlickable.height / 2
            if (event.key === Qt.Key_PageUp) {
                masonryFlickable.contentY = Math.max(0, masonryFlickable.contentY - step)
                event.accepted = true
                return
            } else if (event.key === Qt.Key_PageDown) {
                const maxY = Math.max(0, masonryFlickable.contentHeight - masonryFlickable.height)
                masonryFlickable.contentY = Math.min(maxY, masonryFlickable.contentY + step)
                event.accepted = true
                return
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_O) {
            ImageSearch.clearItems()
            event.accepted = true
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: 6

        // Provider selector bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: ImageSearch.providerOrder
                delegate: RippleButton {
                    id: providerBtn
                    required property string modelData
                    readonly property var info: ImageSearch.providers[modelData]
                    readonly property bool selected: ImageSearch.currentProvider === modelData
                    readonly property bool missingKey: info.requiresKey && ImageSearch.getApiKey(modelData).length === 0

                    Layout.fillWidth: true
                    implicitHeight: 34
                    buttonRadius: root.neumorph ? 12 : Appearance.rounding.small
                    colBackground: root.neumorph
                        ? "transparent"
                        : (selected ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2)
                    colBackgroundHover: root.neumorph
                        ? "transparent"
                        : (selected ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer2Hover)
                    colRipple: root.neumorph
                        ? "transparent"
                        : (selected ? Appearance.colors.colPrimaryContainerActive : Appearance.colors.colLayer2Active)
                    onClicked: {
                        searchInput.clear()
                        ImageSearch.setProvider(modelData)
                    }

                    NeumorphSurface {
                        visible: root.neumorph
                        anchors.fill: parent
                        z: -1
                        radius: 12
                        elevation: 2.8
                        insetDepth: 4.0
                        insetBlur: 8.0
                        inset: providerBtn.selected
                        pressed: providerBtn.down
                        hovered: providerBtn.hovered
                        active: providerBtn.selected
                        surfaceColor: (providerBtn.selected || providerBtn.down)
                            ? NeumorphTheme.surfaceInset
                            : (providerBtn.hovered ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)
                    }

                    contentItem: RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        MaterialSymbol {
                            text: providerBtn.info.icon
                            iconSize: 16
                            fill: providerBtn.selected ? 1 : 0
                            color: root.neumorph
                                ? (providerBtn.selected ? NeumorphTheme.accent : NeumorphTheme.textSecondary)
                                : (providerBtn.selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1)
                        }
                        StyledText {
                            text: providerBtn.info.name
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: providerBtn.selected ? Font.DemiBold : Font.Normal
                            color: root.neumorph
                                ? (providerBtn.selected ? NeumorphTheme.textPrimary : NeumorphTheme.textSecondary)
                                : (providerBtn.selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnLayer1)
                            elide: Text.ElideRight
                        }
                        Rectangle {
                            visible: providerBtn.missingKey
                            width: 6
                            height: 6
                            radius: 3
                            color: Appearance.colors.colTertiary
                        }
                    }
                }
            }
        }

        // Quick preset chips strip
        Flickable {
            id: presetsFlickable
            Layout.fillWidth: true
            implicitHeight: presetsRow.implicitHeight
            contentWidth: presetsRow.implicitWidth
            contentHeight: presetsRow.implicitHeight
            clip: true
            visible: !ImageSearch.needsApiKey
            boundsBehavior: Flickable.StopAtBounds

            RowLayout {
                id: presetsRow
                spacing: 5

                Repeater {
                    model: ImageSearch.currentProviderInfo?.presets ?? []
                    delegate: RippleButton {
                        id: chipBtn
                        required property string modelData
                        readonly property bool activeChip: ImageSearch.lastQuery.toLowerCase() === modelData.toLowerCase()
                            || (ImageSearch.lastQuery === "" && (modelData === "hot" || modelData === "curated" || modelData === "trending"))

                        implicitHeight: 28
                        implicitWidth: chipLabel.implicitWidth + 20
                        buttonRadius: Appearance.rounding.full
                        colBackground: root.neumorph
                            ? "transparent"
                            : (activeChip ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2)
                        colBackgroundHover: root.neumorph
                            ? "transparent"
                            : (activeChip ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colLayer2Hover)
                        colRipple: root.neumorph ? "transparent" : Appearance.colors.colSecondaryContainerActive

                        NeumorphSurface {
                            visible: root.neumorph
                            anchors.fill: parent
                            z: -1
                            radius: 14
                            elevation: 2.2
                            insetDepth: 3.5
                            insetBlur: 7.0
                            inset: chipBtn.activeChip
                            pressed: chipBtn.down
                            hovered: chipBtn.hovered
                            active: chipBtn.activeChip
                            surfaceColor: (chipBtn.activeChip || chipBtn.down)
                                ? NeumorphTheme.surfaceInset
                                : (chipBtn.hovered ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)
                        }

                        onClicked: {
                            const isDefault = (modelData === "hot" || modelData === "curated" || modelData === "trending")
                            searchInput.text = isDefault ? "" : modelData
                            ImageSearch.search(isDefault ? "" : modelData, 1, false)
                        }

                        contentItem: StyledText {
                            id: chipLabel
                            anchors.centerIn: parent
                            text: modelData
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: root.neumorph
                                ? (chipBtn.activeChip ? NeumorphTheme.accent : NeumorphTheme.textSecondary)
                                : (chipBtn.activeChip ? Appearance.colors.colOnSecondaryContainer : Appearance.colors.colOnLayer1)
                        }
                    }
                }
            }
        }

        // Main gallery area
        Item {
            id: galleryArea
            Layout.fillWidth: true
            Layout.fillHeight: true

            layer.enabled: true
            layer.effect: OpacityMask {
                maskSource: Rectangle {
                    width: galleryArea.width
                    height: galleryArea.height
                    radius: Appearance.rounding.small
                }
            }

            // Inline API key setup card for Pexels / Giphy
            Rectangle {
                id: apiKeyCard
                visible: ImageSearch.needsApiKey
                anchors.centerIn: parent
                width: Math.min(parent.width - 20, 340)
                implicitHeight: keyCol.implicitHeight + 32
                radius: Appearance.rounding.large
                color: Appearance.colors.colLayer2
                border.width: 1
                border.color: Appearance.colors.colLayer0Border
                z: 5

                ColumnLayout {
                    id: keyCol
                    anchors {
                        fill: parent
                        margins: 16
                    }
                    spacing: 10

                    RowLayout {
                        spacing: 8
                        MaterialSymbol {
                            text: "key"
                            iconSize: 22
                            color: Appearance.colors.colPrimary
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: Translation.tr("Connect %1").arg(ImageSearch.currentProviderInfo.name)
                            font.pixelSize: Appearance.font.pixelSize.large
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnLayer1
                        }
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        font.pixelSize: Appearance.font.pixelSize.small
                        color: Appearance.colors.colSubtext
                        text: Translation.tr("%1 requires a free personal API key. It will be stored securely in your system keyring.").arg(ImageSearch.currentProviderInfo.name)
                    }

                    RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 34
                        buttonRadius: Appearance.rounding.small
                        colBackground: Appearance.colors.colSecondaryContainer
                        colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                        onClicked: Qt.openUrlExternally(ImageSearch.currentProviderInfo.keyUrl)

                        contentItem: RowLayout {
                            anchors.centerIn: parent
                            spacing: 6
                            MaterialSymbol {
                                text: "open_in_new"
                                iconSize: 16
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                            StyledText {
                                text: Translation.tr("Get free %1 API key").arg(ImageSearch.currentProviderInfo.name)
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: Appearance.rounding.small
                        color: Appearance.colors.colLayer1
                        border.width: 1
                        border.color: apiKeyField.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                        TextInput {
                            id: apiKeyField
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            color: Appearance.colors.colOnLayer1
                            selectionColor: Appearance.colors.colPrimary
                            selectedTextColor: Appearance.colors.colOnPrimary
                            font.pixelSize: Appearance.font.pixelSize.small
                            clip: true
                            onAccepted: saveKeyBtn.clicked()

                            StyledText {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                visible: apiKeyField.text.length === 0
                                text: Translation.tr("Paste API key here...")
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colSubtext
                            }
                        }
                    }

                    RippleButton {
                        id: saveKeyBtn
                        Layout.fillWidth: true
                        implicitHeight: 36
                        buttonRadius: Appearance.rounding.small
                        enabled: apiKeyField.text.trim().length > 0
                        colBackground: enabled ? Appearance.colors.colPrimary : Appearance.colors.colLayer1
                        colBackgroundHover: Appearance.colors.colPrimaryHover
                        onClicked: {
                            const key = apiKeyField.text.trim()
                            if (key.length === 0) return
                            apiKeyField.text = ""
                            ImageSearch.setApiKey(ImageSearch.currentProvider, key)
                        }

                        contentItem: StyledText {
                            anchors.centerIn: parent
                            text: Translation.tr("Save key & load")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.DemiBold
                            color: saveKeyBtn.enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                        }
                    }
                }
            }

            // Error banner
            Rectangle {
                visible: !ImageSearch.needsApiKey && ImageSearch.errorMessage.length > 0
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 4
                }
                z: 4
                implicitHeight: errRow.implicitHeight + 16
                radius: Appearance.rounding.small
                color: Appearance.colors.colErrorContainer

                RowLayout {
                    id: errRow
                    anchors {
                        fill: parent
                        margins: 8
                    }
                    spacing: 8

                    MaterialSymbol {
                        text: "error_outline"
                        iconSize: 18
                        color: Appearance.colors.colOnErrorContainer
                    }
                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: ImageSearch.errorMessage
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colOnErrorContainer
                    }
                    RippleButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.full
                        colBackground: "transparent"
                        onClicked: ImageSearch.refresh()
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "refresh"
                            iconSize: 16
                            color: Appearance.colors.colOnErrorContainer
                        }
                    }
                }
            }

            ScrollEdgeFade {
                z: 1
                target: masonryFlickable
                vertical: true
            }

            // 2-Column Pinterest-style Masonry Flickable
            Flickable {
                id: masonryFlickable
                anchors.fill: parent
                visible: !ImageSearch.needsApiKey
                clip: true
                boundsBehavior: Flickable.DragOverBounds
                flickDeceleration: 3000

                readonly property real columnGap: 8
                readonly property real colWidth: Math.max(80, Math.floor((width - columnGap) / 2))

                contentWidth: width
                contentHeight: masonryContent.implicitHeight + 16

                ColumnLayout {
                    id: masonryContent
                    width: masonryFlickable.width
                    spacing: 10

                    Row {
                        id: columnsRow
                        Layout.fillWidth: true
                        spacing: masonryFlickable.columnGap

                        Column {
                            id: leftColumn
                            width: masonryFlickable.colWidth
                            spacing: masonryFlickable.columnGap

                            Repeater {
                                model: leftModel
                                delegate: ExploreCard {
                                    required property var model
                                    cardWidth: masonryFlickable.colWidth
                                    imageData: ({
                                        id: model.itemId,
                                        title: model.title,
                                        subtitle: model.subtitle,
                                        width: model.imgWidth,
                                        height: model.imgHeight,
                                        aspectRatio: model.aspectRatio,
                                        previewUrl: model.previewUrl,
                                        fullUrl: model.fullUrl,
                                        sourceUrl: model.sourceUrl,
                                        isGif: model.isGif,
                                        isNsfw: model.isNsfw,
                                        manualPreview: model.manualPreview,
                                        provider: model.provider
                                    })
                                }
                            }
                        }

                        Column {
                            id: rightColumn
                            width: masonryFlickable.colWidth
                            spacing: masonryFlickable.columnGap

                            Repeater {
                                model: rightModel
                                delegate: ExploreCard {
                                    required property var model
                                    cardWidth: masonryFlickable.colWidth
                                    imageData: ({
                                        id: model.itemId,
                                        title: model.title,
                                        subtitle: model.subtitle,
                                        width: model.imgWidth,
                                        height: model.imgHeight,
                                        aspectRatio: model.aspectRatio,
                                        previewUrl: model.previewUrl,
                                        fullUrl: model.fullUrl,
                                        sourceUrl: model.sourceUrl,
                                        isGif: model.isGif,
                                        isNsfw: model.isNsfw,
                                        manualPreview: model.manualPreview,
                                        provider: model.provider
                                    })
                                }
                            }
                        }
                    }

                    // Load more button at bottom of feed
                    RippleButton {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 4
                        Layout.bottomMargin: 8
                        visible: ImageSearch.items.length > 0 && ImageSearch.runningRequests === 0
                        implicitWidth: loadMoreRow.implicitWidth + 28
                        implicitHeight: 34
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colSecondaryContainer
                        colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                        colRipple: Appearance.colors.colSecondaryContainerActive
                        onClicked: ImageSearch.loadMore()

                        contentItem: RowLayout {
                            id: loadMoreRow
                            anchors.centerIn: parent
                            spacing: 6
                            MaterialSymbol {
                                text: "expand_more"
                                iconSize: 18
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                            StyledText {
                                text: ImageSearch.currentProvider === "memes"
                                    ? Translation.tr("Load more memes")
                                    : Translation.tr("Load more")
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.Medium
                                color: Appearance.colors.colOnSecondaryContainer
                            }
                        }
                    }
                }

                onDragEnded: {
                    if (verticalOvershoot > root.pullLoadingGap && ImageSearch.items.length > 0) {
                        root.pullLoading = true
                        ImageSearch.loadMore()
                    }
                }
            }

            PagePlaceholder {
                z: 2
                shown: !ImageSearch.needsApiKey
                    && ImageSearch.items.length === 0
                    && ImageSearch.runningRequests === 0
                    && ImageSearch.errorMessage.length === 0
                icon: "photo_library"
                title: Translation.tr("Memes & Pics")
                description: Translation.tr("Search for pictures, memes, or GIFs below")
                shape: MaterialShape.Shape.Bun
            }

            MaterialLoadingIndicator {
                z: 4
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 18
                }
                loading: root.pullLoading || ImageSearch.runningRequests > 0
                scale: loading ? 1 : 0
                Behavior on scale {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }
        }

        // Bottom search bar
        Rectangle {
            id: searchContainer
            Layout.fillWidth: true
            radius: root.neumorph ? NeumorphTheme.radiusTile : (Appearance.rounding.normal - 2)
            color: root.neumorph ? "transparent" : Appearance.colors.colLayer2
            implicitHeight: searchLayout.implicitHeight + 10

            NeumorphSurface {
                visible: root.neumorph
                anchors.fill: parent
                radius: searchContainer.radius
                inset: true
                insetDepth: 4.5
                insetBlur: 9.0
                surfaceColor: NeumorphTheme.surfaceInsetDeep
            }

            ColumnLayout {
                id: searchLayout
                anchors {
                    fill: parent
                    margins: 5
                }
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    StyledTextArea {
                        id: searchInput
                        Layout.fillWidth: true
                        wrapMode: TextArea.NoWrap
                        padding: 8
                        color: activeFocus ? Appearance.m3colors.m3onSurface : Appearance.m3colors.m3onSurfaceVariant
                        renderType: Text.NativeRendering
                        placeholderText: ImageSearch.currentProviderInfo?.placeholder ?? Translation.tr("Search pictures...")
                        background: null

                        Keys.onPressed: (event) => {
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.submitSearch(searchInput.text)
                                event.accepted = true
                            }
                        }
                    }

                    RippleButton {
                        implicitWidth: 36
                        implicitHeight: 36
                        buttonRadius: Appearance.rounding.small
                        visible: searchInput.text.length > 0
                        colBackground: "transparent"
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        onClicked: {
                            searchInput.clear()
                            searchInput.forceActiveFocus()
                        }
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 18
                            color: Appearance.colors.colSubtext
                        }
                    }

                    RippleButton {
                        id: searchBtn
                        implicitWidth: 38
                        implicitHeight: 38
                        buttonRadius: Appearance.rounding.small
                        toggled: true
                        colBackground: Appearance.colors.colPrimary
                        colBackgroundHover: Appearance.colors.colPrimaryHover
                        colRipple: Appearance.colors.colPrimaryActive
                        onClicked: root.submitSearch(searchInput.text)

                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "search"
                            iconSize: 20
                            color: Appearance.colors.colOnPrimary
                        }
                    }
                }

                // Bottom controls row
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 4
                    spacing: 6

                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Click to copy · Right-click for menu")
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: Appearance.colors.colSubtext
                        elide: Text.ElideRight
                    }

                    // NSFW filter toggle (for providers that support it)
                    RowLayout {
                        visible: ImageSearch.currentProviderInfo?.supportsNsfw ?? false
                        spacing: 2

                        StyledText {
                            text: Translation.tr("NSFW")
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colSubtext
                        }
                        StyledSwitch {
                            id: nsfwSwitch
                            scale: 0.58
                            checked: Persistent.states.explore.allowNsfw
                            onCheckedChanged: {
                                if (Persistent.states.explore.allowNsfw !== checked) {
                                    Persistent.states.explore.allowNsfw = checked
                                }
                            }
                        }
                    }

                    RippleButton {
                        implicitWidth: 28
                        implicitHeight: 28
                        buttonRadius: Appearance.rounding.full
                        colBackground: "transparent"
                        colBackgroundHover: Appearance.colors.colLayer1Hover
                        onClicked: ImageSearch.refresh()
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            text: "refresh"
                            iconSize: 16
                            color: Appearance.colors.colOnLayer1
                        }
                        StyledToolTip { text: Translation.tr("Refresh feed") }
                    }
                }
            }
        }
    }
}
