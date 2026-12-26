#include "uqview/cpp/printer.h"

#include "uqview/cpp/pdf.h"
#include "uqview/cpp/pdfshared.h"

#include <QDir>
#include <QFileInfo>
#include <QImageReader>
#include <QPainter>
#include <QPdfWriter>
#include <QTemporaryFile>
#include <QTransform>
#include <QtQml>

namespace {
constexpr int kDpi = 300;

// A name for the PDF handed to the print window: in the runtime folder, private to this login.
QString tempPdf()
{
    QString dir = qEnvironmentVariable("XDG_RUNTIME_DIR");
    if (dir.isEmpty() || !QFileInfo(dir).isWritable())
        dir = QDir::tempPath();
    QTemporaryFile f(dir + QStringLiteral("/uqview-print-XXXXXX.pdf"));
    f.setAutoRemove(false);
    return f.open() ? f.fileName() : QString();
}

// `img` on the page under `p`, as large as fits inside the margins and never larger than
// `most` times its own pixels, in the middle.
void drawFitted(QPainter &p, const QRect &page, const QImage &img, double most)
{
    const double scale = qMin(most, qMin(double(page.width()) / img.width(), double(page.height()) / img.height()));
    const QSizeF size(img.width() * scale, img.height() * scale);
    const QRectF target(page.x() + (page.width() - size.width()) / 2, page.y() + (page.height() - size.height()) / 2,
                        size.width(), size.height());
    p.setRenderHint(QPainter::SmoothPixmapTransform);
    p.drawImage(target, img);
}
} // namespace

QString uqview::picturePdf(const QString &path, int turn, const uqprint::Choice &choice, QString *error)
{
    QImageReader reader(path);
    reader.setAutoTransform(true);
    QImage img = reader.read();
    if (img.isNull()) {
        *error = QStringLiteral("The picture couldn't be read: %1").arg(reader.errorString());
        return QString();
    }
    if (turn % 4 != 0)
        img = img.transformed(QTransform().rotate(90.0 * ((turn % 4 + 4) % 4)));
    const QString out = tempPdf();
    QPdfWriter pdf(out);
    pdf.setResolution(kDpi);
    pdf.setPageLayout(choice.layout);
    pdf.setTitle(QFileInfo(path).fileName());
    QPainter p;
    if (out.isEmpty() || !p.begin(&pdf)) {
        *error = QStringLiteral("No room to make the page ready");
        return QString();
    }
    // The painter starts at the margins. A small picture stays the size it is on a screen
    // (96 dots to the inch) instead of being blown up to the whole sheet.
    const QRect page(QPoint(0, 0), choice.layout.paintRectPixels(kDpi).size());
    drawFitted(p, page, img, kDpi / 96.0);
    p.end();
    return out;
}

Printer::Printer(QObject *parent) : QObject(parent)
{
    connect(&m_portal, &PortalPrint::busyChanged, this, &Printer::busyChanged);
    connect(&m_portal, &PortalPrint::done, this, &Printer::done);
}

bool Printer::printPicture(const QString &path, int turn)
{
    return m_portal.start(QFileInfo(path).fileName(), [path, turn](const uqprint::Choice &c, QString *error, bool *) {
        return uqview::picturePdf(path, turn, c, error);
    });
}

bool Printer::printPdf(PdfDocument *doc)
{
    if (!doc || doc->status() != QLatin1String("ready"))
        return false;
    const QString path = doc->source();
    const QByteArray password = doc->shared() ? doc->shared()->currentPassword() : QByteArray();
    return m_portal.start(QFileInfo(path).fileName(), [path, password](const uqprint::Choice &c, QString *error, bool *removeAfter) {
        // Every page of a PDF that needs no password: the file itself, so text stays text.
        if (c.all && password.isEmpty()) {
            *removeAfter = false;
            return path;
        }
        // A document of this thread's own (pdfshared.h: one thread at a time).
        const std::unique_ptr<Poppler::Document> pdfDoc = uqview::openPdf(path, password);
        if (!pdfDoc || pdfDoc->isLocked()) {
            *error = QStringLiteral("The PDF couldn't be read");
            return QString();
        }
        const QList<int> pages = c.pages(pdfDoc->numPages());
        if (pages.isEmpty()) {
            *error = QStringLiteral("The PDF has none of the pages asked for (it has %1)").arg(pdfDoc->numPages());
            return QString();
        }
        const QString out = tempPdf();
        QPdfWriter pdf(out);
        pdf.setResolution(kDpi);
        pdf.setPageLayout(c.layout);
        QPainter p;
        if (out.isEmpty() || !p.begin(&pdf)) {
            *error = QStringLiteral("No room to make the pages ready");
            return QString();
        }
        const QRect sheet(QPoint(0, 0), c.layout.paintRectPixels(kDpi).size());
        bool first = true;
        for (const int n : pages) {
            const std::unique_ptr<Poppler::Page> page = pdfDoc->page(n);
            const QImage img = page ? page->renderToImage(kDpi, kDpi) : QImage();
            if (img.isNull())
                continue;
            if (!first)
                pdf.newPage();
            first = false;
            drawFitted(p, sheet, img, 1.0); // a page is never printed larger than it is
        }
        p.end();
        return out;
    });
}

void uqview::registerPrintTypes()
{
    qmlRegisterType<Printer>("org.uqview.print", 1, 0, "Printer");
}
