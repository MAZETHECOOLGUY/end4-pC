pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root

    readonly property string subTab: {
        const t = Persistent.states.toolbox.encoderTab
        return (t === "encode" || t === "time") ? t : "gen"
    }

    readonly property var subTabs: [
        { key: "gen", icon: "auto_fix_high", label: Translation.tr("Generators") },
        { key: "encode", icon: "transform", label: Translation.tr("Encode / Hash") },
        { key: "time", icon: "schedule", label: Translation.tr("Timestamp") }
    ]

    // Generators state
    property string uuidValue: ""
    property string passwordValue: ""
    property int passwordLength: 20
    property bool pwUpper: true
    property bool pwLower: true
    property bool pwDigits: true
    property bool pwSymbols: true
    property string hexValue: ""
    property int hexBytes: 32

    // Encode / Hash state
    property string encodeMode: "base64" // "base64", "url", "hash"
    property bool encodeDirection: true  // true = encode, false = decode
    property string encodeOutput: ""
    property string encodeError: ""
    property string sha256Value: ""
    property string sha1Value: ""
    property string md5Value: ""

    // Timestamp state
    property real nowMs: Date.now()

    function focusInput() {
        if (root.subTab === "encode") encodeInput.forceActiveFocus()
        else if (root.subTab === "time") epochInput.forceActiveFocus()
    }

    function passwordFlags() {
        let f = ""
        if (root.pwUpper) f += "u"
        if (root.pwLower) f += "l"
        if (root.pwDigits) f += "d"
        if (root.pwSymbols) f += "s"
        return f.length > 0 ? f : "ld"
    }

    function regenAll() {
        ToolboxService.runUtility(["gen_all", String(root.passwordLength), root.passwordFlags(), String(root.hexBytes)], "", (res) => {
            if (res.uuid) root.uuidValue = res.uuid
            if (res.password) root.passwordValue = res.password
            if (res.hex) root.hexValue = res.hex
        })
    }

    function regenUuid() {
        ToolboxService.runUtility(["uuid"], "", (res) => {
            if (res.value) root.uuidValue = res.value
        })
    }

    function regenPassword() {
        ToolboxService.runUtility(["password", String(root.passwordLength), root.passwordFlags()], "", (res) => {
            if (res.value) root.passwordValue = res.value
        })
    }

    function regenHex() {
        ToolboxService.runUtility(["hex", String(root.hexBytes)], "", (res) => {
            if (res.value) root.hexValue = res.value
        })
    }

    function runTransform() {
        const text = encodeInput.text
        if (text.length === 0) {
            root.encodeOutput = ""
            root.encodeError = ""
            root.sha256Value = ""
            root.sha1Value = ""
            root.md5Value = ""
            return
        }

        if (root.encodeMode === "hash") {
            ToolboxService.runUtility(["hash"], text, (res) => {
                root.sha256Value = res.sha256 ?? ""
                root.sha1Value = res.sha1 ?? ""
                root.md5Value = res.md5 ?? ""
            })
            return
        }

        const cmd = root.encodeMode === "base64"
            ? (root.encodeDirection ? "b64enc" : "b64dec")
            : (root.encodeDirection ? "urlenc" : "urldec")

        ToolboxService.runUtility([cmd], text, (res) => {
            root.encodeOutput = res.value ?? ""
            root.encodeError = res.error ?? ""
        })
    }

    function formatRelative(targetMs) {
        const diffSec = Math.round((targetMs - root.nowMs) / 1000)
        const abs = Math.abs(diffSec)
        if (abs < 5) return Translation.tr("just now")
        let unitStr = ""
        if (abs < 60) unitStr = `${abs}s`
        else if (abs < 3600) unitStr = `${Math.floor(abs / 60)}m ${abs % 60}s`
        else if (abs < 86400) unitStr = `${Math.floor(abs / 3600)}h ${Math.floor((abs % 3600) / 60)}m`
        else unitStr = `${Math.floor(abs / 86400)}d ${Math.floor((abs % 86400) / 3600)}h`
        return diffSec >= 0 ? Translation.tr("in %1").arg(unitStr) : Translation.tr("%1 ago").arg(unitStr)
    }

    Timer {
        id: transformDebounce
        interval: 140
        repeat: false
        onTriggered: root.runTransform()
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.visible && root.subTab === "time" && GlobalStates.sidebarLeftOpen
        onTriggered: root.nowMs = Date.now()
    }

    Component.onCompleted: {
        root.regenAll()
    }

    // Reusable compact card container
    component ToolCard: Rectangle {
        default property alias body: cardBody.data
        Layout.fillWidth: true
        implicitHeight: cardBody.implicitHeight + 24
        radius: Appearance.rounding.normal
        color: Appearance.colors.colLayer2

        ColumnLayout {
            id: cardBody
            anchors {
                fill: parent
                margins: 12
            }
            spacing: 8
        }
    }

    // Reusable monospace copyable row
    component CopyValueRow: Rectangle {
        id: valRow
        required property string label
        required property string value
        Layout.fillWidth: true
        implicitHeight: valLayout.implicitHeight + 14
        radius: Appearance.rounding.small
        color: Appearance.colors.colLayer1

        RowLayout {
            id: valLayout
            anchors {
                fill: parent
                leftMargin: 10
                rightMargin: 6
                topMargin: 7
                bottomMargin: 7
            }
            spacing: 6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                StyledText {
                    visible: valRow.label.length > 0
                    text: valRow.label
                    font.pixelSize: Appearance.font.pixelSize.smallest
                    color: Appearance.colors.colSubtext
                }
                StyledText {
                    Layout.fillWidth: true
                    text: valRow.value || "—"
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colOnLayer1
                    wrapMode: Text.WrapAnywhere
                }
            }

            RippleButton {
                enabled: valRow.value.length > 0
                implicitWidth: 30
                implicitHeight: 30
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer2Hover
                onClicked: ToolboxService.copyText(valRow.value, valRow.label ? `${valRow.label} copied` : Translation.tr("Copied"))
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    text: "content_copy"
                    iconSize: 16
                    color: enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Sub-tab bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Repeater {
                model: root.subTabs
                delegate: RippleButton {
                    id: subBtn
                    required property var modelData
                    readonly property bool selected: root.subTab === modelData.key

                    Layout.fillWidth: true
                    implicitHeight: 32
                    buttonRadius: Appearance.rounding.full
                    colBackground: selected ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer2
                    colBackgroundHover: selected ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colLayer2Hover
                    colRipple: selected ? Appearance.colors.colSecondaryContainerActive : Appearance.colors.colLayer2Active
                    onClicked: {
                        Persistent.states.toolbox.encoderTab = modelData.key
                        if (modelData.key === "time") root.nowMs = Date.now()
                    }

                    contentItem: RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        MaterialSymbol {
                            text: subBtn.modelData.icon
                            iconSize: 15
                            color: subBtn.selected
                                ? Appearance.colors.colOnSecondaryContainer
                                : Appearance.colors.colOnLayer1
                        }
                        StyledText {
                            text: subBtn.modelData.label
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            font.weight: subBtn.selected ? Font.DemiBold : Font.Normal
                            color: subBtn.selected
                                ? Appearance.colors.colOnSecondaryContainer
                                : Appearance.colors.colOnLayer1
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Scrollable body
        Flickable {
            id: bodyFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: activeCol.implicitHeight + 12
            boundsBehavior: Flickable.StopAtBounds

            ColumnLayout {
                id: activeCol
                width: bodyFlick.width
                spacing: 8

                // ── 1. GENERATORS ──
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.subTab === "gen"
                    spacing: 8

                    // UUID v4
                    ToolCard {
                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("UUID v4")
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                            }
                            RippleButton {
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: root.regenUuid()
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "refresh"
                                    iconSize: 17
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledToolTip { text: Translation.tr("Regenerate UUID") }
                            }
                        }

                        CopyValueRow {
                            label: ""
                            value: root.uuidValue
                        }
                    }

                    // Password generator
                    ToolCard {
                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Password (%1 chars)").arg(root.passwordLength)
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                            }
                            RippleButton {
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: root.regenPassword()
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "refresh"
                                    iconSize: 17
                                    color: Appearance.colors.colOnLayer1
                                }
                                StyledToolTip { text: Translation.tr("Regenerate password") }
                            }
                        }

                        CopyValueRow {
                            label: ""
                            value: root.passwordValue
                        }

                        Slider {
                            id: pwSlider
                            Layout.fillWidth: true
                            from: 8
                            to: 64
                            stepSize: 1
                            value: root.passwordLength
                            onMoved: {
                                root.passwordLength = Math.round(value)
                                root.regenPassword()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            component FlagChip: RippleButton {
                                id: fchip
                                required property string textLabel
                                required property bool activeFlag
                                signal toggledFlag()
                                Layout.fillWidth: true
                                implicitHeight: 28
                                buttonRadius: Appearance.rounding.small
                                colBackground: activeFlag ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer1
                                colBackgroundHover: activeFlag ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer1Hover
                                onClicked: fchip.toggledFlag()
                                contentItem: StyledText {
                                    anchors.centerIn: parent
                                    text: fchip.textLabel
                                    font.family: Appearance.font.family.monospace
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: fchip.activeFlag ? Font.DemiBold : Font.Normal
                                    color: fchip.activeFlag
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colSubtext
                                }
                            }

                            FlagChip {
                                textLabel: "A-Z"
                                activeFlag: root.pwUpper
                                onToggledFlag: { root.pwUpper = !root.pwUpper; root.regenPassword() }
                            }
                            FlagChip {
                                textLabel: "a-z"
                                activeFlag: root.pwLower
                                onToggledFlag: { root.pwLower = !root.pwLower; root.regenPassword() }
                            }
                            FlagChip {
                                textLabel: "0-9"
                                activeFlag: root.pwDigits
                                onToggledFlag: { root.pwDigits = !root.pwDigits; root.regenPassword() }
                            }
                            FlagChip {
                                textLabel: "!@#"
                                activeFlag: root.pwSymbols
                                onToggledFlag: { root.pwSymbols = !root.pwSymbols; root.regenPassword() }
                            }
                        }
                    }

                    // Random Hex Token
                    ToolCard {
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4

                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Random Hex Token")
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                            }

                            Repeater {
                                model: [16, 32, 64]
                                delegate: RippleButton {
                                    id: byteBtn
                                    required property int modelData
                                    readonly property bool sel: root.hexBytes === modelData
                                    implicitWidth: 38
                                    implicitHeight: 24
                                    buttonRadius: Appearance.rounding.full
                                    colBackground: sel ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer1
                                    onClicked: {
                                        root.hexBytes = modelData
                                        root.regenHex()
                                    }
                                    contentItem: StyledText {
                                        anchors.centerIn: parent
                                        text: `${byteBtn.modelData}B`
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: byteBtn.sel
                                            ? Appearance.colors.colOnPrimaryContainer
                                            : Appearance.colors.colSubtext
                                    }
                                }
                            }

                            RippleButton {
                                implicitWidth: 30
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: root.regenHex()
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "refresh"
                                    iconSize: 17
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        CopyValueRow {
                            label: ""
                            value: root.hexValue
                        }
                    }
                }

                // ── 2. ENCODE / HASH ──
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.subTab === "encode"
                    spacing: 8

                    // Mode selector
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Repeater {
                            model: [
                                { key: "base64", label: "Base64" },
                                { key: "url", label: "URL" },
                                { key: "hash", label: Translation.tr("Hashes") }
                            ]
                            delegate: RippleButton {
                                id: modeBtn
                                required property var modelData
                                readonly property bool sel: root.encodeMode === modelData.key
                                Layout.fillWidth: true
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.small
                                colBackground: sel ? Appearance.colors.colPrimaryContainer : Appearance.colors.colLayer2
                                colBackgroundHover: sel ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer2Hover
                                onClicked: {
                                    root.encodeMode = modelData.key
                                    root.runTransform()
                                }
                                contentItem: StyledText {
                                    anchors.centerIn: parent
                                    text: modeBtn.modelData.label
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: modeBtn.sel ? Font.DemiBold : Font.Normal
                                    color: modeBtn.sel
                                        ? Appearance.colors.colOnPrimaryContainer
                                        : Appearance.colors.colOnLayer1
                                }
                            }
                        }
                    }

                    // Input card
                    ToolCard {
                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Input")
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colSubtext
                            }
                            RippleButton {
                                implicitHeight: 26
                                implicitWidth: pasteRow.implicitWidth + 14
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colLayer1
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: {
                                    ToolboxService.pasteClipboard((txt) => {
                                        encodeInput.text = txt
                                        root.runTransform()
                                    })
                                }
                                contentItem: RowLayout {
                                    id: pasteRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    MaterialSymbol {
                                        text: "content_paste"
                                        iconSize: 14
                                        color: Appearance.colors.colOnLayer1
                                    }
                                    StyledText {
                                        text: Translation.tr("Paste")
                                        font.pixelSize: Appearance.font.pixelSize.smallest
                                        color: Appearance.colors.colOnLayer1
                                    }
                                }
                            }
                            RippleButton {
                                visible: encodeInput.text.length > 0
                                implicitWidth: 26
                                implicitHeight: 26
                                buttonRadius: Appearance.rounding.full
                                colBackground: "transparent"
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: encodeInput.clear()
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "close"
                                    iconSize: 15
                                    color: Appearance.colors.colSubtext
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(76, Math.min(160, encodeInput.implicitHeight + 12))
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer1
                            border.width: 1
                            border.color: encodeInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border
                            clip: true

                            Flickable {
                                anchors.fill: parent
                                contentWidth: width
                                contentHeight: encodeInput.implicitHeight + 8
                                clip: true

                                StyledTextArea {
                                    id: encodeInput
                                    width: parent.width
                                    padding: 8
                                    wrapMode: TextArea.WrapAnywhere
                                    font.family: Appearance.font.family.monospace
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colOnLayer1
                                    placeholderText: Translation.tr("Enter or paste text...")
                                    background: null
                                    onTextChanged: transformDebounce.restart()
                                }
                            }
                        }

                        // Direction & Swap controls for Base64 / URL
                        RowLayout {
                            Layout.fillWidth: true
                            visible: root.encodeMode !== "hash"
                            spacing: 6

                            RippleButton {
                                Layout.fillWidth: true
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.small
                                colBackground: root.encodeDirection ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer1
                                onClicked: {
                                    root.encodeDirection = true
                                    root.runTransform()
                                }
                                contentItem: StyledText {
                                    anchors.centerIn: parent
                                    text: Translation.tr("Encode")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: root.encodeDirection ? Font.DemiBold : Font.Normal
                                    color: root.encodeDirection
                                        ? Appearance.colors.colOnSecondaryContainer
                                        : Appearance.colors.colSubtext
                                }
                            }

                            RippleButton {
                                Layout.fillWidth: true
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.small
                                colBackground: !root.encodeDirection ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer1
                                onClicked: {
                                    root.encodeDirection = false
                                    root.runTransform()
                                }
                                contentItem: StyledText {
                                    anchors.centerIn: parent
                                    text: Translation.tr("Decode")
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    font.weight: !root.encodeDirection ? Font.DemiBold : Font.Normal
                                    color: !root.encodeDirection
                                        ? Appearance.colors.colOnSecondaryContainer
                                        : Appearance.colors.colSubtext
                                }
                            }

                            RippleButton {
                                enabled: root.encodeOutput.length > 0
                                implicitWidth: 32
                                implicitHeight: 30
                                buttonRadius: Appearance.rounding.small
                                colBackground: Appearance.colors.colLayer1
                                colBackgroundHover: Appearance.colors.colLayer1Hover
                                onClicked: {
                                    const out = root.encodeOutput
                                    root.encodeDirection = !root.encodeDirection
                                    encodeInput.text = out
                                    root.runTransform()
                                }
                                contentItem: MaterialSymbol {
                                    anchors.centerIn: parent
                                    text: "swap_vert"
                                    iconSize: 18
                                    color: enabled ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext
                                }
                                StyledToolTip { text: Translation.tr("Swap output into input") }
                            }
                        }
                    }

                    // Output card for Base64 / URL
                    ToolCard {
                        visible: root.encodeMode !== "hash"

                        StyledText {
                            visible: root.encodeError.length > 0
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: root.encodeError
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colError
                        }

                        CopyValueRow {
                            visible: root.encodeError.length === 0
                            label: root.encodeDirection ? Translation.tr("Encoded") : Translation.tr("Decoded")
                            value: root.encodeOutput
                        }
                    }

                    // Hash results card
                    ToolCard {
                        visible: root.encodeMode === "hash"

                        CopyValueRow {
                            label: "SHA-256"
                            value: root.sha256Value
                        }
                        CopyValueRow {
                            label: "SHA-1"
                            value: root.sha1Value
                        }
                        CopyValueRow {
                            label: "MD5"
                            value: root.md5Value
                        }
                    }
                }

                // ── 3. TIMESTAMP ──
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.subTab === "time"
                    spacing: 8

                    // Live current epoch card
                    ToolCard {
                        StyledText {
                            text: Translation.tr("Current Unix Timestamp")
                            font.pixelSize: Appearance.font.pixelSize.small
                            font.weight: Font.DemiBold
                            color: Appearance.colors.colOnLayer1
                        }

                        CopyValueRow {
                            label: Translation.tr("Seconds")
                            value: String(Math.floor(root.nowMs / 1000))
                        }
                        CopyValueRow {
                            label: Translation.tr("Milliseconds")
                            value: String(Math.floor(root.nowMs))
                        }
                    }

                    // Epoch -> Date
                    ToolCard {
                        id: epochCard
                        readonly property var parsedEpochMs: {
                            const raw = epochInput.text.trim()
                            if (!/^-?\d+$/.test(raw)) return NaN
                            const num = Number(raw)
                            return Math.abs(num) < 1e11 ? num * 1000 : num
                        }
                        readonly property bool validEpoch: !isNaN(parsedEpochMs) && isFinite(parsedEpochMs)
                        readonly property var epochDate: validEpoch ? new Date(parsedEpochMs) : null

                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Epoch → Date")
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                            }
                            RippleButton {
                                implicitHeight: 26
                                implicitWidth: nowLabel1.implicitWidth + 16
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colLayer1
                                onClicked: epochInput.text = String(Math.floor(Date.now() / 1000))
                                contentItem: StyledText {
                                    id: nowLabel1
                                    anchors.centerIn: parent
                                    text: Translation.tr("Now")
                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer1
                            border.width: 1
                            border.color: epochInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                            TextInput {
                                id: epochInput
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnLayer1
                                selectionColor: Appearance.colors.colPrimary
                                selectedTextColor: Appearance.colors.colOnPrimary
                                clip: true

                                StyledText {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: epochInput.text.length === 0
                                    text: Translation.tr("Unix seconds or milliseconds...")
                                    font.family: Appearance.font.family.monospace
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }
                        }

                        CopyValueRow {
                            visible: epochCard.validEpoch
                            label: Translation.tr("Local")
                            value: epochCard.epochDate ? Qt.formatDateTime(epochCard.epochDate, "yyyy-MM-dd HH:mm:ss") : ""
                        }
                        CopyValueRow {
                            visible: epochCard.validEpoch
                            label: "UTC (ISO-8601)"
                            value: epochCard.epochDate ? epochCard.epochDate.toISOString() : ""
                        }
                        StyledText {
                            visible: epochCard.validEpoch
                            text: epochCard.validEpoch ? root.formatRelative(epochCard.parsedEpochMs) : ""
                            font.pixelSize: Appearance.font.pixelSize.smaller
                            color: Appearance.colors.colPrimary
                        }
                    }

                    // Date -> Epoch
                    ToolCard {
                        id: dateCard
                        readonly property real parsedDateMs: {
                            const raw = dateInput.text.trim()
                            if (raw.length === 0) return NaN
                            const normalized = raw.includes("T") ? raw : raw.replace(" ", "T")
                            return Date.parse(normalized)
                        }
                        readonly property bool validDate: !isNaN(parsedDateMs) && isFinite(parsedDateMs)

                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                Layout.fillWidth: true
                                text: Translation.tr("Date → Epoch")
                                font.pixelSize: Appearance.font.pixelSize.small
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                            }
                            RippleButton {
                                implicitHeight: 26
                                implicitWidth: nowLabel2.implicitWidth + 16
                                buttonRadius: Appearance.rounding.full
                                colBackground: Appearance.colors.colLayer1
                                onClicked: dateInput.text = Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm:ss")
                                contentItem: StyledText {
                                    id: nowLabel2
                                    anchors.centerIn: parent
                                    text: Translation.tr("Now")
                                    font.pixelSize: Appearance.font.pixelSize.smallest
                                    color: Appearance.colors.colOnLayer1
                                }
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: Appearance.rounding.small
                            color: Appearance.colors.colLayer1
                            border.width: 1
                            border.color: dateInput.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                            TextInput {
                                id: dateInput
                                anchors {
                                    fill: parent
                                    leftMargin: 10
                                    rightMargin: 10
                                }
                                verticalAlignment: TextInput.AlignVCenter
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: Appearance.font.pixelSize.small
                                color: Appearance.colors.colOnLayer1
                                selectionColor: Appearance.colors.colPrimary
                                selectedTextColor: Appearance.colors.colOnPrimary
                                clip: true

                                StyledText {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: dateInput.text.length === 0
                                    text: "YYYY-MM-DD HH:MM:SS"
                                    font.family: Appearance.font.family.monospace
                                    font.pixelSize: Appearance.font.pixelSize.smaller
                                    color: Appearance.colors.colSubtext
                                }
                            }
                        }

                        CopyValueRow {
                            visible: dateCard.validDate
                            label: Translation.tr("Seconds")
                            value: dateCard.validDate ? String(Math.floor(dateCard.parsedDateMs / 1000)) : ""
                        }
                        CopyValueRow {
                            visible: dateCard.validDate
                            label: Translation.tr("Milliseconds")
                            value: dateCard.validDate ? String(Math.floor(dateCard.parsedDateMs)) : ""
                        }
                    }
                }
            }
        }
    }
}
