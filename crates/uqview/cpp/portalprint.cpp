#include "uqview/cpp/portalprint.h"

#include <QCoreApplication>
#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusUnixFileDescriptor>
#include <QFile>
#include <QMarginsF>
#include <QPageSize>
#include <QPointer>
#include <QSizeF>
#include <QThread>

namespace uqprint {

bool Choice::wants(int page) const
{
    if (all)
        return true;
    for (const auto &r : ranges) {
        if (page >= r.first && page <= r.second)
            return true;
    }
    return false;
}

QList<int> Choice::pages(int count) const
{
    QList<int> out;
    for (int i = 0; i < count; ++i) {
        if (wants(i))
            out.append(i);
    }
    return out;
}

Choice choiceFrom(const QVariantMap &settings, const QVariantMap &pageSetup)
{
    Choice c;
    // Paper: the page setup gives millimetres; the settings repeat them as text.
    double w = pageSetup.value(QStringLiteral("Width")).toDouble(), h = pageSetup.value(QStringLiteral("Height")).toDouble();
    if (w <= 0 || h <= 0) {
        w = settings.value(QStringLiteral("paper-width")).toString().toDouble();
        h = settings.value(QStringLiteral("paper-height")).toString().toDouble();
    }
    const QPageSize paper = w > 0 && h > 0 ? QPageSize(QSizeF(w, h), QPageSize::Millimeter, QString(), QPageSize::FuzzyMatch)
                                           : QPageSize(QPageSize::A4);
    QString way = pageSetup.value(QStringLiteral("Orientation")).toString();
    if (way.isEmpty())
        way = settings.value(QStringLiteral("orientation")).toString();
    const auto margin = [&pageSetup](const char *key) {
        const QVariant v = pageSetup.value(QLatin1String(key));
        return v.isValid() ? qBound(0.0, v.toDouble(), 100.0) : 6.35; // a quarter inch, as GTK has it
    };
    c.layout = QPageLayout(paper, way.contains(QLatin1String("landscape")) ? QPageLayout::Landscape : QPageLayout::Portrait,
                           QMarginsF(margin("MarginLeft"), margin("MarginTop"), margin("MarginRight"), margin("MarginBottom")),
                           QPageLayout::Millimeter);
    if (settings.value(QStringLiteral("print-pages")).toString() == QLatin1String("ranges")) {
        const QStringList parts = settings.value(QStringLiteral("page-ranges")).toString().split(u',', Qt::SkipEmptyParts);
        for (const QString &part : parts) {
            bool okA = false, okB = false;
            const int a = part.section(u'-', 0, 0).trimmed().toInt(&okA);
            const int b = part.contains(u'-') ? part.section(u'-', 1, 1).trimmed().toInt(&okB) : a;
            if (okA && a >= 0)
                c.ranges.append({a, part.contains(u'-') && !okB ? INT_MAX : qMax(a, b)});
        }
        c.all = c.ranges.isEmpty();
    }
    return c;
}

} // namespace uqprint

namespace {
const QString kService = QStringLiteral("org.freedesktop.portal.Desktop");
const QString kObject = QStringLiteral("/org/freedesktop/portal/desktop");
const QString kPrint = QStringLiteral("org.freedesktop.portal.Print");

// The answer's maps arrive still packed.
QVariantMap unpack(const QVariant &v)
{
    return v.canConvert<QDBusArgument>() ? qdbus_cast<QVariantMap>(v.value<QDBusArgument>()) : v.toMap();
}
} // namespace

PortalPrint::PortalPrint(QObject *parent) : QObject(parent) {}

// Listens for the answer to the next call before the call is made (the portal's own advice),
// and returns the token that names it.
QString PortalPrint::request(const char *slot)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!m_path.isEmpty())
        bus.disconnect(kService, m_path, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"), this, m_slot);
    m_slot = slot;
    const QString token = QStringLiteral("uq%1_%2").arg(QCoreApplication::applicationPid()).arg(++m_serial);
    QString sender = bus.baseService().mid(1);
    sender.replace(u'.', u'_');
    m_path = QStringLiteral("%1/request/%2/%3").arg(kObject, sender, token);
    bus.connect(kService, m_path, QStringLiteral("org.freedesktop.portal.Request"), QStringLiteral("Response"), this, slot);
    return token;
}

bool PortalPrint::start(const QString &title, Render render)
{
    if (m_busy || !render)
        return false;
    m_busy = true;
    emit busyChanged();
    m_title = title;
    m_render = std::move(render);
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kObject, kPrint, QStringLiteral("PreparePrint"));
    call << QString() << title << QVariantMap() << QVariantMap()
         << QVariantMap{{QStringLiteral("handle_token"), request(SLOT(prepared(uint, QVariantMap)))}, {QStringLiteral("modal"), true}};
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 30000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        w->deleteLater();
        if (w->isError())
            finish(QStringLiteral("This desktop has no print window (%1)").arg(w->error().message()));
    });
    return true;
}

void PortalPrint::prepared(uint code, const QVariantMap &results)
{
    if (!m_busy)
        return;
    if (code != 0) {
        finish(code == 1 ? QStringLiteral("cancelled") : QStringLiteral("The print window closed with an error"));
        return;
    }
    m_token = results.value(QStringLiteral("token")).toUInt();
    const uqprint::Choice choice = uqprint::choiceFrom(unpack(results.value(QStringLiteral("settings"))),
                                                       unpack(results.value(QStringLiteral("page-setup"))));
    // Laying out pages can take a while (a long PDF at print quality): not on the window's thread.
    QPointer<PortalPrint> self(this);
    const Render render = m_render;
    QThread *t = QThread::create([self, render, choice] {
        QString error;
        bool removeAfter = true;
        const QString pdf = render(choice, &error, &removeAfter);
        QMetaObject::invokeMethod(qApp, [self, pdf, error, removeAfter] {
            if (self)
                self->rendered(pdf, error, removeAfter);
            else if (removeAfter && !pdf.isEmpty())
                QFile::remove(pdf);
        }, Qt::QueuedConnection);
    });
    connect(t, &QThread::finished, t, &QObject::deleteLater);
    t->start();
}

void PortalPrint::rendered(const QString &pdf, const QString &error, bool removeAfter)
{
    QFile f(pdf);
    if (pdf.isEmpty() || !f.open(QIODevice::ReadOnly)) {
        finish(error.isEmpty() ? QStringLiteral("The pages couldn't be made ready") : error);
        return;
    }
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kObject, kPrint, QStringLiteral("Print"));
    call << QString() << m_title << QVariant::fromValue(QDBusUnixFileDescriptor(f.handle()))
         << QVariantMap{{QStringLiteral("handle_token"), request(SLOT(printed(uint, QVariantMap)))},
                        {QStringLiteral("token"), m_token}};
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call, 30000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, w] {
        w->deleteLater();
        if (w->isError())
            finish(w->error().message());
    });
    // The desktop has its own handle on the file now.
    f.close();
    if (removeAfter)
        QFile::remove(pdf);
}

void PortalPrint::printed(uint code, const QVariantMap &)
{
    if (m_busy)
        finish(code == 0 ? QString() : code == 1 ? QStringLiteral("cancelled") : QStringLiteral("The printer didn't take the document"));
}

void PortalPrint::finish(const QString &error)
{
    if (!m_path.isEmpty())
        QDBusConnection::sessionBus().disconnect(kService, m_path, QStringLiteral("org.freedesktop.portal.Request"),
                                                 QStringLiteral("Response"), this, m_slot);
    m_path.clear();
    m_render = nullptr;
    m_busy = false;
    emit busyChanged();
    emit done(error);
}
