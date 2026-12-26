import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.uqview.app
import "logic.js" as L
import "pdf.js" as P

// The top bar over a PDF: the side panel, the name and page, page number, zoom, find and More.
Rectangle {
    id: bar

    required property Item view       // the PdfView
    property bool fullscreen: false
    property bool findOpen: false
    signal findRequested()
    // The keyboard is on one of its buttons: it stays in sight in full screen.
    readonly property bool hasKeys: L.isInside(Window.activeFocusItem, [bar])

    readonly property var doc: view.doc
    readonly property bool ready: doc.status === "ready"
    readonly property var docInfo: ready ? JSON.parse(doc.infoJson) : ({})
    readonly property string title: P.usefulTitle(docInfo.title)

    // Put the page number field in focus, all selected (Ctrl+G).
    function editPage() {
        pageField.forceActiveFocus();
        pageField.selectAll();
    }

    height: Theme.barHeight
    color: Theme.surface
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.gap
        anchors.rightMargin: Theme.gap
        spacing: 2

        IconButton { iconName: "go-previous"; tip: "Previous file"; visible: bar.view.fileCount > 1; onClicked: bar.view.stepRequested(-1) }
        IconButton { iconName: "go-next"; tip: "Next file"; visible: bar.view.fileCount > 1; onClicked: bar.view.stepRequested(1) }
        IconButton {
            iconName: "view-sidetree"
            tip: "Pages and contents"
            shortcut: "F9"
            checkable: true
            checked: bar.view.sideOpen
            enabled: bar.ready
            onClicked: bar.view.sideOpen = !bar.view.sideOpen
        }
        ColumnLayout {
            Layout.leftMargin: 8
            Layout.fillWidth: true
            spacing: 0
            QQC2.Label {
                Layout.fillWidth: true
                text: bar.title !== "" ? bar.title : L.baseName(bar.view.path)
                color: Theme.text
                font.family: Theme.fontUi
                font.pointSize: Theme.bodySize
                font.bold: true
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
            }
            QQC2.Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: {
                    var pg = bar.view.pages[bar.view.page];
                    return [bar.title !== "" ? L.baseName(bar.view.path) : "",
                            pg ? P.paperName(pg[0], pg[1]) : "",
                            bar.view.info.size || ""].filter(function (s) { return s !== ""; }).join("  ·  ");
                }
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pointSize: Theme.smallSize
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
        // Page: type a number and press Enter.
        QQC2.TextField {
            id: pageField
            Layout.preferredWidth: 54
            enabled: bar.ready
            horizontalAlignment: TextInput.AlignHCenter
            text: bar.ready ? String(bar.view.page + 1) : ""
            color: Theme.text
            font.family: Theme.fontUi
            validator: IntValidator { bottom: 1; top: Math.max(1, bar.doc.pageCount) }
            selectByMouse: true
            background: Rectangle {
                radius: Math.max(4, Theme.radiusControl)
                color: Theme.bg
                border.color: pageField.activeFocus ? Theme.accent : Theme.border
            }
            onAccepted: {
                bar.view.goTo(P.parsePage(text, bar.doc.pageCount));
                bar.view.forceActiveFocus();
            }
            Keys.onEscapePressed: bar.view.forceActiveFocus()
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.text: "Go to page (Ctrl+G)"
            QQC2.ToolTip.delay: 500
        }
        QQC2.Label {
            Layout.rightMargin: 6
            textFormat: Text.PlainText
            text: bar.ready ? "of " + bar.doc.pageCount : ""
            color: Theme.textMuted
            font.family: Theme.fontUi
            font.pointSize: Theme.bodySize
        }
        IconButton { iconName: "zoom-out"; tip: "Zoom out"; shortcut: "−"; enabled: bar.ready; onClicked: bar.view.zoomStep(-1) }
        IconButton {
            text: L.percent(bar.view.scale)
            showText: true
            tip: "Zoom"
            enabled: bar.ready
            implicitWidth: 64
            onClicked: zoomMenu.open()
            QQC2.Menu {
                id: zoomMenu
                delegate: UqMenuItem {}
                y: parent.height
                UqMenuItem { text: "Fit width (W)"; checkable: true; checked: bar.view.mode === "width"; onTriggered: bar.view.zoomTo("width") }
                UqMenuItem { text: "Fit page (F)"; checkable: true; checked: bar.view.mode === "page"; onTriggered: bar.view.zoomTo("page") }
                UqMenuItem { text: "Automatic (0)"; checkable: true; checked: bar.view.mode === "auto"; onTriggered: bar.view.zoomTo("auto") }
                UqMenuItem { text: "Actual size (1)"; onTriggered: bar.view.zoomTo("", 1) }
            }
        }
        IconButton { iconName: "zoom-in"; tip: "Zoom in"; shortcut: "+"; enabled: bar.ready; onClicked: bar.view.zoomStep(1) }
        Rectangle { width: 1; height: 22; color: Theme.border; Layout.leftMargin: 6; Layout.rightMargin: 6 }
        IconButton {
            iconName: "edit-find"
            tip: "Find"
            shortcut: "Ctrl+F"
            checkable: true
            checked: bar.findOpen
            enabled: bar.ready
            onClicked: bar.findRequested()
        }
        IconButton { iconName: "document-print"; tip: "Print"; shortcut: "Ctrl+P"; enabled: bar.ready; onClicked: bar.view.printRequested() }
        IconButton { iconName: "user-trash"; tip: "Move to the trash"; shortcut: "Del"; onClicked: bar.view.trashRequested() }
        IconButton {
            iconName: "application-menu"
            tip: "More"
            onClicked: more.open()
            QQC2.Menu {
                id: more
                delegate: UqMenuItem {}
                y: parent.height
                UqMenuItem { text: "Open…"; onTriggered: bar.view.openRequested() }
                UqMenuItem { text: "Show in folder"; onTriggered: bar.view.showInFolder() }
                UqMenuItem { text: "Copy this page's text"; enabled: bar.ready; onTriggered: bar.view.copyPageText() }
                UqMenuItem { text: bar.fullscreen ? "Leave full screen" : "Full screen"; onTriggered: bar.view.fullscreenToggled() }
            }
        }
    }
}
