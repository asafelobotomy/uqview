#pragma once
#include <QFileSystemWatcher>
#include <QImage>
#include <QObject>
#include <QPointer>
#include <QQuickPaintedItem>
#include <QString>
#include <QTimer>

#include <atomic>
#include <memory>

namespace Poppler {
class Document;
}

namespace uqview {
struct PdfShared;
}

// A PDF opened for reading (poppler-qt6). QML gives it a path; it loads in the background and
// tells the view how many pages there are and how big each is. Pages are drawn by PdfPage items;
// search runs off the window's thread. The file is watched, so a PDF rewritten on disk (a LaTeX
// build, a download finishing) shows its new pages.
class PdfDocument : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)
    // "empty", "loading", "ready", "locked" (needs a password) or "error".
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QString error READ error NOTIFY statusChanged)
    Q_PROPERTY(int pageCount READ pageCount NOTIFY statusChanged)
    // Each page's size in points as a JSON array of [width, height].
    Q_PROPERTY(QString pagesJson READ pagesJson NOTIFY statusChanged)
    // {title, author, subject, creator, producer, created, modified, version, pages} as JSON.
    Q_PROPERTY(QString infoJson READ infoJson NOTIFY statusChanged)
    // The table of contents, flattened: [{title, depth, page (0-based), top (0..1)}] as JSON.
    Q_PROPERTY(QString outlineJson READ outlineJson NOTIFY statusChanged)
    // Goes up whenever the pages must be drawn again (the file changed, or was unlocked).
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(bool searching READ searching NOTIFY searchingChanged)

public:
    explicit PdfDocument(QObject *parent = nullptr);
    ~PdfDocument() override;

    QString source() const { return m_source; }
    void setSource(const QString &path);
    QString status() const { return m_status; }
    QString error() const { return m_error; }
    int pageCount() const { return m_pageCount; }
    QString pagesJson() const { return m_pagesJson; }
    QString infoJson() const { return m_infoJson; }
    QString outlineJson() const { return m_outlineJson; }
    int revision() const { return m_revision; }
    bool searching() const { return m_searching; }

    std::shared_ptr<uqview::PdfShared> shared() const { return m_shared; }

    // Try a password on a locked PDF; false when it's wrong.
    Q_INVOKABLE bool unlock(const QString &password);
    // The links on a page: [{x, y, w, h (0..1 of the page), page?, top?, url?}] as JSON.
    Q_INVOKABLE QString links(int page) const;
    // The text of a page, or of the part of it in (x, y, w, h) given as 0..1 of the page.
    Q_INVOKABLE QString text(int page, double x = 0, double y = 0, double w = 1, double h = 1) const;
    Q_INVOKABLE bool copyText(const QString &text) const;
    // Find `text` on every page; answers with searchDone. A new search stops an older one.
    Q_INVOKABLE void search(const QString &text, bool matchCase);
    Q_INVOKABLE void cancelSearch();

Q_SIGNALS:
    void sourceChanged();
    void statusChanged();
    void revisionChanged();
    void searchingChanged();
    // `hits`: [{page, x, y, w, h}] (0..1 of the page) as JSON, in reading order.
    void searchDone(const QString &text, const QString &hits);

private:
    void load();
    void loaded(int token, std::shared_ptr<Poppler::Document> doc, bool locked, const QString &error);
    void publish();
    void setStatus(const QString &status, const QString &error = {});

    QString m_source;
    QString m_status = QStringLiteral("empty");
    QString m_error;
    int m_pageCount = 0;
    QString m_pagesJson = QStringLiteral("[]");
    QString m_infoJson = QStringLiteral("{}");
    QString m_outlineJson = QStringLiteral("[]");
    int m_revision = 0;
    bool m_searching = false;
    QByteArray m_password;
    int m_loadToken = 0;
    std::shared_ptr<std::atomic<int>> m_searchToken;
    // Used on the window's thread only (links, text, outline); rendering and search have their own.
    std::shared_ptr<Poppler::Document> m_doc;
    std::shared_ptr<uqview::PdfShared> m_shared;
    QFileSystemWatcher m_watch;
    QTimer m_reload;
};

// One page of a PdfDocument, drawn at the item's size. The page is rendered off the window's
// thread; until it arrives (and while a new size renders) the last one is shown stretched, so
// zooming and scrolling never wait.
class PdfPage : public QQuickPaintedItem
{
    Q_OBJECT
    Q_PROPERTY(PdfDocument *document READ document WRITE setDocument NOTIFY documentChanged)
    Q_PROPERTY(int page READ page WRITE setPage NOTIFY pageChanged)
    // Draw at most this many device pixels along the longer side (keeps 400 % zoom in memory).
    Q_PROPERTY(int maxPixels READ maxPixels WRITE setMaxPixels NOTIFY maxPixelsChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY readyChanged)

public:
    explicit PdfPage(QQuickItem *parent = nullptr);
    ~PdfPage() override;

    PdfDocument *document() const { return m_document; }
    void setDocument(PdfDocument *d);
    int page() const { return m_page; }
    void setPage(int p);
    int maxPixels() const { return m_maxPixels; }
    void setMaxPixels(int m);
    bool ready() const { return !m_image.isNull(); }

    void paint(QPainter *painter) override;

Q_SIGNALS:
    void documentChanged();
    void pageChanged();
    void maxPixelsChanged();
    void readyChanged();

protected:
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;

private:
    void schedule();
    void render();

    QPointer<PdfDocument> m_document;
    QMetaObject::Connection m_revisionConn;
    int m_page = 0;
    int m_maxPixels = 6000;
    QImage m_image;
    QSize m_wanted;
    int m_wantedRevision = -1;
    QTimer m_debounce;
    std::shared_ptr<std::atomic<int>> m_token;
};

namespace uqview {
void registerPdfTypes();
}
