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

    property int historyCursor: -1

    readonly property var quickExamples: [
        "100 USD to UZS",
        "25 C to F",
        "1024 MiB to GB",
        "0xFF to bin",
        "15% of 240",
        "2^16",
        "100 EUR to USD"
    ]

    function focusInput() {
        exprField.forceActiveFocus()
    }

    Timer {
        id: evalDebounce
        interval: 120
        repeat: false
        onTriggered: ToolboxService.evaluate(exprField.text, false)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // Expression input box
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Math.max(46, exprRow.implicitHeight + 8)
            radius: Appearance.rounding.normal
            color: Appearance.colors.colLayer2
            border.width: 1
            border.color: exprField.activeFocus ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

            RowLayout {
                id: exprRow
                anchors {
                    fill: parent
                    leftMargin: 10
                    rightMargin: 6
                    topMargin: 4
                    bottomMargin: 4
                }
                spacing: 4

                StyledTextArea {
                    id: exprField
                    Layout.fillWidth: true
                    wrapMode: TextArea.NoWrap
                    padding: 6
                    font.family: Appearance.font.family.monospace
                    font.pixelSize: Appearance.font.pixelSize.normal
                    color: Appearance.colors.colOnLayer1
                    placeholderText: Translation.tr("2+2, 100 USD to UZS, 25 C to F...")
                    background: null

                    onTextChanged: {
                        root.historyCursor = -1
                        if (text.trim().length === 0) {
                            evalDebounce.stop()
                            ToolboxService.evaluate("", false)
                        } else {
                            evalDebounce.restart()
                        }
                    }

                    Keys.onPressed: (event) => {
                        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            evalDebounce.stop()
                            ToolboxService.evaluate(exprField.text, true)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            if (ToolboxService.history.length > 0) {
                                root.historyCursor = Math.min(ToolboxService.history.length - 1, root.historyCursor + 1)
                                exprField.text = ToolboxService.history[root.historyCursor].expr
                                exprField.cursorPosition = exprField.text.length
                            }
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            if (root.historyCursor > 0) {
                                root.historyCursor--
                                exprField.text = ToolboxService.history[root.historyCursor].expr
                                exprField.cursorPosition = exprField.text.length
                            } else if (root.historyCursor === 0) {
                                root.historyCursor = -1
                                exprField.clear()
                            }
                            event.accepted = true
                        }
                    }
                }

                RippleButton {
                    visible: exprField.text.length > 0
                    implicitWidth: 32
                    implicitHeight: 32
                    buttonRadius: Appearance.rounding.full
                    colBackground: "transparent"
                    colBackgroundHover: Appearance.colors.colLayer1Hover
                    onClicked: {
                        exprField.clear()
                        exprField.forceActiveFocus()
                    }
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "close"
                        iconSize: 17
                        color: Appearance.colors.colSubtext
                    }
                }

                RippleButton {
                    implicitWidth: 34
                    implicitHeight: 34
                    buttonRadius: Appearance.rounding.small
                    enabled: exprField.text.trim().length > 0
                    colBackground: enabled ? Appearance.colors.colPrimary : Appearance.colors.colLayer1
                    colBackgroundHover: Appearance.colors.colPrimaryHover
                    onClicked: {
                        evalDebounce.stop()
                        ToolboxService.evaluate(exprField.text, true)
                    }
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        text: "keyboard_return"
                        iconSize: 18
                        color: enabled ? Appearance.colors.colOnPrimary : Appearance.colors.colSubtext
                    }
                    StyledToolTip { text: Translation.tr("Evaluate & save to history") }
                }
            }
        }

        // Live result card (1-click copy)
        RippleButton {
            id: resultCard
            readonly property bool hasResult: ToolboxService.liveResult.length > 0
            readonly property bool hasError: ToolboxService.liveError.length > 0

            Layout.fillWidth: true
            implicitHeight: Math.max(66, resultCol.implicitHeight + 22)
            buttonRadius: Appearance.rounding.normal
            enabled: hasResult
            colBackground: hasResult
                ? Appearance.colors.colPrimaryContainer
                : (hasError ? Appearance.colors.colErrorContainer : Appearance.colors.colLayer2)
            colBackgroundHover: hasResult ? Appearance.colors.colPrimaryContainerHover : Appearance.colors.colLayer2
            colRipple: Appearance.colors.colPrimaryContainerActive

            onClicked: {
                if (resultCard.hasResult) {
                    ToolboxService.copyText(ToolboxService.liveResult, Translation.tr("Result copied"))
                }
            }

            contentItem: RowLayout {
                anchors {
                    fill: parent
                    leftMargin: 14
                    rightMargin: 12
                    topMargin: 10
                    bottomMargin: 10
                }
                spacing: 10

                ColumnLayout {
                    id: resultCol
                    Layout.fillWidth: true
                    spacing: 2

                    StyledText {
                        Layout.fillWidth: true
                        text: resultCard.hasResult
                            ? Translation.tr("Result · Click to copy")
                            : (resultCard.hasError ? Translation.tr("Error") : Translation.tr("Live result"))
                        font.pixelSize: Appearance.font.pixelSize.smallest
                        color: resultCard.hasResult
                            ? Appearance.colors.colOnPrimaryContainer
                            : (resultCard.hasError ? Appearance.colors.colOnErrorContainer : Appearance.colors.colSubtext)
                        opacity: 0.75
                    }

                    StyledText {
                        Layout.fillWidth: true
                        wrapMode: Text.WrapAnywhere
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        font.family: Appearance.font.family.monospace
                        font.pixelSize: resultCard.hasResult
                            ? Appearance.font.pixelSize.larger
                            : Appearance.font.pixelSize.small
                        font.weight: resultCard.hasResult ? Font.Bold : Font.Normal
                        color: resultCard.hasResult
                            ? Appearance.colors.colOnPrimaryContainer
                            : (resultCard.hasError ? Appearance.colors.colOnErrorContainer : Appearance.colors.colSubtext)
                        text: resultCard.hasResult
                            ? ToolboxService.liveResult
                            : (resultCard.hasError ? ToolboxService.liveError : Translation.tr("Type math, units, currency, or hex/bin..."))
                    }
                }

                MaterialSymbol {
                    visible: resultCard.hasResult
                    text: "content_copy"
                    iconSize: 20
                    color: Appearance.colors.colOnPrimaryContainer
                    opacity: 0.85
                }
            }
        }

        // Quick-insert example chips
        Flickable {
            Layout.fillWidth: true
            implicitHeight: chipsRow.implicitHeight
            contentWidth: chipsRow.implicitWidth
            contentHeight: chipsRow.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            RowLayout {
                id: chipsRow
                spacing: 5

                Repeater {
                    model: root.quickExamples
                    delegate: RippleButton {
                        id: exChip
                        required property string modelData
                        implicitHeight: 28
                        implicitWidth: exLabel.implicitWidth + 18
                        buttonRadius: Appearance.rounding.full
                        colBackground: Appearance.colors.colLayer2
                        colBackgroundHover: Appearance.colors.colSecondaryContainerHover
                        colRipple: Appearance.colors.colSecondaryContainerActive
                        onClicked: {
                            exprField.text = modelData
                            exprField.cursorPosition = exprField.text.length
                            evalDebounce.stop()
                            ToolboxService.evaluate(modelData, false)
                            exprField.forceActiveFocus()
                        }

                        contentItem: StyledText {
                            id: exLabel
                            anchors.centerIn: parent
                            text: exChip.modelData
                            font.family: Appearance.font.family.monospace
                            font.pixelSize: Appearance.font.pixelSize.smallest
                            color: Appearance.colors.colOnLayer1
                        }
                    }
                }
            }
        }

        // History header
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            Layout.leftMargin: 4
            Layout.rightMargin: 2

            StyledText {
                Layout.fillWidth: true
                text: Translation.tr("History")
                font.pixelSize: Appearance.font.pixelSize.small
                font.weight: Font.DemiBold
                color: Appearance.colors.colSubtext
            }

            RippleButton {
                visible: ToolboxService.history.length > 0
                implicitHeight: 26
                implicitWidth: clearRow.implicitWidth + 14
                buttonRadius: Appearance.rounding.full
                colBackground: "transparent"
                colBackgroundHover: Appearance.colors.colLayer2Hover
                onClicked: ToolboxService.clearHistory()

                contentItem: RowLayout {
                    id: clearRow
                    anchors.centerIn: parent
                    spacing: 4
                    MaterialSymbol {
                        text: "delete_sweep"
                        iconSize: 15
                        color: Appearance.colors.colSubtext
                    }
                    StyledText {
                        text: Translation.tr("Clear")
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }
            }
        }

        // History list
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: historyList
                anchors.fill: parent
                clip: true
                spacing: 6
                model: ToolboxService.history

                delegate: Rectangle {
                    id: histItem
                    required property var modelData
                    width: historyList.width
                    implicitHeight: histRow.implicitHeight + 16
                    radius: Appearance.rounding.small
                    color: Appearance.colors.colLayer2

                    RowLayout {
                        id: histRow
                        anchors {
                            fill: parent
                            leftMargin: 12
                            rightMargin: 8
                            topMargin: 8
                            bottomMargin: 8
                        }
                        spacing: 8

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            StyledText {
                                Layout.fillWidth: true
                                text: histItem.modelData.expr
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: Appearance.font.pixelSize.smaller
                                color: Appearance.colors.colSubtext
                                elide: Text.ElideRight
                            }
                            StyledText {
                                Layout.fillWidth: true
                                text: histItem.modelData.result
                                font.family: Appearance.font.family.monospace
                                font.pixelSize: Appearance.font.pixelSize.normal
                                font.weight: Font.DemiBold
                                color: Appearance.colors.colOnLayer1
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    exprField.text = histItem.modelData.expr
                                    exprField.cursorPosition = exprField.text.length
                                    ToolboxService.evaluate(histItem.modelData.expr, false)
                                    exprField.forceActiveFocus()
                                }
                            }
                        }

                        RippleButton {
                            implicitWidth: 32
                            implicitHeight: 32
                            buttonRadius: Appearance.rounding.full
                            colBackground: "transparent"
                            colBackgroundHover: Appearance.colors.colLayer1Hover
                            onClicked: ToolboxService.copyText(histItem.modelData.result, Translation.tr("Result copied"))
                            contentItem: MaterialSymbol {
                                anchors.centerIn: parent
                                text: "content_copy"
                                iconSize: 16
                                color: Appearance.colors.colOnLayer1
                            }
                            StyledToolTip { text: Translation.tr("Copy result") }
                        }
                    }
                }
            }

            PagePlaceholder {
                shown: ToolboxService.history.length === 0
                icon: "calculate"
                title: Translation.tr("Calculator & Converter")
                description: Translation.tr("Press Enter to save calculations here.\nSupports math, units, currencies, hex & binary.")
                shape: MaterialShape.Shape.Cookie6Sided
            }
        }
    }
}
