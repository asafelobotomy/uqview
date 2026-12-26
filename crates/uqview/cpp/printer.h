#pragma once
#include "uqview/cpp/portalprint.h"

#include <QObject>
#include <QString>

class PdfDocument;

// Print for QML (org.uqview.print 1.0): a picture goes on one page, as large as fits; a PDF goes
// as it is, or, when only some pages are asked for or it needs its password, as those pages
// drawn at print quality.
class Printer : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
public:
    explicit Printer(QObject *parent = nullptr);
    bool busy() const { return m_portal.busy(); }

    /// `turn`: quarter turns to the right, as the viewer shows it.
    Q_INVOKABLE bool printPicture(const QString &path, int turn);
    Q_INVOKABLE bool printPdf(PdfDocument *doc);

Q_SIGNALS:
    void busyChanged();
    /// "" = sent to the printer, "cancelled", else why not.
    void done(const QString &error);

private:
    PortalPrint m_portal;
};

namespace uqview {
/// The PDF of one picture on one page of `choice`. "" and `error` when it can't be made.
QString picturePdf(const QString &path, int turn, const uqprint::Choice &choice, QString *error);
void registerPrintTypes();
} // namespace uqview
