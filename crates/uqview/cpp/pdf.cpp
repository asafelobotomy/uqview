// PdfDocument: loads a PDF in the background and answers the view's questions about it (page
// sizes, details, contents, links, text, search). Pages are drawn by PdfPage (pdfpage.cpp).
#include "uqview/cpp/pdf.h"
#include "uqview/cpp/pdfshared.h"

#include <QClipboard>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QtQml/qqml.h>

namespace {
QString compact(const QJsonValue &v)
{
    const QJsonDocument d = v.isArray() ? QJsonDocument(v.toArray()) : QJsonDocument(v.toObject());
    return QString::fromUtf8(d.toJson(QJsonDocument::Compact));
}

QJsonObject rectJson(const QRectF &r)
{
    return {{"x", r.x()}, {"y", r.y()}, {"w", r.width()}, {"h", r.height()}};
}

// What the view needs to know about an opened (and unlocked) PDF.
struct Described {
    int count = 0;
    QString pages = QStringLiteral("[]");
    QString info = QStringLiteral("{}");
    QString outline = QStringLiteral("[]");
};

void flatten(Poppler::Document &doc, const QVector<Poppler::OutlineItem> &items, int depth, QJsonArray &out)
{
    for (const Poppler::OutlineItem &it : items) {
        if (it.isNull())
            continue;
        QJsonObject o {{"title", it.name().simplified()}, {"depth", depth}, {"page", -1}, {"top", 0}};
        if (const auto dest = it.destination()) {
            int page = dest->pageNumber();
            double top = dest->isChangeTop() ? dest->top() : 0;
            if (page <= 0 && !dest->destinationName().isEmpty()) {
                if (auto named = doc.linkDestination(dest->destinationName())) {
                    page = named->pageNumber();
                    top = named->isChangeTop() ? named->top() : 0;
                }
            }
            o["page"] = page - 1;
            o["top"] = top;
        }
        out.append(o);
        if (out.size() < 2000 && it.hasChildren())
            flatten(doc, it.children(), depth + 1, out);
    }
}

Described describe(Poppler::Document &doc)
{
    Described d;
    d.count = doc.numPages();
    QJsonArray pages;
    for (int i = 0; i < d.count; i++) {
        std::unique_ptr<Poppler::Page> p = doc.page(i);
        const QSizeF s = p ? p->pageSizeF() : QSizeF(612, 792);
        pages.append(QJsonArray {s.width(), s.height()});
    }
    d.pages = compact(pages);
    const auto version = doc.getPdfVersion();
    const auto date = [](const QDateTime &t) { return t.isValid() ? t.toString(Qt::ISODate) : QString(); };
    d.info = compact(QJsonObject {
        {"title", doc.title().simplified()},
        {"author", doc.author().simplified()},
        {"subject", doc.subject().simplified()},
        {"creator", doc.creator().simplified()},
        {"producer", doc.producer().simplified()},
        {"created", date(doc.creationDate())},
        {"modified", date(doc.modificationDate())},
        {"version", QStringLiteral("%1.%2").arg(version.major).arg(version.minor)},
        {"pages", d.count},
    });
    QJsonArray outline;
    flatten(doc, doc.outline(), 0, outline);
    d.outline = compact(outline);
    return d;
}
} // namespace

PdfDocument::PdfDocument(QObject *parent)
    : QObject(parent)
    , m_searchToken(std::make_shared<std::atomic<int>>(0))
{
    m_reload.setSingleShot(true);
    // Editors and builds write a file in steps: wait until it has been quiet for a moment.
    m_reload.setInterval(400);
    connect(&m_watch, &QFileSystemWatcher::fileChanged, this, [this] { m_reload.start(); });
    connect(&m_reload, &QTimer::timeout, this, [this] {
        if (!QFileInfo::exists(m_source))
            return; // removed, or being replaced: the next change brings it back
        if (!m_watch.files().contains(m_source))
            m_watch.addPath(m_source);
        load();
    });
}

PdfDocument::~PdfDocument()
{
    m_searchToken->fetch_add(1);
}

void PdfDocument::setSource(const QString &path)
{
    if (m_source == path)
        return;
    if (!m_watch.files().isEmpty())
        m_watch.removePaths(m_watch.files());
    m_source = path;
    m_password.clear();
    m_doc.reset();
    m_shared.reset();
    cancelSearch();
    Q_EMIT sourceChanged();
    if (path.isEmpty()) {
        m_pageCount = 0;
        m_pagesJson = QStringLiteral("[]");
        setStatus(QStringLiteral("empty"));
        return;
    }
    m_watch.addPath(path);
    m_shared = std::make_shared<uqview::PdfShared>(path, QByteArray());
    load();
}

void PdfDocument::setStatus(const QString &status, const QString &error)
{
    m_status = status;
    m_error = error;
    Q_EMIT statusChanged();
}

void PdfDocument::load()
{
    const int token = ++m_loadToken;
    if (m_status != QLatin1String("ready"))
        setStatus(QStringLiteral("loading"));
    const QString path = m_source;
    const QByteArray pw = m_password;
    QPointer<PdfDocument> self(this);
    QThreadPool::globalInstance()->start([self, token, path, pw] {
        std::shared_ptr<Poppler::Document> doc = uqview::openPdf(path, pw);
        QString error;
        if (!doc)
            error = QFileInfo::exists(path) ? QStringLiteral("This file isn't a PDF uQview can read, or it is damaged.")
                                            : QStringLiteral("The file is gone.");
        const bool locked = doc && doc->isLocked();
        if (!self)
            return;
        QMetaObject::invokeMethod(self.data(), [self, token, doc, locked, error] {
            if (self)
                self->loaded(token, doc, locked, error);
        }, Qt::QueuedConnection);
    });
}

void PdfDocument::loaded(int token, std::shared_ptr<Poppler::Document> doc, bool locked, const QString &error)
{
    if (token != m_loadToken)
        return;
    if (!doc) {
        m_doc.reset();
        setStatus(QStringLiteral("error"), error);
        return;
    }
    m_doc = doc;
    if (locked) {
        setStatus(QStringLiteral("locked"));
        return;
    }
    publish();
}

// The document is open and unlocked: tell the view about it and draw the pages again.
void PdfDocument::publish()
{
    const Described d = describe(*m_doc);
    m_pageCount = d.count;
    m_pagesJson = d.pages;
    m_infoJson = d.info;
    m_outlineJson = d.outline;
    m_shared->setPassword(m_password);
    m_shared->revision.fetch_add(1);
    m_revision++;
    setStatus(d.count > 0 ? QStringLiteral("ready") : QStringLiteral("error"),
              d.count > 0 ? QString() : QStringLiteral("This PDF has no pages."));
    Q_EMIT revisionChanged();
}

bool PdfDocument::unlock(const QString &password)
{
    if (!m_doc || !m_doc->isLocked())
        return false;
    const QByteArray pw = password.toUtf8();
    m_doc->unlock(pw, pw);
    if (m_doc->isLocked()) {
        // Older PDFs keep passwords in Latin-1.
        const QByteArray latin = password.toLatin1();
        m_doc->unlock(latin, latin);
        if (m_doc->isLocked())
            return false;
        m_password = latin;
    } else {
        m_password = pw;
    }
    publish();
    return true;
}

QString PdfDocument::links(int page) const
{
    QJsonArray out;
    if (!m_doc || m_doc->isLocked())
        return compact(out);
    std::unique_ptr<Poppler::Page> p = m_doc->page(page);
    if (!p)
        return compact(out);
    for (const std::unique_ptr<Poppler::Link> &l : p->links()) {
        QJsonObject o = rectJson(l->linkArea().normalized());
        if (l->linkType() == Poppler::Link::Goto) {
            const auto *g = static_cast<const Poppler::LinkGoto *>(l.get());
            if (g->isExternal())
                continue;
            Poppler::LinkDestination dest = g->destination();
            int target = dest.pageNumber();
            double top = dest.isChangeTop() ? dest.top() : 0;
            if (target <= 0 && !dest.destinationName().isEmpty()) {
                if (auto named = m_doc->linkDestination(dest.destinationName())) {
                    target = named->pageNumber();
                    top = named->isChangeTop() ? named->top() : 0;
                }
            }
            if (target <= 0)
                continue;
            o["page"] = target - 1;
            o["top"] = top;
        } else if (l->linkType() == Poppler::Link::Browse) {
            const QString url = static_cast<const Poppler::LinkBrowse *>(l.get())->url();
            if (url.isEmpty())
                continue;
            o["url"] = url;
        } else {
            continue;
        }
        out.append(o);
    }
    return compact(out);
}

QString PdfDocument::text(int page, double x, double y, double w, double h) const
{
    if (!m_doc || m_doc->isLocked())
        return {};
    std::unique_ptr<Poppler::Page> p = m_doc->page(page);
    if (!p)
        return {};
    const QSizeF s = p->pageSizeF();
    const QRectF all(0, 0, s.width(), s.height());
    const QRectF r(x * s.width(), y * s.height(), w * s.width(), h * s.height());
    return p->text(r.contains(all) ? QRectF() : r).trimmed();
}

bool PdfDocument::copyText(const QString &text) const
{
    if (text.isEmpty())
        return false;
    QGuiApplication::clipboard()->setText(text);
    return true;
}

void PdfDocument::cancelSearch()
{
    m_searchToken->fetch_add(1);
    if (m_searching) {
        m_searching = false;
        Q_EMIT searchingChanged();
    }
}

void PdfDocument::search(const QString &text, bool matchCase)
{
    cancelSearch();
    if (text.trimmed().isEmpty() || !m_shared || m_status != QLatin1String("ready")) {
        Q_EMIT searchDone(text, QStringLiteral("[]"));
        return;
    }
    m_searching = true;
    Q_EMIT searchingChanged();
    const int mine = m_searchToken->load();
    std::shared_ptr<std::atomic<int>> token = m_searchToken;
    const QString path = m_source;
    const QByteArray pw = m_password;
    QPointer<PdfDocument> self(this);
    QThreadPool::globalInstance()->start([=] {
        // Its own document: searching never waits for, or holds up, the pages being drawn.
        std::unique_ptr<Poppler::Document> doc = uqview::openPdf(path, pw);
        QJsonArray hits;
        Poppler::Page::SearchFlags flags = Poppler::Page::IgnoreDiacritics | Poppler::Page::AcrossLines;
        if (!matchCase)
            flags |= Poppler::Page::IgnoreCase;
        const int n = doc && !doc->isLocked() ? doc->numPages() : 0;
        for (int i = 0; i < n && token->load() == mine && hits.size() < 5000; i++) {
            std::unique_ptr<Poppler::Page> p = doc->page(i);
            if (!p)
                continue;
            const QSizeF s = p->pageSizeF();
            for (const QRectF &r : p->search(text, flags)) {
                QJsonObject o = rectJson(QRectF(r.x() / s.width(), r.y() / s.height(), r.width() / s.width(), r.height() / s.height()));
                o["page"] = i;
                hits.append(o);
            }
        }
        if (token->load() != mine || !self)
            return;
        const QString json = compact(hits);
        QMetaObject::invokeMethod(self.data(), [self, token, mine, text, json] {
            if (!self || token->load() != mine)
                return;
            self->m_searching = false;
            Q_EMIT self->searchingChanged();
            Q_EMIT self->searchDone(text, json);
        }, Qt::QueuedConnection);
    });
}

void uqview::registerPdfTypes()
{
    // poppler prints its parse errors ("Incorrect password", damaged files) to stderr; the view
    // already says what went wrong, so keep them out of uQ's logs.
    Poppler::setDebugErrorFunction([](const QString &, const QVariant &) {}, QVariant());
    qmlRegisterType<PdfDocument>("org.uqview.pdf", 1, 0, "PdfDocument");
    qmlRegisterType<PdfPage>("org.uqview.pdf", 1, 0, "PdfPage");
}
