import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.uqview.app
import "logic.js" as L

// The top bar over a picture: previous and next, the name and details, zoom and rotate, Mark up,
// wallpaper, copy, trash, details and More. A PDF has its own (PdfBar).
Rectangle {
    id: bar

    required property Item app       // the AppView
    required property Item viewer    // its Viewer

    height: Theme.barHeight
    color: Theme.surface
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.gap
        anchors.rightMargin: Theme.gap
        spacing: 2

        IconButton { iconName: "go-previous"; tip: "Previous"; shortcut: "←"; enabled: app.files.length > 1; onClicked: app.go(-1) }
        IconButton { iconName: "go-next"; tip: "Next"; shortcut: "→"; enabled: app.files.length > 1; onClicked: app.go(1) }
        ColumnLayout {
            Layout.leftMargin: 8
            Layout.fillWidth: true
            spacing: 0
            QQC2.Label {
                Layout.fillWidth: true
                text: app.path !== "" ? L.baseName(app.path) : "uQview"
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
                text: [L.counter(app.index, app.files.length), L.dims(app.info), app.info.size || ""].filter(function (s) { return s !== ""; }).join("  ·  ")
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pointSize: Theme.smallSize
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
        IconButton { iconName: "zoom-out"; tip: "Zoom out"; shortcut: "−"; enabled: app.path !== ""; onClicked: viewer.zoomStep(-1) }
        IconButton {
            text: L.percent(viewer.scale)
            showText: true
            tip: "Fit to the window"
            enabled: app.path !== ""
            implicitWidth: 64
            onClicked: viewer.zoomed ? viewer.fitToView() : viewer.actualSize()
            QQC2.ToolTip.visible: hovered
            QQC2.ToolTip.text: viewer.zoomed ? "Fit to the window (F)" : "Actual size (1)"
            QQC2.ToolTip.delay: 500
        }
        IconButton { iconName: "zoom-in"; tip: "Zoom in"; shortcut: "+"; enabled: app.path !== ""; onClicked: viewer.zoomStep(1) }
        IconButton { iconName: "object-rotate-left"; tip: "Rotate left"; shortcut: "Shift+R"; enabled: app.path !== ""; onClicked: viewer.rotate(-90) }
        IconButton { iconName: "object-rotate-right"; tip: "Rotate right"; shortcut: "R"; enabled: app.path !== ""; onClicked: viewer.rotate(90) }
        // Turning only changes the view; this writes it to the file (or a copy, as set).
        IconButton {
            iconName: "document-save"
            text: "Save"
            showText: true
            tip: "Save the picture turned this way"
            shortcut: "Ctrl+S"
            visible: viewer.turn !== 0 && !viewer.animated && !viewer.failed
            onClicked: app.saveTurn()
        }
        Rectangle { width: 1; height: 22; color: Theme.border; Layout.leftMargin: 6; Layout.rightMargin: 6 }
        IconButton {
            iconName: "document-edit"
            text: "Mark up"
            primary: true
            tip: "Mark up"
            shortcut: "M"
            enabled: app.path !== "" && !viewer.failed
            onClicked: app.startMarkup()
        }
        IconButton {
            iconName: "preferences-desktop-wallpaper"
            tip: "Set as wallpaper"
            visible: app.backend.canSetWallpaper
            enabled: app.path !== "" && !viewer.failed
            onClicked: app.backend.setWallpaper(app.path)
        }
        IconButton { iconName: "edit-copy"; tip: "Copy"; shortcut: "Ctrl+C"; enabled: app.path !== ""; onClicked: app.backend.copyImage(app.path) }
        IconButton {
            objectName: "copyText"
            iconName: "edit-select-text"
            tip: "Copy the text or QR code in it"
            shortcut: "T"
            visible: app.backend.canSetWallpaper
            enabled: app.path !== "" && !viewer.failed
            onClicked: app.copyText()
        }
        IconButton { iconName: "document-print"; tip: "Print"; shortcut: "Ctrl+P"; enabled: app.path !== "" && !viewer.failed && !app.printJob.busy; onClicked: app.printJob.run(app.path, null, viewer.turn) }
        IconButton { iconName: "user-trash"; tip: "Move to the trash"; shortcut: "Del"; enabled: app.path !== ""; onClicked: app.trashCurrent() }
        IconButton { iconName: "documentinfo"; tip: "Details"; shortcut: "I"; checkable: true; checked: app.showInfo; onClicked: app.showInfo = !app.showInfo }
        IconButton {
            iconName: "application-menu"
            tip: "More"
            onClicked: more.open()
            QQC2.Menu {
                id: more
                delegate: UqMenuItem {}
                y: parent.height
                UqMenuItem { text: "Open…"; onTriggered: app.openRequested() }
                UqMenuItem { text: "Show in folder"; enabled: app.path !== ""; onTriggered: app.backend.showInFolder(app.path) }
                UqMenuItem { text: app.fullscreen ? "Leave full screen" : "Full screen"; onTriggered: app.fullscreenToggled() }
                QQC2.MenuSeparator {}
                UqMenuItem {
                    text: "Sort by name"
                    checkable: true
                    checked: app.cfg.sort === "name"
                    onTriggered: app.backend.configSet("sort", "name")
                }
                UqMenuItem {
                    text: "Sort by date"
                    checkable: true
                    checked: app.cfg.sort === "date"
                    onTriggered: app.backend.configSet("sort", "date")
                }
                UqMenuItem {
                    text: "Sort by size"
                    checkable: true
                    checked: app.cfg.sort === "size"
                    onTriggered: app.backend.configSet("sort", "size")
                }
                UqMenuItem {
                    text: "Show thumbnails"
                    checkable: true
                    checked: app.cfg.show_thumbnails !== false
                    onTriggered: app.backend.configSet("show_thumbnails", checked ? "on" : "off")
                }
                QQC2.MenuSeparator {}
                UqMenuItem { text: "Settings… (Ctrl+,)"; onTriggered: app.openSettings() }
                UqMenuItem { text: "Keyboard shortcuts (F1)"; onTriggered: app.showKeys() }
            }
        }
    }
}
