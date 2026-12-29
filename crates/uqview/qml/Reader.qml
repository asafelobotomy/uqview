import QtQuick

// Reads the details of the picture at `path` through the backend, which opens the file off the
// window's thread: a file held back (a virus scan, a slow drive) never stops the window.
Item {
    id: reader

    required property var backend
    property string path: ""
    /// Counts rewrites of the picture shown; the details say which count they are for.
    property int rev: 0
    property bool isPdf: false
    /// The view is still loading the picture itself.
    property bool drawing: false

    /// The picture whose details have come, its count, and the details.
    property string readPath: ""
    property int readRev: 0
    property var info: ({})
    readonly property bool reading: path !== "" && !isPdf && readPath !== path
    /// It takes long enough to say so.
    property bool slow: false
    /// Mark up was asked for before the picture was there.
    property bool markupWanted: false

    /// The picture shown was written again and has been read afresh.
    signal readAgain()
    signal markupReady()

    onPathChanged: {
        slow = false;
        markupWanted = false;
        read();
    }
    function read() {
        if (path !== "") {
            backend.readDetails(path, rev);
            return;
        }
        readPath = "";
        info = {};
    }

    Connections {
        target: reader.backend
        function onDetails(path, rev, info) {
            if (path !== reader.path || rev !== reader.rev)
                return;
            var again = reader.readPath === path && reader.readRev !== rev;
            reader.info = JSON.parse(info);
            reader.readRev = rev;
            reader.readPath = path;
            if (again)
                reader.readAgain();
            if (reader.markupWanted)
                reader.markupReady();
        }
    }
    // The last picture stays for a moment, so stepping through a folder doesn't flicker.
    Timer {
        interval: 250
        running: reader.reading
        onTriggered: {
            reader.readPath = "";
            reader.info = {};
        }
    }
    Timer {
        interval: 2500
        running: reader.reading || reader.drawing
        onRunningChanged: if (!running) reader.slow = false
        onTriggered: reader.slow = true
    }
}
