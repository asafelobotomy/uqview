import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.uqview.app
import "pdf.js" as P

// Find in a PDF: type and press Enter; Enter and Shift+Enter (or F3, Shift+F3) step through the
// matches, Esc closes. The matches are lit on the pages by PdfView.
Rectangle {
    id: find

    required property Item view       // the PdfView
    signal closed()

    function open() {
        field.forceActiveFocus();
        field.selectAll();
    }
    function next(dir) {
        var text = field.text.trim();
        if (text === "")
            return;
        if (text !== find.asked || caseBox.checked !== find.askedCase) {
            find.asked = text;
            find.askedCase = caseBox.checked;
            view.find(text, caseBox.checked);
        } else {
            view.showHit(view.hit + dir);
        }
    }
    property string asked: ""
    property bool askedCase: false

    implicitHeight: 44
    color: Theme.surface
    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Theme.border }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.gap
        anchors.rightMargin: Theme.gap
        spacing: 6

        QQC2.TextField {
            id: field
            Layout.preferredWidth: 280
            placeholderText: "Find in this PDF"
            color: Theme.text
            font.family: Theme.fontUi
            selectByMouse: true
            background: Rectangle {
                radius: Math.max(4, Theme.radiusControl)
                color: Theme.bg
                border.color: field.activeFocus ? Theme.accent : Theme.border
            }
            onTextEdited: if (text.trim() === "") { find.asked = ""; find.view.clearFind(); }
            Keys.onPressed: function (ev) {
                if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter || ev.key === Qt.Key_F3) {
                    find.next(ev.modifiers & Qt.ShiftModifier ? -1 : 1);
                    ev.accepted = true;
                } else if (ev.key === Qt.Key_Escape) {
                    find.closed();
                    ev.accepted = true;
                }
            }
        }
        IconButton { iconName: "go-up"; tip: "Previous match"; shortcut: "Shift+Enter"; enabled: find.view.hits.length > 0; onClicked: find.next(-1) }
        IconButton { iconName: "go-down"; tip: "Next match"; shortcut: "Enter"; enabled: field.text.trim() !== ""; onClicked: find.next(1) }
        QQC2.CheckBox {
            id: caseBox
            text: "Match case"
            focusPolicy: Qt.TabFocus
            onToggled: if (find.asked !== "") find.next(1)
            indicator: Rectangle {
                x: caseBox.leftPadding
                anchors.verticalCenter: parent.verticalCenter
                implicitWidth: 18
                implicitHeight: 18
                radius: 4
                color: caseBox.checked ? Theme.accent : Theme.bg
                border.color: caseBox.visualFocus ? Theme.text : caseBox.checked ? Theme.accent : Theme.border
                border.width: caseBox.visualFocus ? 2 : 1
                QQC2.Label {
                    anchors.centerIn: parent
                    visible: caseBox.checked
                    text: "✓"
                    color: Theme.accentText
                    font.pixelSize: 13
                    font.bold: true
                }
            }
            contentItem: QQC2.Label {
                leftPadding: caseBox.indicator.width + caseBox.spacing
                textFormat: Text.PlainText
                text: caseBox.text
                color: Theme.text
                font.family: Theme.fontUi
                font.pointSize: Theme.bodySize
                verticalAlignment: Text.AlignVCenter
            }
        }
        QQC2.BusyIndicator {
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            running: find.view.doc.searching
            visible: running
        }
        QQC2.Label {
            Layout.fillWidth: true
            text: P.hitLabel(find.view.hit, find.view.hits.length, find.view.searched && find.asked !== "")
            color: find.view.searched && find.view.hits.length === 0 ? Theme.error : Theme.textMuted
            font.family: Theme.fontUi
            font.pointSize: Theme.bodySize
            textFormat: Text.PlainText
        }
        IconButton { iconName: "window-close"; tip: "Close"; shortcut: "Esc"; onClicked: find.closed() }
    }
}
