// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_ANIMATED_MEDIA_H
#define CHANNEX_ANIMATED_MEDIA_H

#include <QBuffer>
#include <QImage>
#include <QImageReader>
#include <QQuickItem>
#include <QTimer>
#include <QtQmlIntegration/qqmlintegration.h>
#include <memory>

/// Plays a GIF that a MediaLoader holds, over and over, decoding one frame
/// at a time. (Qt's AnimatedImage can only repeat what it reads from the
/// network by keeping every decoded frame.)
class AnimatedMedia : public QQuickItem {
    Q_OBJECT
    QML_ELEMENT
    /// An `image://media/<id>` address.
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged FINAL)
    Q_PROPERTY(bool playing READ playing WRITE setPlaying NOTIFY playingChanged FINAL)
    Q_PROPERTY(bool ready READ ready NOTIFY frameChanged FINAL)
    Q_PROPERTY(bool failed READ failed NOTIFY sourceChanged FINAL)
    /// Frames shown so far.
    Q_PROPERTY(int frame READ frame NOTIFY frameChanged FINAL)

public:
    explicit AnimatedMedia(QQuickItem *parent = nullptr);

    QString source() const { return m_source; }
    void setSource(const QString &source);
    bool playing() const { return m_playing; }
    void setPlaying(bool playing);
    bool ready() const { return !m_image.isNull(); }
    bool failed() const { return !m_source.isEmpty() && m_image.isNull(); }
    int frame() const { return m_frame; }

Q_SIGNALS:
    void sourceChanged();
    void playingChanged();
    void frameChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &now, const QRectF &before) override;

private:
    void next();
    void rewind();

    QString m_source;
    bool m_playing = true;
    QByteArray m_bytes;
    QBuffer m_buffer;
    std::unique_ptr<QImageReader> m_reader;
    QImage m_image;
    QTimer m_timer;
    int m_frame = 0;
    bool m_changed = false;
};

#endif
