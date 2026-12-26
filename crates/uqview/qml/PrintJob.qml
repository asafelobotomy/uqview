import QtQuick
import org.uqview.print

// Print (Ctrl+P): the desktop's print window chooses the printer, the paper and the pages; a
// picture goes on one page, a PDF as its pages. Says how it went through `message`.
Item {
    id: job

    readonly property bool busy: printer.busy
    signal message(string kind, string text)

    /// `pdfDocument`: the open PdfDocument when `path` is a PDF, else null. `turn`: degrees the
    /// picture is turned on screen.
    function run(path, pdfDocument, turn) {
        if (path === "" || printer.busy)
            return;
        var started = pdfDocument ? printer.printPdf(pdfDocument) : printer.printPicture(path, Math.round(turn / 90));
        if (!started)
            job.message("error", pdfDocument ? "The PDF isn't ready to print yet" : "A print is already being set up");
    }

    Printer {
        id: printer
        onDone: function (error) {
            if (error === "")
                job.message("ok", "Sent to the printer");
            else if (error !== "cancelled")
                job.message("error", "Not printed: " + error);
        }
    }
}
