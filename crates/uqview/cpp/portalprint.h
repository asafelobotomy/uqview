#pragma once
// Printing through the desktop's own print window (org.freedesktop.portal.Print, which on uQ is
// uQportal's): the app asks, the person chooses a printer, paper and pages there, the app lays
// its pages out as a PDF for that choice, and the desktop prints the PDF. No printer code here.
#include <QList>
#include <QObject>
#include <QPageLayout>
#include <QPair>
#include <QString>
#include <QVariantMap>

#include <functional>

namespace uqprint {

/// What was chosen in the print window, as far as the app must follow it. Copies, two sides,
/// pages per sheet and the like are the printer's work.
struct Choice {
    QPageLayout layout;            // paper, which way up, margins
    bool all = true;               // every page, or only `ranges`
    QList<QPair<int, int>> ranges; // first and last page, counted from 0, both included

    bool wants(int page) const;
    /// The pages to print of a document with `count` pages, in order.
    QList<int> pages(int count) const;
};

/// From the portal's answer (GtkPrintSettings and GtkPageSetup as string and number maps).
Choice choiceFrom(const QVariantMap &settings, const QVariantMap &pageSetup);

} // namespace uqprint

class PortalPrint : public QObject
{
    Q_OBJECT
public:
    /// Makes the PDF for a choice and returns its path ("" and `error` when it can't). Runs off
    /// the window's thread. `removeAfter` false keeps the file (it is the person's own PDF).
    using Render = std::function<QString(const uqprint::Choice &, QString *error, bool *removeAfter)>;

    explicit PortalPrint(QObject *parent = nullptr);
    bool busy() const { return m_busy; }
    /// Opens the print window titled `title`. One at a time: false while one is open.
    bool start(const QString &title, Render render);

Q_SIGNALS:
    void busyChanged();
    /// "" when the document went to the printer, "cancelled", or why it couldn't be printed.
    void done(const QString &error);

private Q_SLOTS:
    void prepared(uint code, const QVariantMap &results);
    void printed(uint code, const QVariantMap &results);

private:
    QString request(const char *slot);
    void rendered(const QString &pdf, const QString &error, bool removeAfter);
    void finish(const QString &error);

    bool m_busy = false;
    int m_serial = 0;
    uint m_token = 0;
    QString m_title;
    QString m_path; // of the request being waited for
    const char *m_slot = nullptr;
    Render m_render;
};
