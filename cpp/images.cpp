#include "images.h"

#include <QBuffer>
#include <QFile>
#include <QImageReader>
#include <QPainter>
#include <QPainterPath>
#include <QSvgRenderer>

#include "channex/src/native.cxx.h"

static QImage roundCorners(const QImage &image, int radius) {
    QImage out(image.size(), QImage::Format_ARGB32_Premultiplied);
    out.fill(Qt::transparent);
    QPainter painter(&out);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setPen(Qt::NoPen);
    painter.setBrush(image);
    painter.drawRoundedRect(QRectF(out.rect()), radius, radius);
    return out;
}

QImage prepareImage(const QByteArray &bytes, const ImageSpec &spec) {
    QBuffer buffer;
    buffer.setData(bytes);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer);
    reader.setAutoTransform(true);
    const QSize target(spec.width, spec.height);
    const auto aspect = spec.crop ? Qt::KeepAspectRatioByExpanding : Qt::KeepAspectRatio;
    if (!target.isEmpty()) {
        const QSize natural = reader.size();
        // Rotated images report their size before the rotation.
        const bool plain = reader.transformation() == QImageIOHandler::TransformationNone;
        const QSize scaled = natural.scaled(target, aspect);
        if (plain && natural.isValid() && scaled.width() < natural.width())
            reader.setScaledSize(scaled);
    }
    QImage image = reader.read();
    if (image.isNull() || target.isEmpty())
        return image;
    image = image.scaled(target, aspect, Qt::SmoothTransformation);
    if (spec.crop) {
        const QPoint corner((image.width() - target.width()) / 2, (image.height() - target.height()) / 2);
        image = image.copy(QRect(corner, target));
    }
    if (spec.blur) {
        // Shrinking to a few pixels destroys the detail for good; growing
        // back in steps keeps it soft instead of blocky.
        const QSize full = image.size();
        image = image.scaled(full.scaled(9, 9, Qt::KeepAspectRatio).expandedTo({1, 1}),
                             Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        for (int size = 27; size < full.width(); size *= 3)
            image = image.scaled(full.scaled(size, size, Qt::KeepAspectRatio), Qt::IgnoreAspectRatio,
                                 Qt::SmoothTransformation);
        image = image.scaled(full, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
    }
    return spec.radius > 0 ? roundCorners(image, spec.radius) : image;
}

/// Qt keeps a response alive until it has emitted `finished`, even when
/// it's cancelled, so the sink's pointer stays valid until then.
class RemoteImageResponse : public QQuickImageResponse {
public:
    RemoteImageResponse(const ImageSpec &spec, const QString &url)
        : m_spec(spec), m_request(request_image(url, std::make_unique<ImageSink>(this))) {}

    QQuickTextureFactory *textureFactory() const override {
        return QQuickTextureFactory::textureFactoryForImage(m_image);
    }
    QString errorString() const override { return m_error; }
    void cancel() override { m_request->cancel(); }

    void complete(const QByteArray &bytes) {
        m_image = prepareImage(bytes, m_spec);
        if (m_image.isNull())
            m_error = bytes.isEmpty() ? QStringLiteral("couldn't be fetched") : QStringLiteral("not an image");
        Q_EMIT finished();
    }

private:
    ImageSpec m_spec;
    QImage m_image;
    QString m_error;
    rust::Box<ImageRequest> m_request;
};

ImageSink::~ImageSink() {
    if (m_response)
        m_response->complete({});
}

void ImageSink::deliver(rust::Slice<const uint8_t> bytes) {
    // Nothing touches the response after this: it may already be gone.
    RemoteImageResponse *response = std::exchange(m_response, nullptr);
    if (response) {
        response->complete(QByteArray::fromRawData(reinterpret_cast<const char *>(bytes.data()),
                                                   static_cast<qsizetype>(bytes.size())));
    }
}

QQuickImageResponse *RemoteImageProvider::requestImageResponse(const QString &id, const QSize &) {
    const QStringList options = id.section(QLatin1Char('/'), 0, 0).split(QLatin1Char(','));
    const QByteArray url = QByteArray::fromBase64(id.section(QLatin1Char('/'), 1).toLatin1(),
                                                  QByteArray::Base64UrlEncoding);
    const QStringList size = options.value(0).split(QLatin1Char('x'));
    ImageSpec spec;
    spec.width = qBound(0, size.value(0).toInt(), 4096);
    spec.height = qBound(0, size.value(1).toInt(), 4096);
    spec.radius = options.value(1).toInt();
    spec.crop = options.value(2) != QLatin1String("fit");
    spec.blur = options.contains(QLatin1String("blur"));
    return new RemoteImageResponse(spec, QString::fromUtf8(url));
}

QImage MediaImageProvider::requestImage(const QString &id, QSize *size, const QSize &) {
    const rust::Vec<uint8_t> bytes = media_bytes(id);
    ImageSpec natural;
    const QImage image = prepareImage(
        QByteArray::fromRawData(reinterpret_cast<const char *>(bytes.data()), static_cast<qsizetype>(bytes.size())),
        natural);
    if (size)
        *size = image.size();
    return image;
}

QImage IconProvider::requestImage(const QString &id, QSize *size, const QSize &) {
    const QStringList parts = id.split(QLatin1Char('/'));
    const int pixels = qBound(1, parts.value(2).toInt(), 1024);
    QFile file(QStringLiteral(":/icons/%1.svg").arg(parts.value(0)));
    QImage image(pixels, pixels, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    if (size)
        *size = image.size();
    if (!file.open(QIODevice::ReadOnly)) {
        qWarning("No icon called %s", qPrintable(parts.value(0)));
        return image;
    }
    const QString hex = parts.value(1);
    QByteArray svg = file.readAll();
    svg.replace("currentColor", '#' + hex.left(6).toLatin1());
    QSvgRenderer renderer(svg);
    QPainter painter(&image);
    if (hex.size() == 8)
        painter.setOpacity(hex.right(2).toInt(nullptr, 16) / 255.0);
    renderer.render(&painter);
    return image;
}
