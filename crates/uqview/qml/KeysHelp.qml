import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.uqview.app

// The list of keyboard shortcuts (F1, or More › Keyboard shortcuts). Esc closes it; the arrow
// keys, Page Up and Page Down scroll it.
QQC2.Popup {
    id: pop
    anchors.centerIn: parent
    modal: true
    focus: true
    padding: 0
    width: Math.min(560, parent ? parent.width - 40 : 560)
    height: Math.min(640, parent ? parent.height - 40 : 640)
    closePolicy: QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside
    onOpened: flick.forceActiveFocus()
    background: Rectangle {
        color: Theme.surface
        radius: Theme.radius
        border.color: Theme.border
    }

    /// Each group: a title and rows of [keys, what they do]. Keys are separated by two spaces.
    readonly property var groups: [
        { title: "Pictures", rows: [
            ["Right  Space  PgDown", "Next picture"],
            ["Left  Backspace  PgUp", "Previous picture"],
            ["Home  End", "First and last picture"],
            ["+  -", "Zoom in and out"],
            ["F  0", "Fit to the window"],
            ["1", "Actual size"],
            ["R  Shift+R", "Turn right and left"],
            ["Ctrl+S", "Save the picture turned this way"],
            ["M", "Mark up"],
            ["T", "Copy the text or QR code in it (on uQ)"],
            ["Ctrl+C", "Copy the picture"],
            ["Del", "Move to the trash"],
            ["Ctrl+Z", "Put the trashed picture back"],
            ["I", "Details"]] },
        { title: "Mark up", rows: [
            ["P  H  A  L  B", "Pen, highlighter, arrow, line, box"],
            ["E  T  N  X  C", "Ellipse, text, number, pixelate, crop"],
            ["1  2  3", "Thin, medium and thick"],
            ["Ctrl+Z  Ctrl+Shift+Z", "Undo and redo"],
            ["Ctrl+S", "Save"],
            ["Ctrl+C", "Copy the marked-up picture"],
            ["Esc", "Leave Mark up"]] },
        { title: "PDFs", rows: [
            ["Up  Down", "Scroll"],
            ["PgDown  Space", "A screen down"],
            ["PgUp  Shift+Space", "A screen up"],
            ["Right  Left", "Next and previous page"],
            ["Home  End", "First page and the end"],
            ["Ctrl+G", "Go to a page"],
            ["+  -", "Zoom in and out"],
            ["W  F  0  1", "Fit the width, fit the page, automatic, actual size"],
            ["Ctrl+F  /", "Find"],
            ["F3  Shift+F3", "Next and previous match"],
            ["S  F9", "Show or hide the side panel"],
            ["L  Shift+L", "Next and previous link"],
            ["Return", "Follow the link"],
            ["Ctrl+C", "Copy the page's text"],
            ["Shift+F10", "The page's menu"]] },
        { title: "Window", rows: [
            ["Ctrl+O", "Open"],
            ["Ctrl+P", "Print the picture or the PDF"],
            ["Ctrl+W", "Close the tab"],
            ["Ctrl+Tab  Ctrl+Shift+Tab", "Next and previous tab"],
            ["F11", "Full screen"],
            ["Tab", "To the buttons; Esc goes back to the picture"],
            ["Ctrl+,", "Settings (in uQ Settings)"],
            ["F1", "This list"],
            ["Q  Esc  Ctrl+Q", "Quit"]] }
    ]

    contentItem: ColumnLayout {
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            QQC2.Label {
                Layout.fillWidth: true
                Layout.margins: 18
                text: "Keyboard shortcuts"
                font.pointSize: Theme.bodySize + 3
                font.weight: Font.DemiBold
                color: Theme.text
            }
            IconButton { Layout.rightMargin: 10; iconName: "window-close"; tip: "Close"; shortcut: "Esc"; onClicked: pop.close() }
        }
        Flickable {
            id: flick
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: list.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            QQC2.ScrollBar.vertical: UqScrollBar {}
            function by(d) {
                contentY = Math.max(0, Math.min(Math.max(0, contentHeight - height), contentY + d));
            }
            Keys.onUpPressed: by(-48)
            Keys.onDownPressed: by(48)
            Keys.onPressed: function (ev) {
                if (ev.key === Qt.Key_PageDown || ev.key === Qt.Key_PageUp) {
                    by(ev.key === Qt.Key_PageDown ? height - 40 : 40 - height);
                    ev.accepted = true;
                }
            }
            ColumnLayout {
                id: list
                width: flick.width
                spacing: 2
                Repeater {
                    model: pop.groups
                    delegate: ColumnLayout {
                        id: group
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.leftMargin: 18
                        Layout.rightMargin: 22
                        spacing: 2
                        QQC2.Label {
                            Layout.topMargin: 12
                            Layout.bottomMargin: 4
                            text: group.modelData.title
                            color: Theme.accent
                            font.weight: Font.DemiBold
                        }
                        Repeater {
                            model: group.modelData.rows
                            delegate: RowLayout {
                                id: line
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 6
                                Accessible.role: Accessible.StaticText
                                Accessible.name: line.modelData[1] + ": " + line.modelData[0].replace(/  /g, ", ")
                                QQC2.Label {
                                    Layout.fillWidth: true
                                    text: line.modelData[1]
                                    color: Theme.text
                                    elide: Text.ElideRight
                                    textFormat: Text.PlainText
                                }
                                Repeater {
                                    model: line.modelData[0].split("  ")
                                    delegate: Rectangle {
                                        id: chip
                                        required property string modelData
                                        implicitWidth: key.implicitWidth + 14
                                        implicitHeight: key.implicitHeight + 6
                                        radius: 5
                                        color: Theme.surfaceAlt
                                        border.color: Theme.border
                                        QQC2.Label {
                                            id: key
                                            anchors.centerIn: parent
                                            text: chip.modelData
                                            color: Theme.text
                                            font.family: Theme.fontMono
                                            textFormat: Text.PlainText
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Item { implicitHeight: 14 }
            }
        }
    }
}
