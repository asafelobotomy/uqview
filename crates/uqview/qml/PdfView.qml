import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.uqview.app
import org.uqview.pdf
import "pdf.js" as P

// A PDF: its pages one under another, scrolled, zoomed and searched, with the pages and contents
// at the side. AppView shows it in place of the picture when the file is a PDF. Pages are drawn
// by poppler off the window's thread (PdfPage), only those in view or about to be.
Item {
    id: pv

    property string path: ""
    property var info: ({})
    property bool fullscreen: false
    property int fileCount: 1
    readonly property alias doc: doc
    readonly property var pages: doc.status === "ready" ? JSON.parse(doc.pagesJson) : []
    // "auto" (fit width up to 100 %), "width", "page", or "" for a set zoom.
    property string mode: "auto"
    property real zoom: 1
    readonly property real fitted: P.fitZoom(mode, pages, flick.width, flick.height)
    readonly property real scale: mode !== "" ? fitted : zoom
    readonly property var lay: P.layout(pages, scale)
    readonly property int page: P.current(lay, flick.contentY, flick.height)
    readonly property var range: P.visible(lay, flick.contentY - flick.height, flick.contentY + 2 * flick.height)
    property bool sideOpen: false
    // Search: every hit, which one is shown, and whether a search has answered.
    property var hits: []
    property int hit: -1
    property bool searched: false
    property bool findOpen: false
    // The link picked with L / Shift+L on page linkPage (-1: none); Return follows it.
    property int link: -1
    property int linkPage: -1

    signal openRequested()
    signal fullscreenToggled()
    signal pageClicked()
    signal quitRequested()
    signal stepRequested(int dir)
    signal trashRequested()
    signal showInFolder()
    signal notice(string kind, string text)

    function goTo(p, top) {
        if (p < 0 || p >= pages.length)
            return;
        var y = lay.tops[p] + (top || 0) * lay.heights[p] - (top ? 24 : P.GAP);
        flick.contentY = Math.max(0, Math.min(y, flick.contentHeight - flick.height));
    }
    // Change the zoom keeping the spot at (vx, vy) in the view (the middle by default) in place.
    function zoomTo(newMode, z, vx, vy) {
        if (vy === undefined) {
            vx = flick.width / 2;
            vy = flick.height / 2;
        }
        var a = P.anchor(lay, flick.contentY + vy);
        var fx = flick.contentWidth > 0 ? (flick.contentX + vx) / flick.contentWidth : 0.5;
        mode = newMode;
        if (newMode === "")
            zoom = P.clamp(z, P.MIN, P.MAX);
        // `lay` follows at once: put the same spot back under the pointer.
        flick.contentY = Math.max(0, Math.min(P.yOf(lay, a) - vy, lay.height - flick.height));
        flick.contentX = Math.max(0, Math.min(fx * Math.max(lay.width, flick.width) - vx, lay.width - flick.width));
    }
    function zoomStep(dir, vx, vy) {
        zoomTo("", P.stepZoom(scale, dir), vx, vy);
    }
    function scrollBy(dy) {
        flick.contentY = Math.max(0, Math.min(flick.contentY + dy, flick.contentHeight - flick.height));
    }
    function find(text, matchCase) {
        searched = false;
        hits = [];
        hit = -1;
        doc.search(text, matchCase);
    }
    function clearFind() {
        doc.cancelSearch();
        hits = [];
        hit = -1;
        searched = false;
    }
    function showHit(i) {
        if (hits.length === 0)
            return;
        hit = (i % hits.length + hits.length) % hits.length;
        var h = hits[hit];
        var y = lay.tops[h.page] + h.y * lay.heights[h.page];
        if (y < flick.contentY + 40 || y > flick.contentY + flick.height - 60)
            flick.contentY = Math.max(0, Math.min(y - flick.height / 3, flick.contentHeight - flick.height));
        var x = (Math.max(lay.width, flick.width) - lay.widths[h.page]) / 2 + h.x * lay.widths[h.page];
        if (x < flick.contentX || x > flick.contentX + flick.width - 40)
            flick.contentX = Math.max(0, Math.min(x - flick.width / 3, flick.contentWidth - flick.width));
    }
    function openFind() {
        findOpen = true;
        findBar.open();
    }
    function closeFind() {
        findOpen = false;
        clearFind();
        forceActiveFocus();
    }
    // The view's keys (AppView hands them over while a PDF is shown); true when used.
    function handleKey(ev) {
        var k = ev.key, mods = ev.modifiers & ~Qt.KeypadModifier, page_ = flick.height - 40;
        if (k === Qt.Key_Down)
            scrollBy(60);
        else if (k === Qt.Key_Up)
            scrollBy(-60);
        else if (k === Qt.Key_PageDown || (k === Qt.Key_Space && mods === Qt.NoModifier))
            scrollBy(page_);
        else if (k === Qt.Key_PageUp || (k === Qt.Key_Space && mods === Qt.ShiftModifier) || k === Qt.Key_Backspace)
            scrollBy(-page_);
        else if (k === Qt.Key_Right && mods === Qt.NoModifier)
            goTo(page + 1);
        else if (k === Qt.Key_Left && mods === Qt.NoModifier)
            goTo(page - 1);
        else if (k === Qt.Key_Home)
            goTo(0);
        else if (k === Qt.Key_End)
            flick.contentY = Math.max(0, flick.contentHeight - flick.height);
        else if (k === Qt.Key_Plus || k === Qt.Key_Equal)
            zoomStep(1);
        else if (k === Qt.Key_Minus)
            zoomStep(-1);
        else if (k === Qt.Key_W && mods === Qt.NoModifier)
            zoomTo("width");
        else if (k === Qt.Key_F && mods === Qt.NoModifier)
            zoomTo("page");
        else if (k === Qt.Key_0 && mods === Qt.NoModifier)
            zoomTo("auto");
        else if (k === Qt.Key_1 && mods === Qt.NoModifier)
            zoomTo("", 1);
        else if (ev.matches(StandardKey.Find) || (k === Qt.Key_Slash && mods === Qt.NoModifier))
            openFind();
        else if (k === Qt.Key_F3 && hits.length > 0)
            showHit(hit + (mods & Qt.ShiftModifier ? -1 : 1));
        else if (k === Qt.Key_G && mods === Qt.ControlModifier)
            topBar.editPage();
        else if (k === Qt.Key_F9 || (k === Qt.Key_S && mods === Qt.NoModifier))
            sideOpen = !sideOpen;
        else if (ev.matches(StandardKey.Copy))
            copyPageText();
        else if (k === Qt.Key_Menu || (k === Qt.Key_F10 && mods === Qt.ShiftModifier))
            pageMenu.popup(pv, pv.width / 2, pv.height / 3);
        else if (k === Qt.Key_L && (mods === Qt.NoModifier || mods === Qt.ShiftModifier))
            stepLink(mods === Qt.ShiftModifier ? -1 : 1);
        else if ((k === Qt.Key_Return || k === Qt.Key_Enter) && link >= 0 && linkPage === page)
            followLink(JSON.parse(doc.links(page))[link] || {});
        else if (k === Qt.Key_Escape && link >= 0)
            link = -1;
        else if (k === Qt.Key_Escape && findOpen)
            closeFind();
        else
            return false;
        return true;
    }
    function stepLink(d) {
        var n = JSON.parse(doc.links(page)).length;
        if (n === 0)
            return notice("error", "Page " + (page + 1) + " has no links");
        link = P.nextLink(linkPage === page ? link : -1, n, d);
        linkPage = page;
    }
    function followLink(l) {
        link = -1;
        if (l.page !== undefined)
            goTo(l.page, l.top);
        else if (P.safeUrl(l.url))
            Qt.openUrlExternally(l.url);
    }
    function copyPageText() {
        var t = doc.text(page);
        if (doc.copyText(t))
            notice("ok", "Copied the text of page " + (page + 1));
        else
            notice("error", "Page " + (page + 1) + " has no text to copy");
    }

    PdfDocument {
        id: doc
        source: pv.path
        onSearchDone: function (text, json) {
            pv.hits = JSON.parse(json);
            pv.searched = true;
            pv.showHit(P.firstHitFrom(pv.hits, pv.page));
        }
        onSourceChanged: {
            pv.mode = "auto";
            pv.clearFind();
            flick.contentY = 0;
            flick.contentX = 0;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: pv.fullscreen ? "#000000" : Qt.darker(Theme.bg, Theme.dark ? 1.25 : 1.06)
    }

    HoverHandler {
        id: reveal
        readonly property bool active: hovered && point.position.y < Theme.barHeight + 8
    }

    PdfBar {
        id: topBar
        z: 2
        anchors.left: parent.left
        anchors.right: parent.right
        // In full screen the bar comes back while the pointer is near the top, or the keyboard on it.
        y: !pv.fullscreen || reveal.active || hasKeys ? 0 : -height
        Behavior on y { NumberAnimation { duration: Theme.motionBase; easing.type: Theme.easing } }
        view: pv
        fullscreen: pv.fullscreen
        findOpen: pv.findOpen
        onFindRequested: pv.findOpen ? pv.closeFind() : pv.openFind()
    }
    PdfFind {
        id: findBar
        z: 1
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: topBar.bottom
        height: pv.findOpen ? implicitHeight : 0
        implicitHeight: 44
        visible: pv.findOpen
        view: pv
        onClosed: pv.closeFind()
    }
    readonly property real bodyTop: fullscreen ? (findOpen ? findBar.height : 0) : topBar.height + findBar.height

    PdfSide {
        id: side
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.topMargin: pv.bodyTop
        anchors.bottom: parent.bottom
        width: pv.sideOpen && doc.status === "ready" ? implicitWidth : 0
        visible: width > 0
        doc: doc
        pages: pv.pages
        current: pv.page
        info: pv.info
        onPicked: function (p, top) { pv.goTo(p, top); }
    }

    Flickable {
        id: flick
        anchors.left: side.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: pv.bodyTop
        anchors.bottom: parent.bottom
        clip: true
        visible: doc.status === "ready"
        contentWidth: Math.max(width, pv.lay.width)
        contentHeight: Math.max(height, pv.lay.height)
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 4000
        QQC2.ScrollBar.vertical: UqScrollBar {}
        QQC2.ScrollBar.horizontal: UqScrollBar {}

        WheelHandler {
            // Ctrl + wheel zooms around the pointer; plain scrolling is the Flickable's own.
            target: null
            acceptedModifiers: Qt.ControlModifier
            onWheel: function (ev) {
                var dy = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.pixelDelta.y;
                if (dy !== 0)
                    pv.zoomTo("", pv.scale * Math.pow(1.0015, dy), ev.x - flick.contentX, ev.y - flick.contentY);
            }
        }


        Repeater {
            model: doc.status === "ready" ? pv.pages.length : 0
            Loader {
                id: slot
                required property int index
                x: (flick.contentWidth - width) / 2
                y: pv.lay.tops[index] || 0
                width: pv.lay.widths[index] || 0
                height: pv.lay.heights[index] || 0
                active: index >= pv.range[0] - 1 && index <= pv.range[1] + 1
                sourceComponent: Item {
                    // A soft edge, so white pages stand off a light theme.
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -1
                        color: "transparent"
                        border.color: Qt.rgba(0, 0, 0, 0.25)
                    }
                    PdfPage {
                        id: paper
                        anchors.fill: parent
                        document: doc
                        page: slot.index
                    }
                    Repeater {
                        model: pv.searched ? P.hitsOn(pv.hits, slot.index) : []
                        Rectangle {
                            required property var modelData
                            x: modelData.x * paper.width - 1
                            y: modelData.y * paper.height - 1
                            width: modelData.w * paper.width + 2
                            height: modelData.h * paper.height + 2
                            radius: 2
                            color: modelData.i === pv.hit ? Qt.rgba(1, 0.55, 0, 0.45) : Qt.rgba(1, 0.85, 0, 0.35)
                            border.color: modelData.i === pv.hit ? "#e07000" : "transparent"
                        }
                    }
                    Repeater {
                        model: JSON.parse(doc.links(slot.index))
// uq-nav: L and Shift+L pick the page's links in turn, Return follows the picked one (handleKey)
                        MouseArea {
                            id: linkArea
                            required property var modelData
                            required property int index
                            readonly property bool picked: slot.index === pv.linkPage && index === pv.link
                            x: modelData.x * paper.width
                            y: modelData.y * paper.height
                            width: modelData.w * paper.width
                            height: modelData.h * paper.height
                            cursorShape: Qt.PointingHandCursor
                            hoverEnabled: true
                            QQC2.ToolTip.visible: (containsMouse || picked) && modelData.url !== undefined
                            QQC2.ToolTip.text: (modelData.url || "").replace(/</g, "<\u2060")  // "<" + U+2060: this control would take text that looks like HTML as HTML.
                            QQC2.ToolTip.delay: 600
                            onClicked: pv.followLink(modelData)
                            UqFocusRing { target: linkArea; shown: linkArea.picked }
                        }
                    }
// uq-nav: the Menu key or Shift+F10 opens the same menu (handleKey)
                    TapHandler {
                        // A click takes the keyboard back from the bar.
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onTapped: (ev, button) => button === Qt.RightButton ? pageMenu.popup() : pv.pageClicked()
                    }
                }
            }
        }
    }

    QQC2.Menu {
        id: pageMenu

        delegate: UqMenuItem {}
        UqMenuItem { text: "Copy this page's text"; onTriggered: pv.copyPageText() }
        UqMenuItem { text: "Fit width"; onTriggered: pv.zoomTo("width") }
        UqMenuItem { text: "Fit page"; onTriggered: pv.zoomTo("page") }
    }

    PinchHandler {
        target: null
        property real s0: 1
        onActiveChanged: if (active) s0 = pv.scale
        onActiveScaleChanged: if (active) pv.zoomTo("", s0 * activeScale, centroid.position.x - flick.x, centroid.position.y)
    }
// uq-nav: the Back and Forward buttons are Left/Right on the keyboard (handleKey)
    TapHandler {
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onTapped: function (ev, button) { pv.stepRequested(button === Qt.BackButton ? -1 : 1); }
    }

    // Loading, locked or unreadable.
    ColumnLayout {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 380)
        visible: doc.status === "locked" || doc.status === "error"
        spacing: 12
        QQC2.Label {
            Layout.alignment: Qt.AlignHCenter
            text: doc.status === "locked" ? "This PDF needs a password" : "Couldn't open this PDF"
            color: Theme.text
            font.family: Theme.fontUi
            font.pointSize: Theme.bodySize + 4
            font.bold: true
        }
        QQC2.Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: doc.status === "locked" ? (password.wrong ? "That password didn't work. Try again." : "Type the password to open it.") : doc.error
            color: password.wrong ? Theme.error : Theme.textMuted
            font.family: Theme.fontUi
            font.pointSize: Theme.bodySize
            textFormat: Text.PlainText
        }
        UqCopy {
            objectName: "pdfErrorCopy"
            Layout.alignment: Qt.AlignHCenter
            copyText: doc.status === "error" ? ["Couldn't open this PDF", doc.error].filter(s => s).join("\n") : ""
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            visible: doc.status === "locked"
            spacing: 8
            QQC2.TextField {
                id: password
                property bool wrong: false
                Layout.preferredWidth: 220
                echoMode: TextInput.Password
                placeholderText: "Password"
                color: Theme.text
                onTextEdited: wrong = false
                onAccepted: unlockButton.clicked()
                onVisibleChanged: if (visible) forceActiveFocus()
            }
            IconButton {
                id: unlockButton
                iconName: "object-unlocked"
                text: "Open"
                primary: true
                onClicked: {
                    password.wrong = !doc.unlock(password.text);
                    if (!password.wrong) {
                        password.text = "";
                        pv.forceActiveFocus();
                    }
                }
            }
        }
    }
    QQC2.BusyIndicator {
        anchors.centerIn: parent
        running: doc.status === "loading"
        visible: running
    }
}
