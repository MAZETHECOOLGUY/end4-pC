import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.ii.sidebarRight.neumorph
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Widgets

Item {
    id: root
    required property var scopeRoot
    property int sidebarPadding: 10
    anchors.fill: parent
    property bool dropEnabled: Config.options.sidebar.drop.enable
    property bool translatorEnabled: Config.options.sidebar.translator.enable
    property bool exploreEnabled: Config.options.sidebar.explore.enable
    property bool toolboxEnabled: Config.options.sidebar.toolbox.enable
    property bool footballEnabled: Config.options.sidebar.football.enable

    readonly property var featurePages: [
        ...(root.dropEnabled ? [{"key": "drop", "icon": "share", "name": Translation.tr("Drop")}] : []),
        ...(root.translatorEnabled ? [{"key": "translator", "icon": "translate", "name": Translation.tr("Translator")}] : []),
        ...(root.toolboxEnabled ? [{"key": "toolbox", "icon": "handyman", "name": Translation.tr("Toolbox")}] : []),
        ...(root.footballEnabled ? [{"key": "sports", "icon": "sports", "name": Translation.tr("Sports")}] : []),
        ...(root.exploreEnabled ? [{"key": "explore", "icon": "photo_library", "name": Translation.tr("Memes & Pics")}] : [])
    ]
    readonly property var pageKeys: ["home", ...root.featurePages.map(page => page.key)]
    property string currentKey: "home"
    readonly property int currentIndex: Math.max(0, root.pageKeys.indexOf(root.currentKey))
    readonly property var currentPage: root.featurePages.find(page => page.key === root.currentKey) ?? null
    property bool restored: false
    property int direction: 1
    readonly property bool glassPage: ["toolbox", "sports", "drop", "explore", "translator"].includes(root.currentKey)
    readonly property bool neumorph: Config.options.sidebar.quickToggles.style === "neumorph"

    function goTo(key) {
        if (root.pageKeys.indexOf(key) < 0) key = "home"
        root.direction = root.pageKeys.indexOf(key) >= root.currentIndex ? 1 : -1
        root.currentKey = key
        if (Config.options.sidebar.leftRememberPage) Config.options.sidebar.leftLastPage = key
    }

    function step(delta) {
        const next = (root.currentIndex + delta + root.pageKeys.length) % root.pageKeys.length
        root.goTo(root.pageKeys[next])
    }

    function focusActiveItem() {
        const slot = pageStack.children.find(child => child.current === true)
        slot?.item?.forceActiveFocus()
    }

    Component.onCompleted: {
        const saved = Config.options.sidebar.leftLastPage
        if (Config.options.sidebar.leftRememberPage && root.pageKeys.indexOf(saved) >= 0) root.currentKey = saved
        root.restored = true
    }

    onPageKeysChanged: {
        if (root.restored && root.pageKeys.indexOf(root.currentKey) < 0) root.currentKey = "home"
    }

    Keys.onPressed: (event) => {
        if (event.modifiers === Qt.ControlModifier) {
            if (event.key === Qt.Key_PageDown) {
                root.step(1)
                event.accepted = true;
            }
            else if (event.key === Qt.Key_PageUp) {
                root.step(-1)
                event.accepted = true;
            }
        }
    }

    ColumnLayout {
        anchors {
            fill: parent
            margins: sidebarPadding
        }
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 40
            visible: root.currentKey !== "home"
            spacing: 8

            // Back button (Neumorph tactile pill or default RippleButton)
            Item {
                implicitWidth: 40
                implicitHeight: 40

                NeumorphSurface {
                    visible: root.neumorph
                    anchors.fill: parent
                    radius: 20
                    elevation: 3.5
                    pressed: backNeuMa.pressed
                    hovered: backNeuMa.containsMouse
                    surfaceColor: backNeuMa.pressed
                        ? NeumorphTheme.surfaceInset
                        : (backNeuMa.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)

                    MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: "arrow_back"
                        iconSize: Appearance.font.pixelSize.larger
                        color: NeumorphTheme.accent
                    }

                    MouseArea {
                        id: backNeuMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.goTo("home")
                    }
                }

                RippleButton {
                    visible: !root.neumorph
                    anchors.fill: parent
                    buttonRadius: Appearance.rounding.full
                    colBackground: Appearance.colors.colSecondaryContainer
                    colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                    colRipple: Appearance.colors.colSecondaryContainerActive
                    onClicked: root.goTo("home")
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: "arrow_back"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnSecondaryContainer
                    }
                }
            }

            MaterialSymbol {
                text: root.currentPage?.icon ?? ""
                fill: 1
                iconSize: Appearance.font.pixelSize.huge
                color: root.neumorph ? NeumorphTheme.accent : Appearance.colors.colPrimary
            }

            StyledText {
                Layout.fillWidth: true
                text: root.currentPage?.name ?? ""
                font.pixelSize: Appearance.font.pixelSize.larger
                font.weight: Font.DemiBold
                color: root.neumorph ? NeumorphTheme.textPrimary : Appearance.colors.colOnLayer0
                elide: Text.ElideRight
            }

            Repeater {
                model: root.featurePages.filter(page => page.key !== root.currentKey)
                delegate: Item {
                    id: quickNavItem
                    required property var modelData
                    implicitWidth: 36
                    implicitHeight: 36

                    NeumorphSurface {
                        visible: root.neumorph
                        anchors.fill: parent
                        radius: 18
                        elevation: 3.0
                        pressed: quickNeuMa.pressed
                        hovered: quickNeuMa.containsMouse
                        surfaceColor: quickNeuMa.pressed
                            ? NeumorphTheme.surfaceInset
                            : (quickNeuMa.containsMouse ? NeumorphTheme.surfaceHover : NeumorphTheme.surfaceRaised)

                        MaterialSymbol {
                            anchors.centerIn: parent
                            horizontalAlignment: Text.AlignHCenter
                            text: quickNavItem.modelData.icon
                            iconSize: Appearance.font.pixelSize.larger
                            color: quickNeuMa.containsMouse ? NeumorphTheme.accent : NeumorphTheme.textSecondary
                        }

                        MouseArea {
                            id: quickNeuMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.goTo(quickNavItem.modelData.key)
                        }
                        StyledToolTip {
                            text: quickNavItem.modelData.name
                            extraVisibleCondition: quickNeuMa.containsMouse
                        }
                    }

                    RippleButton {
                        visible: !root.neumorph
                        anchors.fill: parent
                        buttonRadius: Appearance.rounding.full
                        onClicked: root.goTo(quickNavItem.modelData.key)
                        contentItem: MaterialSymbol {
                            anchors.centerIn: parent
                            horizontalAlignment: Text.AlignHCenter
                            text: quickNavItem.modelData.icon
                            iconSize: Appearance.font.pixelSize.larger
                            color: Appearance.colors.colSubtext
                        }
                        StyledToolTip { text: quickNavItem.modelData.name }
                    }
                }
            }
        }

        Item {
            id: pagesContainer
            Layout.fillWidth: true
            Layout.fillHeight: true

            // Raised neumorphic surface card for sub-pages (home cards float directly on shell)
            NeumorphSurface {
                anchors.fill: parent
                visible: root.neumorph && root.currentKey !== "home"
                radius: NeumorphTheme.radiusCard
                elevation: 4.5
                surfaceColor: NeumorphTheme.surface
            }

            ClippingRectangle {
                id: pagesBox
                anchors.fill: parent
                radius: root.neumorph ? NeumorphTheme.radiusCard : Appearance.rounding.normal
                color: root.neumorph
                    ? "transparent"
                    : (root.glassPage && Config.options.background.widgets.glass.enable ? "transparent" : Appearance.colors.colLayer1)

                WindowGlass {
                    anchors.fill: parent
                    glassEnabled: !root.neumorph && (root.currentKey === "sports" || root.currentKey === "drop" || root.currentKey === "explore" || root.currentKey === "translator" || root.currentKey === "toolbox")
                    cardRadius: pagesBox.radius
                }

            Item { // Content pages
                id: pageStack
                anchors.fill: parent

                component PageSlot: SidebarPop {
                    id: slot
                    required property string pageKey
                    property bool enabledPage: true
                    property Component page: null
                    property bool lingering: false
                    property bool visited: false
                    readonly property bool current: root.currentKey === pageKey
                    readonly property bool isHome: pageKey === "home"
                    readonly property alias item: loader.item

                    anchors.fill: parent
                    active: current
                    visible: current || lingering
                    minScale: isHome ? 1 : 0.97
                    travelX: isHome ? 0 : root.direction * slot.width * 0.35
                    exitX: -travelX
                    travelY: 0
                    fade: !isHome
                    animIndex: 0
                    smooth: !isHome

                    Component.onCompleted: if (current) visited = true

                    onCurrentChanged: {
                        if (current) visited = true
                        if (!current) {
                            lingering = true
                            lingerTimer.restart()
                        }
                    }

                    Timer {
                        id: lingerTimer
                        interval: 760
                        onTriggered: slot.lingering = false
                    }

                    Loader {
                        id: loader
                        anchors.fill: parent
                        asynchronous: !slot.isHome
                        active: slot.enabledPage && (slot.isHome || slot.visited)
                        sourceComponent: slot.page
                        onLoaded: if (slot.isHome) item.active = Qt.binding(() => slot.current)
                    }
                }

                PageSlot { pageKey: "home"; page: home }
                PageSlot { pageKey: "drop"; enabledPage: root.dropEnabled; page: drop }
                PageSlot { pageKey: "translator"; enabledPage: root.translatorEnabled; page: translator }
                PageSlot { pageKey: "toolbox"; enabledPage: root.toolboxEnabled; page: toolbox }
                PageSlot { pageKey: "sports"; enabledPage: root.footballEnabled; page: football }
                PageSlot { pageKey: "explore"; enabledPage: root.exploreEnabled; page: explore }
            }
            }
        }

        Component {
            id: home
            SidebarHomePage {
                pages: root.featurePages
                onPageRequested: key => root.goTo(key)
            }
        }
        Component {
            id: drop
            Drop {}
        }
        Component {
            id: translator
            Translator {}
        }
        Component {
            id: toolbox
            Toolbox {}
        }
        Component {
            id: football
            FootballPage {}
        }
        Component {
            id: explore
            Explore {}
        }
    }
}
