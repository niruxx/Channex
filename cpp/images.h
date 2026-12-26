// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_IMAGES_H
#define CHANNEX_IMAGES_H

#include <QImage>
#include <QQuickAsyncImageProvider>
#include <QQuickImageProvider>
#include <memory>

#include "rust/cxx.h"

/// How a small image is prepared, all off the UI thread: decoded no larger
/// than needed, cropped or fitted, blurred, and with its corners rounded.
struct ImageSpec {
    int width = 0;
    int height = 0;
    int radius = 0;
    bool crop = true;
    bool blur = false;
};

QImage prepareImage(const QByteArray &bytes, const ImageSpec &spec);

class RemoteImageResponse;

/// Where Rust puts a finished download. Delivers exactly once: dropping it
/// without a result counts as a failure.
class ImageSink {
public:
    explicit ImageSink(RemoteImageResponse *response) : m_response(response) {}
    ~ImageSink();
    void deliver(rust::Slice<const uint8_t> bytes);

private:
    RemoteImageResponse *m_response;
};

/// `image://remote/<w>x<h>,<radius>,<crop|fit>[,blur]/<base64url address>`:
/// thumbnails and icons, through the app's HTTP client and disk cache.
class RemoteImageProvider : public QQuickAsyncImageProvider {
public:
    QQuickImageResponse *requestImageResponse(const QString &id, const QSize &requestedSize) override;
};

/// `image://media/<id>`: a full-size image that a MediaLoader downloaded,
/// held in memory only.
class MediaImageProvider : public QQuickImageProvider {
public:
    MediaImageProvider() : QQuickImageProvider(Image, ForceAsynchronousImageLoading) {}
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};

/// `image://icon/<name>/<rrggbb[aa]>/<size in pixels>`: the app's own line
/// icons, drawn in any color at the exact size they are shown.
class IconProvider : public QQuickImageProvider {
public:
    IconProvider() : QQuickImageProvider(Image) {}
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};

#endif
