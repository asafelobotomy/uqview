#pragma once
// What PdfDocument and its PdfPage items share across threads: the file, its password and a few
// poppler documents for the render threads (a poppler document must only be used by one thread
// at a time, so each render takes a free one).
#include <QByteArray>
#include <QImage>
#include <QMutex>
#include <QSize>
#include <QString>
#include <QThreadPool>

#include <atomic>
#include <memory>

#include <poppler-qt6.h>

namespace uqview {

constexpr int kRenderThreads = 3;

struct PdfShared {
    PdfShared(const QString &p, const QByteArray &pw)
        : path(p)
        , password(pw)
    {
    }

    QString path;
    QByteArray password; // guarded by `meta`
    QMutex meta;
    std::atomic<int> revision{0};

    struct Slot {
        QMutex lock;
        std::unique_ptr<Poppler::Document> doc;
        int revision = -1;
    };
    Slot docs[kRenderThreads];

    QByteArray currentPassword()
    {
        QMutexLocker l(&meta);
        return password;
    }
    void setPassword(const QByteArray &pw)
    {
        QMutexLocker l(&meta);
        password = pw;
    }
    // Render page `page` at `size` device pixels (the page's own shape). Null when it can't.
    QImage render(int page, QSize size);
};

// Opened, unlocked (when the password fits) and set up for smooth text and lines.
std::unique_ptr<Poppler::Document> openPdf(const QString &path, const QByteArray &password);

// The render threads, shared by every open PDF.
QThreadPool *renderPool();

} // namespace uqview
