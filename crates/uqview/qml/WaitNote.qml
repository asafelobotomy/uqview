import QtQuick
import org.uqview.app
import QtQuick.Controls as QQC2

// Under the spinner, when a file takes long to open.
QQC2.Label {
    width: Math.min(420, parent.width - 32)
    horizontalAlignment: Text.AlignHCenter
    wrapMode: Text.Wrap
    text: "Waiting for the file. A virus scan or a slow drive can hold it back."
    color: Theme.textMuted
    font.family: Theme.fontUi
    font.pointSize: Theme.bodySize
    textFormat: Text.PlainText
}
