pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import M3Shapes as M3
import qs.Core
import qs.Components.Shapes
import qs.Components.Visual

// Formatted Markdown viewer for dashboard notes
Item {
    id: root

    property string rawText: ""
    property color accentColor: Theming.primary
    property bool hasCustomColor: false
    readonly property var blocks: parseMarkdown(root.rawText)

    signal editRequested(int charIndex)

    function parseMarkdown(text) {
        if (!text || text.trim().length === 0)
            return []

        const lines = text.split("\n")
        const blocks = []

        let inCodeBlock = false
        let codeLines = []
        let codeStartIdx = 0
        let codeCharOffset = 0
        let currentOffset = 0

        for (let i = 0; i < lines.length; i++) {
            const line = lines[i]
            const trimmed = line.trim()

            if (inCodeBlock) {
                if (trimmed.startsWith("```")) {
                    inCodeBlock = false
                    blocks.push({
                        type: "code",
                        content: codeLines.join("\n"),
                        key: "code_" + codeStartIdx,
                        charOffset: codeCharOffset,
                        lineIndex: codeStartIdx
                    })
                    codeLines = []
                } else {
                    codeLines.push(line)
                }
                currentOffset += line.length + 1
                continue
            }

            if (trimmed.startsWith("```")) {
                inCodeBlock = true
                codeLines = []
                codeStartIdx = i
                codeCharOffset = currentOffset
                currentOffset += line.length + 1
                continue
            }

            if (trimmed.length === 0) {
                blocks.push({
                    type: "spacer",
                    content: "",
                    key: "sp_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
                currentOffset += line.length + 1
                continue
            }

            if (trimmed.startsWith("### ")) {
                blocks.push({
                    type: "h3",
                    content: trimmed.substring(4),
                    key: "h3_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else if (trimmed.startsWith("## ")) {
                blocks.push({
                    type: "h2",
                    content: trimmed.substring(3),
                    key: "h2_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else if (trimmed.startsWith("# ")) {
                blocks.push({
                    type: "h1",
                    content: trimmed.substring(2),
                    key: "h1_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else if (trimmed === "---" || trimmed === "***" || trimmed === "___") {
                blocks.push({
                    type: "hr",
                    content: "",
                    key: "hr_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else if (/^\d+[\.\)]\s+/.test(trimmed)) {
                const match = trimmed.match(/^(\d+)[\.\)]\s+(.*)/)
                const num = match ? match[1] : "1"
                const itemText = match ? match[2] : trimmed
                blocks.push({
                    type: "ordered_item",
                    number: num,
                    content: itemText,
                    key: "o_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else if (/^[\*\-\+]\s+/.test(trimmed)) {
                const itemText = trimmed.replace(/^[\*\-\+]\s+/, "")
                blocks.push({
                    type: "unordered_item",
                    content: itemText,
                    key: "u_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else if (trimmed.startsWith("> ") || trimmed === ">") {
                blocks.push({
                    type: "quote",
                    content: trimmed.length > 2 ? trimmed.substring(2) : "",
                    key: "q_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            } else {
                blocks.push({
                    type: "p",
                    content: line,
                    key: "p_" + i,
                    charOffset: currentOffset,
                    lineIndex: i
                })
            }
            currentOffset += line.length + 1
        }

        if (inCodeBlock && codeLines.length > 0) {
            blocks.push({
                type: "code",
                content: codeLines.join("\n"),
                key: "code_" + codeStartIdx,
                charOffset: codeCharOffset,
                lineIndex: codeStartIdx
            })
        }

        return blocks
    }

    function requestEdit(charIndex) {
        root.editRequested(charIndex !== undefined ? charIndex : 0)
    }

    Flickable {
        id: markdownFlickable

        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: blockColumn.implicitHeight

        MatusTrackpadWheel {
            flickable: markdownFlickable
        }

        MouseArea {
            anchors.fill: parent
            z: -1
            cursorShape: Qt.PointingHandCursor
            onDoubleClicked: root.requestEdit(root.rawText.length)
        }

        ColumnLayout {
            id: blockColumn

            width: markdownFlickable.width
            spacing: Theming.spacingSm

            // Empty state placeholder
            Item {
                Layout.fillWidth: true
                implicitHeight: Math.round(140 * Theming.paddingMultiplier)
                visible: root.blocks.length === 0

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.requestEdit(0)
                    onDoubleClicked: root.requestEdit(0)
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: Theming.spacingSm

                    MatusIcon {
                        Layout.alignment: Qt.AlignHCenter
                        text: "edit_note"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.pixelSize: Theming.iconSizeLg
                    }

                    MatusText {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Double-click to start writing in Markdown…"
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
                        size: Theming.fontSizeNormal
                    }
                }
            }

            // Blocks Repeater
            Repeater {
                model: root.blocks

                delegate: Item {
                    id: blockDelegate

                    required property var modelData
                    required property int index

                    Layout.fillWidth: true
                    implicitHeight: blockLoader.implicitHeight

                    MouseArea {
                        anchors.fill: parent
                        onDoubleClicked: root.requestEdit(blockDelegate.modelData.charOffset || 0)
                    }

                    Loader {
                        id: blockLoader

                        width: parent.width
                        sourceComponent: {
                            switch (blockDelegate.modelData.type) {
                            case "h1":
                                return compH1
                            case "h2":
                                return compH2
                            case "h3":
                                return compH3
                            case "hr":
                                return compHr
                            case "quote":
                                return compQuote
                            case "code":
                                return compCode
                            case "ordered_item":
                                return compOrdered
                            case "unordered_item":
                                return compUnordered
                            case "spacer":
                                return compSpacer
                            case "p":
                            default:
                                return compP
                            }
                        }

                        Binding {
                            target: blockLoader.item
                            property: "blockData"
                            value: blockDelegate.modelData
                        }
                    }
                }
            }
        }

        ScrollBar.vertical: MatusScrollBar {
            flickable: markdownFlickable
        }
    }

    Component {
        id: compH1

        MatusText {
            property var blockData: null

            width: parent ? parent.width : 0
            text: blockData ? (blockData.content || "") : ""
            size: Theming.fontSizeLarge
            weight: MatusText.Weight.Bold
            wrapMode: Text.Wrap
            textFormat: Text.MarkdownText
            linkColor: root.accentColor
            onLinkActivated: url => Qt.openUrlExternally(url)
        }
    }

    Component {
        id: compH2

        MatusText {
            property var blockData: null

            width: parent ? parent.width : 0
            text: blockData ? (blockData.content || "") : ""
            size: Theming.fontSizeNormal
            weight: MatusText.Weight.DemiBold
            wrapMode: Text.Wrap
            textFormat: Text.MarkdownText
            linkColor: root.accentColor
            onLinkActivated: url => Qt.openUrlExternally(url)
        }
    }

    Component {
        id: compH3

        MatusText {
            property var blockData: null

            width: parent ? parent.width : 0
            text: blockData ? (blockData.content || "") : ""
            size: Theming.fontSizeSmall
            weight: MatusText.Weight.Medium
            color: Theming.withAlpha(Theming.surfaceOn, Theming.opacitySecondary)
            wrapMode: Text.Wrap
            textFormat: Text.MarkdownText
            linkColor: root.accentColor
            onLinkActivated: url => Qt.openUrlExternally(url)
        }
    }

    Component {
        id: compHr

        Item {
            property var blockData: null

            width: parent ? parent.width : 0
            implicitHeight: Math.round(14 * Theming.paddingMultiplier)

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 1
                color: Theming.withAlpha(Theming.surfaceOn, 0.12)
            }
        }
    }

    Component {
        id: compQuote

        Rectangle {
            id: quoteBox

            property var blockData: null

            width: parent ? parent.width : 0
            implicitHeight: quoteText.implicitHeight + Theming.spacingSm * 2
            radius: Theming.radiusSm
            color: Theming.withAlpha(root.accentColor, 0.08)

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 3
                radius: 1.5
                color: root.accentColor
            }

            MatusText {
                id: quoteText

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Theming.spacingMd
                anchors.rightMargin: Theming.spacingSm
                text: quoteBox.blockData ? (quoteBox.blockData.content || "") : ""
                size: Theming.fontSizeSmall
                color: Theming.withAlpha(Theming.surfaceOn, 0.85)
                font.italic: true
                wrapMode: Text.Wrap
                textFormat: Text.MarkdownText
                linkColor: root.accentColor
                onLinkActivated: url => Qt.openUrlExternally(url)
            }
        }
    }

    Component {
        id: compCode

        Rectangle {
            id: codeBox

            property var blockData: null
            property bool codeCopied: false

            width: parent ? parent.width : 0
            implicitHeight: codeCol.implicitHeight + Theming.spacingSm * 2
            radius: Theming.radiusSm
            color: Theming.surfaceContainerHighest

            Timer {
                id: codeCopyTimer

                interval: 1500
                onTriggered: codeBox.codeCopied = false
            }

            ColumnLayout {
                id: codeCol

                anchors.fill: parent
                anchors.margins: Theming.spacingSm
                spacing: Theming.spacingSm

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theming.spacingSm

                    MatusText {
                        text: "code"
                        size: Theming.fontSizeSmallie
                        color: Theming.withAlpha(Theming.surfaceOn, Theming.opacityHint)
                        font.family: Theming.fontFamilyMono
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    TintedIconButton {
                        buttonSize: Math.round(24 * Theming.paddingMultiplier)
                        iconSize: Theming.iconSizeSm
                        iconName: codeBox.codeCopied ? "check" : "content_copy"
                        active: codeBox.codeCopied
                        flat: true
                        onClicked: {
                            const content = codeBox.blockData ? (codeBox.blockData.content || "") : ""
                            Quickshell.clipboardText = content
                            codeBox.codeCopied = true
                            codeCopyTimer.restart()
                        }
                    }
                }

                MatusText {
                    Layout.fillWidth: true
                    text: codeBox.blockData ? (codeBox.blockData.content || "") : ""
                    size: Theming.fontSizeSmallie
                    font.family: Theming.fontFamilyMono
                    wrapMode: Text.Wrap
                    color: Theming.surfaceOn
                }
            }
        }
    }

    Component {
        id: compOrdered

        RowLayout {
            property var blockData: null

            width: parent ? parent.width : 0
            spacing: Theming.spacingSm

            MatusText {
                text: (blockData ? (blockData.number || "1") : "1") + "."
                size: Theming.fontSizeSmall
                weight: MatusText.Weight.Medium
                color: root.accentColor
            }

            MatusText {
                Layout.fillWidth: true
                text: blockData ? (blockData.content || "") : ""
                size: Theming.fontSizeSmall
                wrapMode: Text.Wrap
                textFormat: Text.MarkdownText
                linkColor: root.accentColor
                onLinkActivated: url => Qt.openUrlExternally(url)
            }
        }
    }

    Component {
        id: compUnordered

        RowLayout {
            property var blockData: null

            width: parent ? parent.width : 0
            spacing: Theming.spacingSm

            MaterialShape {
                Layout.alignment: Qt.AlignVCenter
                implicitSize: Math.round(8 * Theming.paddingMultiplier)
                shape: M3.MaterialShape.Shape.Circle
                color: root.accentColor
            }

            MatusText {
                Layout.fillWidth: true
                text: blockData ? (blockData.content || "") : ""
                size: Theming.fontSizeSmall
                wrapMode: Text.Wrap
                textFormat: Text.MarkdownText
                linkColor: root.accentColor
                onLinkActivated: url => Qt.openUrlExternally(url)
            }
        }
    }

    Component {
        id: compP

        MatusText {
            property var blockData: null

            width: parent ? parent.width : 0
            text: blockData ? (blockData.content || "") : ""
            size: Theming.fontSizeSmall
            wrapMode: Text.Wrap
            textFormat: Text.MarkdownText
            linkColor: root.accentColor
            onLinkActivated: url => Qt.openUrlExternally(url)
        }
    }

    Component {
        id: compSpacer

        Item {
            property var blockData: null

            width: parent ? parent.width : 0
            implicitHeight: Math.round(6 * Theming.paddingMultiplier)
        }
    }
}
