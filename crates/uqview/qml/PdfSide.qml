import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.uqview.app
import org.uqview.pdf
import "logic.js" as L
import "pdf.js" as P

// The PDF's side panel: its pages as thumbnails, its table of contents (when it has one) and its
// details. A click on a page or a heading goes there.
Rectangle {
    id: side

    required property var doc
    property var pages: []
    property int current: 0
    property var info: ({})
    // "pages", "contents" or "details".
    property string tab: "pages"
    readonly property var outline: doc.status === "ready" ? JSON.parse(doc.outlineJson) : []
    readonly property var docInfo: doc.status === "ready" ? JSON.parse(doc.infoJson) : ({})
    signal picked(int page, real top)

    onCurrentChanged: if (visible) thumbs.positionViewAtIndex(current, ListView.Contain)
    onVisibleChanged: if (visible) Qt.callLater(thumbs.positionViewAtIndex, current, ListView.Center)

    implicitWidth: 220
    color: Theme.surface
    clip: true
    Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Theme.border; z: 2 }

    component TabButton: QQC2.AbstractButton {
        id: tb
        property string key: ""
        Layout.fillWidth: true
        implicitHeight: 30
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        onClicked: side.tab = key
        background: UqPick {
            id: tabPick
            radius: Math.max(4, Theme.radiusControl)
            selected: side.tab === tb.key
            hovered: tb.hovered
            focused: tb.visualFocus
        }
        contentItem: QQC2.Label {
            textFormat: Text.PlainText
            text: tb.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: side.tab === tb.key ? tabPick.ink : Theme.textMuted
            font.family: Theme.fontUi
            font.pointSize: Theme.smallSize
            font.bold: side.tab === tb.key
        }
    }
    component Field: ColumnLayout {
        property string label: ""
        property string value: ""
        visible: value !== ""
        spacing: 2
        Layout.fillWidth: true
        QQC2.Label { text: parent.label; color: Theme.textMuted; font.family: Theme.fontUi; font.pointSize: Theme.smallSize; textFormat: Text.PlainText }
        QQC2.Label { Layout.fillWidth: true; text: parent.value; color: Theme.text; font.family: Theme.fontUi; font.pointSize: Theme.bodySize; wrapMode: Text.Wrap; textFormat: Text.PlainText }
    }

    RowLayout {
        id: tabs
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        spacing: 4
        TabButton { key: "pages"; text: "Pages" }
        TabButton { key: "contents"; text: "Contents"; visible: side.outline.length > 0 }
        TabButton { key: "details"; text: "Details" }
    }

    ListView {
        id: thumbs
        anchors.top: tabs.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: side.tab === "pages"
        clip: true
        model: side.visible ? side.pages.length : 0
        cacheBuffer: 400
        QQC2.ScrollBar.vertical: UqScrollBar {}
        delegate: Item {
            id: cell
            required property int index
            readonly property var size: side.pages[index] || [612, 792]
            width: thumbs.width - thumbs.QQC2.ScrollBar.vertical.room
            height: thumb.height + 30
            PdfPage {
                id: thumb
                anchors.horizontalCenter: parent.horizontalCenter
                y: 6
                width: Math.min(140, cell.size[0] / cell.size[1] * 180)
                height: width * cell.size[1] / cell.size[0]
                document: side.doc
                page: cell.index
                maxPixels: 500
            }
            Rectangle {
                anchors.fill: thumb
                anchors.margins: -3
                radius: 3
                color: "transparent"
                border.width: cell.index === side.current ? 2 : 1
                border.color: cell.index === side.current ? Theme.accent : Theme.border
            }
            QQC2.Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: thumb.bottom
                anchors.topMargin: 4
                textFormat: Text.PlainText
                text: String(cell.index + 1)
                color: cell.index === side.current ? Theme.text : Theme.textMuted
                font.family: Theme.fontUi
                font.pointSize: Theme.smallSize
            }
            // uq-nav: Left/Right, Home/End and Ctrl+G go to a page (PdfView.handleKey)
            TapHandler { onTapped: side.picked(cell.index, 0) }
        }
    }

    ListView {
        id: contents
        anchors.top: tabs.bottom
        anchors.topMargin: 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        visible: side.tab === "contents"
        clip: true
        model: side.outline
        QQC2.ScrollBar.vertical: UqScrollBar {}
        delegate: QQC2.ItemDelegate {
            id: entry
            required property var modelData
            width: contents.width - contents.QQC2.ScrollBar.vertical.room
            enabled: modelData.page >= 0
            leftPadding: 12 + modelData.depth * 14
            background: UqPick { radius: 0; hovered: entry.hovered; focused: entry.visualFocus }
            contentItem: RowLayout {
                spacing: 6
                QQC2.Label {
                    Layout.fillWidth: true
                    text: entry.modelData.title
                    color: Theme.text
                    font.family: Theme.fontUi
                    font.pointSize: entry.modelData.depth === 0 ? Theme.bodySize : Theme.smallSize
                    font.bold: entry.modelData.depth === 0
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                }
                QQC2.Label {
                    textFormat: Text.PlainText
                    text: entry.modelData.page >= 0 ? String(entry.modelData.page + 1) : ""
                    color: Theme.textMuted
                    font.family: Theme.fontUi
                    font.pointSize: Theme.smallSize
                }
            }
            onClicked: side.picked(modelData.page, modelData.top)
        }
    }

    ColumnLayout {
        anchors.top: tabs.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 14
        visible: side.tab === "details"
        spacing: 12
        Field { label: "Title"; value: side.docInfo.title || "" }
        Field { label: "Author"; value: side.docInfo.author || "" }
        Field { label: "Subject"; value: side.docInfo.subject || "" }
        Field { label: "Pages"; value: side.docInfo.pages ? String(side.docInfo.pages) : "" }
        Field {
            label: "Page size"
            value: side.pages.length > 0 ? P.paperName(side.pages[side.current][0], side.pages[side.current][1]) : ""
        }
        Field { label: "File size"; value: side.info.size || "" }
        Field { label: "Made with"; value: [side.docInfo.creator, side.docInfo.producer].filter(function (s) { return !!s; }).join(", ") }
        Field { label: "Created"; value: P.formatDay(side.docInfo.created) }
        Field { label: "Changed"; value: P.formatDay(side.docInfo.modified) }
        Field { label: "PDF version"; value: side.docInfo.version || "" }
        Field { label: "Folder"; value: side.info.folder || "" }
    }
}
