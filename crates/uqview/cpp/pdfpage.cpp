// PdfPage (one page, drawn off the window's thread) and the shared render threads. PdfDocument
// is in pdf.cpp.
#include "uqview/cpp/pdf.h"
#include "uqview/cpp/pdfshared.h"

#include <QPainter>
#include <QQuickWindow>
#include <QtMath>

#include <mutex>

namespace uqview {

std::unique_ptr<Poppler::Document> openPdf(const QString &path, const QByteArray &password)
{
    std::unique_ptr<Poppler::Document> d = Poppler::Document::load(path, password, password);
    if (!d)
        return d;
    if (d->isLocked() && !password.isEmpty())
        d->unlock(password, password);
    d->setRenderHint(Poppler::Document::Antialiasing, true);
    d->setRenderHint(Poppler::Document::TextAntialiasing, true);
    d->setRenderHint(Poppler::Document::TextHinting, true);
    d->setRenderHint(Poppler::Document::TextSlightHinting, true);
    d->setRenderHint(Poppler::Document::ThinLineShape, true);
    return d;
}

QThreadPool *renderPool()
{
    static QThreadPool *pool = [] {
        auto *p = new QThreadPool;
        p->setMaxThreadCount(kRenderThreads);
        p->setExpiryTimeout(30000);
        return p;
    }();
    return pool;
}

QImage PdfShared::render(int page, QSize size)
{
    // As many slots as render threads, so one is always free; the loop is only a safeguard.
    Slot *slot = nullptr;
    for (Slot &s : docs) {
        if (s.lock.tryLock()) {
            slot = &s;
            break;
        }
    }
    if (!slot) {
        slot = &docs[0];
        slot->lock.lock();
    }
    std::unique_lock<QMutex> held(slot->lock, std::adopt_lock);
    const int rev = revision.load();
    if (!slot->doc || slot->revision != rev) {
        slot->doc = openPdf(path, currentPassword());
        slot->revision = rev;
    }
    if (!slot->doc || slot->doc->isLocked())
        return {};
    std::unique_ptr<Poppler::Page> p = slot->doc->page(page);
    if (!p)
        return {};
    const QSizeF pts = p->pageSizeF();
    if (pts.width() <= 0 || pts.height() <= 0 || size.isEmpty())
        return {};
    const double dpiX = 72.0 * size.width() / pts.width();
    const double dpiY = 72.0 * size.height() / pts.height();
    return p->renderToImage(dpiX, dpiY);
}

} // namespace uqview

PdfPage::PdfPage(QQuickItem *parent)
    : QQuickPaintedItem(parent)
    , m_token(std::make_shared<std::atomic<int>>(0))
{
    m_debounce.setSingleShot(true);
    connect(&m_debounce, &QTimer::timeout, this, &PdfPage::render);
    setOpaquePainting(true);
}

PdfPage::~PdfPage()
{
    // Renders still queued for this item see the change and skip.
    m_token->fetch_add(1);
}

void PdfPage::setDocument(PdfDocument *d)
{
    if (m_document == d)
        return;
    disconnect(m_revisionConn);
    m_document = d;
    if (d)
        m_revisionConn = connect(d, &PdfDocument::revisionChanged, this, &PdfPage::schedule);
    m_image = {};
    Q_EMIT documentChanged();
    Q_EMIT readyChanged();
    schedule();
}

void PdfPage::setPage(int p)
{
    if (m_page == p)
        return;
    m_page = p;
    m_image = {};
    Q_EMIT pageChanged();
    Q_EMIT readyChanged();
    update();
    schedule();
}

void PdfPage::setMaxPixels(int m)
{
    if (m_maxPixels == m)
        return;
    m_maxPixels = m;
    Q_EMIT maxPixelsChanged();
    schedule();
}

void PdfPage::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickPaintedItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size())
        schedule();
}

void PdfPage::itemChange(ItemChange change, const ItemChangeData &value)
{
    QQuickPaintedItem::itemChange(change, value);
    if (change == ItemSceneChange || change == ItemDevicePixelRatioHasChanged)
        schedule();
}

void PdfPage::schedule()
{
    if (!m_document || !m_document->shared() || width() < 1 || height() < 1)
        return;
    const qreal dpr = window() ? window()->effectiveDevicePixelRatio() : 1.0;
    QSize want(qCeil(width() * dpr), qCeil(height() * dpr));
    const int longer = qMax(want.width(), want.height());
    if (longer > m_maxPixels)
        want = want.scaled(m_maxPixels, m_maxPixels, Qt::KeepAspectRatio);
    const int rev = m_document->revision();
    if (want == m_wanted && rev == m_wantedRevision && !m_image.isNull())
        return;
    m_wanted = want;
    m_wantedRevision = rev;
    // The first picture of a page comes at once; a new size waits until zooming settles.
    m_debounce.start(m_image.isNull() ? 0 : 120);
}

void PdfPage::render()
{
    if (!m_document || !m_document->shared())
        return;
    const int mine = m_token->fetch_add(1) + 1;
    std::shared_ptr<std::atomic<int>> token = m_token;
    std::shared_ptr<uqview::PdfShared> shared = m_document->shared();
    const int page = m_page;
    const QSize size = m_wanted;
    QPointer<PdfPage> self(this);
    uqview::renderPool()->start([=] {
        if (token->load() != mine)
            return; // scrolled away or asked for another size meanwhile
        QImage img = shared->render(page, size);
        if (img.isNull() || token->load() != mine)
            return;
        if (!self)
            return;
        QMetaObject::invokeMethod(
            self.data(),
            [self, token, mine, img] {
                if (!self || token->load() != mine)
                    return;
                const bool was = !self->m_image.isNull();
                self->m_image = img;
                self->update();
                if (!was)
                    Q_EMIT self->readyChanged();
            },
            Qt::QueuedConnection);
    });
}

void PdfPage::paint(QPainter *painter)
{
    const QRectF r = boundingRect();
    painter->fillRect(r, Qt::white);
    if (m_image.isNull())
        return;
    painter->setRenderHint(QPainter::SmoothPixmapTransform, true);
    painter->drawImage(r, m_image);
}
