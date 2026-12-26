#include "animated_media.h"

#include <QQuickWindow>
#include <QSGSimpleTextureNode>

#include "channex/src/native.cxx.h"

/// Browsers don't go faster than this either.
static constexpr int kShortestDelay = 20;

AnimatedMedia::AnimatedMedia(QQuickItem *parent) : QQuickItem(parent) {
    setFlag(ItemHasContents);
    m_timer.setSingleShot(true);
    m_timer.setTimerType(Qt::PreciseTimer);
    connect(&m_timer, &QTimer::timeout, this, &AnimatedMedia::next);
}

void AnimatedMedia::setSource(const QString &source) {
    if (m_source == source)
        return;
    m_source = source;
    m_timer.stop();
    m_reader.reset();
    m_buffer.close();
    m_bytes.clear();
    m_image = QImage();
    m_frame = 0;
    if (!source.isEmpty()) {
        const rust::Vec<uint8_t> bytes = media_bytes(source.section(QLatin1Char('/'), -1));
        m_bytes = QByteArray(reinterpret_cast<const char *>(bytes.data()), static_cast<qsizetype>(bytes.size()));
        rewind();
        next();
    } else {
        Q_EMIT frameChanged();
    }
    update();
    Q_EMIT sourceChanged();
}

void AnimatedMedia::setPlaying(bool playing) {
    if (m_playing == playing)
        return;
    m_playing = playing;
    if (playing && ready())
        m_timer.start(kShortestDelay);
    else
        m_timer.stop();
    Q_EMIT playingChanged();
}

void AnimatedMedia::rewind() {
    m_reader.reset();
    m_buffer.close();
    m_buffer.setData(m_bytes);
    m_buffer.open(QIODevice::ReadOnly);
    m_reader = std::make_unique<QImageReader>(&m_buffer, "gif");
}

void AnimatedMedia::next() {
    QImage image = m_reader->read();
    if (image.isNull() && m_frame > 0) {
        rewind();
        image = m_reader->read();
    }
    // A damaged file keeps its last good frame.
    if (image.isNull())
        return;
    m_image = image;
    m_changed = true;
    ++m_frame;
    setImplicitSize(image.width(), image.height());
    if (m_playing)
        m_timer.start(qMax(kShortestDelay, m_reader->nextImageDelay()));
    update();
    Q_EMIT frameChanged();
}

void AnimatedMedia::geometryChange(const QRectF &now, const QRectF &before) {
    QQuickItem::geometryChange(now, before);
    update();
}

QSGNode *AnimatedMedia::updatePaintNode(QSGNode *old, UpdatePaintNodeData *) {
    auto *node = static_cast<QSGSimpleTextureNode *>(old);
    if (m_image.isNull()) {
        delete node;
        return nullptr;
    }
    if (!node) {
        node = new QSGSimpleTextureNode;
        node->setOwnsTexture(true);
        node->setFiltering(QSGTexture::Linear);
        m_changed = true;
    }
    if (m_changed) {
        node->setTexture(window()->createTextureFromImage(m_image));
        m_changed = false;
    }
    node->setRect(boundingRect());
    return node;
}
