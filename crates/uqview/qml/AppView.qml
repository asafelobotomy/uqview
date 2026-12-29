import QtQuick
import org.uqview.app
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import "logic.js" as L

// The window's content: the top bar, the picture, the strip of thumbnails, the details panel
// and Mark up. Everything it knows comes from `backend` (the Rust Backend, or a fake in tests).
Item {
    id: app

    required property var backend
    property bool fullscreen: false
    property bool showInfo: false
    property bool marking: false
    readonly property var files: backend.filesJson !== "" ? JSON.parse(backend.filesJson) : []
    readonly property var cfg: backend.configJson !== "" ? JSON.parse(backend.configJson) : ({})
    readonly property int index: backend.index
    readonly property string path: index >= 0 && index < files.length ? files[index] : ""
    /// Counts rewrites of the picture being shown (a saved turn or mark-up over the file), so
    /// its details and the view are read again.
    property int rev: 0
    /// Reads each picture's details off the window's thread (Reader.qml); the view shows the
    /// picture whose details have come.
    readonly property var info: reader.info
    Reader {
        id: reader
        backend: app.backend
        path: app.path
        rev: app.rev
        isPdf: app.isPdf
        drawing: viewer.loading
        onReadAgain: viewer.reloaded()
        onMarkupReady: app.startMarkup()
    }
    function rewritten() {
        rev += 1;
        reader.read();
    }
    // A PDF shows in its own view (PdfView) with its own bar.
    readonly property bool isPdf: L.isPdf(path)
    readonly property alias printJob: printJob
    readonly property bool chrome: !fullscreen || reveal.active || L.isInside(Window.activeFocusItem, [bar, strip])
    // Mark up is open with marks not yet saved: closing this tab or the window asks first.
    readonly property bool unsaved: marking && markup.dirty

    signal openRequested()
    signal fullscreenToggled()
    signal quitRequested()

    function go(dir) {
        var j = L.step(index, files.length, dir, cfg.wrap_around !== false);
        if (j >= 0)
            backend.index = j;
    }
    function goTo(j) {
        if (j >= 0 && j < files.length)
            backend.index = j;
    }
    function trashCurrent() {
        if (path === "")
            return;
        if (cfg.confirm_delete)
            confirmTrash.open();
        else
            backend.trash(path);
    }
    // uQ reads it (its card says what was found), so only where uQ is.
    function copyText() {
        if (path !== "" && !isPdf && !viewer.failed && backend.canSetWallpaper)
            backend.copyText(path);
    }
    /// Ctrl+S after R or Shift+R: writes the picture turned the way it is shown, as a copy or
    /// over the file, whichever the setting for marked-up pictures says.
    function saveTurn() {
        if (path === "" || isPdf || viewer.turn === 0 || viewer.animated || viewer.failed)
            return;
        var r = JSON.parse(backend.saveMarkup(path, L.document([], null, viewer.turn), "save"));
        if (!r.ok) {
            toast.show("error", r.error);
            return;
        }
        rewritten();
        toast.show("ok", "Saved " + L.baseName(r.path) + " turned");
    }
    /// uQview's settings are a page of uQ Settings; elsewhere `uqview config` in a terminal.
    function openSettings() {
        if (!backend.openSettings())
            toast.show("ok", "Settings are in uQ Settings. Without uQ: uqview config, in a terminal");
    }
    function showKeys() {
        Window.window.showKeys();
    }
    function startMarkup() {
        reader.markupWanted = reader.reading;
        if (path !== "" && !isPdf && !reader.reading && !viewer.failed)
            marking = true;
    }
    // Save the marks as Mark up's Save would; true when they were saved (Mark up then closes).
    function saveMarks() {
        markup.save("save");
        return !unsaved;
    }
    function discardMarks() {
        markup.reset();
        marking = false;
    }
    // Keys to Mark up when it is open, else to the viewer.
    function refocus() {
        if (marking)
            markup.forceActiveFocus();
        else
            forceActiveFocus();
    }
    function notice(kind, text) {
        toast.show(kind, text);
    }

    Connections {
        target: app.backend
        function onNotice(kind, text) {
            toast.show(kind, text);
        }
    }

    focus: true
    Keys.onPressed: function (ev) {
        if (marking)
            return;
        // Esc on a toolbar button gives the keyboard back to the picture first.
        if (ev.key === Qt.Key_Escape && !activeFocus) {
            forceActiveFocus();
            ev.accepted = true;
            return;
        }
        if (ev.matches(StandardKey.Print)) {
            printJob.run(path, isPdf && pdf.item ? pdf.item.doc : null, viewer.turn);
            ev.accepted = true;
            return;
        }
        if (isPdf && pdf.item && pdf.item.handleKey(ev)) {
            ev.accepted = true;
            return;
        }
        var k = ev.key, mods = ev.modifiers & ~Qt.KeypadModifier;
        if (k === Qt.Key_Right || k === Qt.Key_PageDown || k === Qt.Key_Space)
            go(1);
        else if (k === Qt.Key_Left || k === Qt.Key_PageUp || k === Qt.Key_Backspace)
            go(-1);
        else if (k === Qt.Key_Home)
            goTo(0);
        else if (k === Qt.Key_End)
            goTo(files.length - 1);
        else if (k === Qt.Key_Plus || k === Qt.Key_Equal)
            viewer.zoomStep(1);
        else if (k === Qt.Key_Minus)
            viewer.zoomStep(-1);
        else if ((k === Qt.Key_0 || k === Qt.Key_F) && mods === Qt.NoModifier)
            viewer.fitToView();
        else if (k === Qt.Key_1 && mods === Qt.NoModifier)
            viewer.actualSize();
        else if (k === Qt.Key_R && mods === Qt.NoModifier)
            viewer.rotate(90);
        else if (k === Qt.Key_R && mods === Qt.ShiftModifier)
            viewer.rotate(-90);
        else if (ev.matches(StandardKey.Save))
            saveTurn();
        else if (k === Qt.Key_Delete)
            trashCurrent();
        else if (ev.matches(StandardKey.Copy))
            backend.copyImage(path);
        else if (ev.matches(StandardKey.Undo) && backend.canUndo)
            backend.undo();
        else if (k === Qt.Key_M && mods === Qt.NoModifier)
            startMarkup();
        else if (k === Qt.Key_T && mods === Qt.NoModifier)
            copyText();
        else if (k === Qt.Key_I && mods === Qt.NoModifier)
            showInfo = !showInfo;
        else if (k === Qt.Key_F11)
            fullscreenToggled();
        else if (k === Qt.Key_Escape && fullscreen)
            fullscreenToggled();
        else if (ev.matches(StandardKey.Open))
            openRequested();
        else if (ev.matches(StandardKey.Quit) || (k === Qt.Key_Q && mods === Qt.NoModifier) || (k === Qt.Key_Escape && !fullscreen))
            quitRequested();
        else
            return;
        ev.accepted = true;
    }

    Rectangle {
        anchors.fill: parent
        color: fullscreen ? "#000000" : Theme.bg
    }

    // A click on the picture or the page takes the keyboard back from a toolbar button.
    // uq-nav: Esc does the same (Keys.onPressed above)
    TapHandler { enabled: !app.marking; onTapped: app.forceActiveFocus() }

    // In full screen the bars come back while the pointer is near the top or bottom edge.
    HoverHandler {
        id: reveal
        readonly property bool active: hovered && (point.position.y < Theme.barHeight + 8 || point.position.y > app.height - (strip.implicitHeight + 8))
    }

    // ---- Top bar
    TopBar {
        id: bar
        z: 2
        app: app
        viewer: viewer
        anchors.left: parent.left
        anchors.right: parent.right
        y: app.chrome ? 0 : -height
        Behavior on y { NumberAnimation { duration: Theme.motionBase; easing.type: Theme.easing } }
        visible: !app.marking && !app.isPdf
    }

    // ---- The picture, the strip and the details
    Item {
        id: middle
        anchors.top: app.fullscreen ? parent.top : bar.bottom
        anchors.left: parent.left
        anchors.right: infoPanel.visible ? infoPanel.left : parent.right
        anchors.bottom: app.fullscreen || !strip.visible ? parent.bottom : strip.top
        visible: !app.isPdf

        Viewer {
            id: viewer
            anchors.fill: parent
            // Under Mark up it neither takes the pointer nor needs to draw.
            enabled: !app.marking
            visible: !app.marking
            path: app.isPdf ? "" : reader.readPath
            info: app.info
            rev: reader.readRev
            nextPath: app.files.length > 1 ? app.files[(app.index + 1) % app.files.length] : ""
            prevPath: app.files.length > 2 ? app.files[(app.index + app.files.length - 1) % app.files.length] : ""
            upscale: app.cfg.upscale_small === true
            background: app.fullscreen && app.cfg.background === "theme" ? "black" : (app.cfg.background || "theme")
            onStepRequested: function (dir) { app.go(dir); }
        }

        // Side zones: click the left or right edge to step (as in most viewers).
        Repeater {
            model: app.files.length > 1 && !viewer.zoomed ? [-1, 1] : []
            Item {
                required property int modelData
                width: Math.min(96, middle.width / 6)
                height: middle.height / 2
                anchors.verticalCenter: parent.verticalCenter
                x: modelData < 0 ? 0 : middle.width - width
                HoverHandler { id: zone; cursorShape: Qt.PointingHandCursor }
                // uq-nav: Left/Right, PageUp/PageDown and Space go to the previous and next image (Keys.onPressed above)
                TapHandler { onTapped: app.go(parent.modelData) }
                Rectangle {
                    anchors.centerIn: parent
                    width: 40
                    height: 40
                    radius: 20
                    color: Theme.overlay
                    opacity: zone.hovered ? 0.92 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionBase; easing.type: Theme.easing } }
                    QQC2.Label {
                        anchors.centerIn: parent
                        textFormat: Text.PlainText
                        text: parent.parent.modelData < 0 ? "‹" : "›"
                        color: Theme.text
                        font.pixelSize: 26
                    }
                }
            }
        }

        // Nothing open, or the picture couldn't be read.
        ColumnLayout {
            anchors.centerIn: parent
            visible: app.path === "" || viewer.failed
            spacing: 12
            QQC2.Label {
                Layout.alignment: Qt.AlignHCenter
                textFormat: Text.PlainText
                text: app.path === "" ? "No picture open" : "Couldn't show this picture"
                color: Theme.text
                font.family: Theme.fontUi
                font.pointSize: Theme.bodySize + 4
                font.bold: true
            }
            QQC2.Label {
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 420
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: app.path === "" ? "Open one, or drop pictures or a folder here." : (app.info.error || "The file may be damaged, or its format isn't supported.")
                color: Theme.textMuted
                font.family: Theme.fontUi
                font.pointSize: Theme.bodySize
                textFormat: Text.PlainText
            }
            UqCopy {
                objectName: "failedCopy"
                Layout.alignment: Qt.AlignHCenter
                copyText: app.path !== "" && viewer.failed
                    ? ["Couldn't show this picture", app.path, app.info.error || ""].filter(s => s !== "").join("\n") : ""
            }
            IconButton {
                Layout.alignment: Qt.AlignHCenter
                visible: app.path === ""
                iconName: "document-open"
                text: "Open…"
                primary: true
                onClicked: app.openRequested()
            }
        }
        QQC2.BusyIndicator {
            anchors.centerIn: parent
            running: reader.reading ? viewer.path === "" : viewer.loading
            visible: running
        }
        WaitNote { anchors.centerIn: parent; anchors.verticalCenterOffset: 48; visible: reader.slow }
    }

    Strip {
        id: strip
        z: 2
        anchors.left: parent.left
        anchors.right: infoPanel.visible ? infoPanel.left : parent.right
        y: app.chrome ? app.height - height : app.height
        Behavior on y { NumberAnimation { duration: Theme.motionBase; easing.type: Theme.easing } }
        height: implicitHeight
        visible: app.cfg.show_thumbnails !== false && app.files.length > 1 && !app.marking && !app.isPdf
        files: app.isPdf ? [] : app.files
        current: app.index
        onPicked: function (i) { app.goTo(i); }
    }

    InfoPanel {
        id: infoPanel
        z: 2
        anchors.top: app.fullscreen ? parent.top : bar.bottom
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: implicitWidth
        visible: app.showInfo && app.path !== "" && !app.marking && !app.isPdf
        info: app.info
        zoom: viewer.scale
        onShowInFolder: app.backend.showInFolder(app.path)
    }

    Loader {
        id: pdf
        anchors.fill: parent
        active: app.isPdf
        sourceComponent: PdfView {
            path: app.path
            info: app.info
            fullscreen: app.fullscreen
            fileCount: app.files.length
            onOpenRequested: app.openRequested()
            onFullscreenToggled: app.fullscreenToggled()
            onQuitRequested: app.quitRequested()
            onStepRequested: function (dir) { app.go(dir); }
            onPageClicked: app.forceActiveFocus()
            onTrashRequested: app.trashCurrent()
            onPrintRequested: printJob.run(app.path, doc, 0)
            onShowInFolder: app.backend.showInFolder(app.path)
            onNotice: function (kind, text) { toast.show(kind, text); }
        }
    }

    PrintJob { id: printJob; onMessage: function (kind, text) { toast.show(kind, text); } }

    Markup {
        id: markup
        z: 5
        anchors.fill: parent
        visible: app.marking
        backend: app.backend
        path: app.marking ? app.path : ""
        onClosed: {
            app.marking = false;
            app.forceActiveFocus();
        }
        onSaved: {
            app.rewritten();
            app.marking = false;
            app.forceActiveFocus();
        }
        onMessage: function (kind, text) { toast.show(kind, text); }
        onVisibleChanged: if (visible) forceActiveFocus()
    }

    // Above Mark up too, so its saves are reported.
    Toast {
        id: toast
        z: 6
        anchors.horizontalCenter: middle.horizontalCenter
        anchors.bottom: middle.bottom
        anchors.bottomMargin: 16
        onUndoRequested: app.backend.undo()
    }

    QQC2.Dialog {
        id: confirmTrash
        anchors.centerIn: parent
        modal: true
        title: "Move to the trash?"
        // A set width: the Basic style's own sizing loops between the title and the buttons.
        implicitWidth: Math.min(parent.width - 32, 360)
        standardButtons: QQC2.Dialog.Ok | QQC2.Dialog.Cancel
        onAccepted: app.backend.trash(app.path)
        QQC2.Label {
            text: L.baseName(app.path)
            width: confirmTrash.availableWidth
            elide: Text.ElideMiddle
            color: Theme.text
            textFormat: Text.PlainText
        }
    }
}
