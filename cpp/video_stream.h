// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_VIDEO_STREAM_H
#define CHANNEX_VIDEO_STREAM_H

#include <QMediaPlayer>
#include <QPointer>
#include <QTimer>
#include <QtQmlIntegration/qqmlintegration.h>
#include <optional>

#include "rust/cxx.h"

struct StreamHandle;
class HttpDevice;

/// Feeds a QML `MediaPlayer` from the app's own HTTP client (see
/// `channex_core::engine::stream`), and says why when the site holds the
/// video up or refuses it.
class VideoStream : public QObject {
    Q_OBJECT
    QML_ELEMENT
    /// The MediaPlayer to feed.
    Q_PROPERTY(QObject *player MEMBER m_playerObject NOTIFY playerChanged FINAL)
    /// What the stream is waiting on, empty when it isn't held up.
    Q_PROPERTY(QString note READ note NOTIFY noteChanged FINAL)

public:
    explicit VideoStream(QObject *parent = nullptr);
    ~VideoStream() override;

    QString note() const { return m_note; }

    /// Starts loading; the player gets the stream once the site answers.
    Q_INVOKABLE void start(const QString &url, qint64 size);
    Q_INVOKABLE void stop();
    /// The stream's own reason for failing, if it has one. Players only
    /// report that some read failed.
    Q_INVOKABLE QString failure() const;

Q_SIGNALS:
    void playerChanged();
    void noteChanged();
    /// The player has its source and can play.
    void ready();
    void failed(const QString &reason);

private:
    void poll();
    void setNote(const QString &note);

    QObject *m_playerObject = nullptr;
    QPointer<QMediaPlayer> m_fed;
    QPointer<HttpDevice> m_device;
    std::optional<rust::Box<StreamHandle>> m_stream;
    QTimer m_poll;
    QString m_note;
    bool m_attached = false;
};

#endif
