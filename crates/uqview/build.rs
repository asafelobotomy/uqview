use cxx_qt_build::{CxxQtBuilder, QmlFile, QmlModule};

fn main() {
    let files = [
        "qml/Main.qml",
        "qml/Tab.qml",
        "qml/TabStrip.qml",
        "qml/AppView.qml",
        "qml/TopBar.qml",
        "qml/Viewer.qml",
        "qml/Reader.qml",
        "qml/WaitNote.qml",
        "qml/Markup.qml",
        "qml/Strip.qml",
        "qml/InfoPanel.qml",
        "qml/Toast.qml",
        "qml/IconButton.qml",
        "qml/KeysHelp.qml",
        "qml/PrintJob.qml",
        "qml/logic.js",
        "qml/PdfView.qml",
        "qml/PdfBar.qml",
        "qml/PdfSide.qml",
        "qml/PdfFind.qml",
        "qml/pdf.js",
    ];
    // PDFs are drawn by poppler (poppler-qt6); pkg-config also tells cargo to link it.
    let poppler = pkg_config::Config::new()
        .atleast_version("23.0")
        .probe("poppler-qt6")
        .expect("poppler-qt6 (the poppler-qt6 package) is needed to build uqview");
    let mut module = QmlModule::new("org.uqview.app").qml_files(files.map(QmlFile::from));
    module = module.qml_files([
        QmlFile::from("Theme.qml").singleton(true),
        QmlFile::from("UqThemeBase.qml"),
        QmlFile::from("UqPick.qml"),
        QmlFile::from("UqCopy.qml"),
        // uQ's uq-nav kit: every click has a keyboard path.
        QmlFile::from("UqFocusRing.qml"),
        QmlFile::from("UqTapArea.qml"),
        // uQ's uq-qml kit: beside Theme.qml and UqPick.qml, which it uses unimported.
        QmlFile::from("UqMenuItem.qml"),
        QmlFile::from("UqScrollBar.qml"),
    ]);
    let mut builder = CxxQtBuilder::new_qml_module(module);
    for dir in &poppler.include_paths {
        builder = builder.include_dir(dir);
    }
    builder
        .qt_module("Gui")
        .qt_module("Quick")
        .qt_module("QuickControls2")
        .qt_module("Network")
        .qt_module("DBus")
        .files(["src/backend.rs", "src/app.rs"])
        .cpp_file("cpp/app.cpp")
        .cpp_file("cpp/paint.cpp")
        .cpp_file("cpp/markupcanvas.cpp")
        .cpp_file("cpp/markupcanvas.h")
        .cpp_file("cpp/instance.h")
        .cpp_file("cpp/pdf.h")
        .cpp_file("cpp/pdf.cpp")
        .cpp_file("cpp/pdfpage.cpp")
        .cpp_file("cpp/portalprint.h")
        .cpp_file("cpp/portalprint.cpp")
        .cpp_file("cpp/printer.h")
        .cpp_file("cpp/printer.cpp")
        .build();
}
