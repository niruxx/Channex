#include "video_stream.h"

#include <QIODevice>

#include "channex/src/native.cxx.h"

/// The stream as a device. The player reads it from its own threads, one at
/// a time.
class HttpDevice : public QIODevice {
public:
    explicit HttpDevice(rust::Box<StreamHandle> stream) : m_stream(std::move(stream)) {
        open(QIODevice::ReadOnly | QIODevice::Unbuffered);
    }
    bool isSequential() const override { return false; }
    qint64 size() const override { return m_stream->size(); }
    bool atEnd() const override { return pos() >= size(); }

protected:
    qint64 readData(char *data, qint64 max) override {
        if (max <= 0)
            return 0;
        return m_stream->read(static_cast<uint64_t>(pos()),
                              {reinterpret_cast<uint8_t *>(data), static_cast<size_t>(max)});
    }
    qint64 writeData(const char *, qint64) override { return -1; }

private:
    rust::Box<StreamHandle> m_stream;
};

VideoStream::VideoStream(QObject *parent) : QObject(parent) {
    m_poll.setInterval(100);
    connect(&m_poll, &QTimer::timeout, this, &VideoStream::poll);
}

VideoStream::~VideoStream() { stop(); }

void VideoStream::start(const QString &url, qint64 size) {
    stop();
    m_stream.emplace(open_stream(url, static_cast<uint64_t>(qMax<qint64>(size, 0))));
    m_poll.start();
}

void VideoStream::stop() {
    m_poll.stop();
    setNote({});
    // First free any read the player is stuck in: it waits for its reading
    // thread to finish before letting go of the device.
    if (m_stream)
        (*m_stream)->cancel();
    if (m_fed) {
        m_fed->stop();
        m_fed->setSource({});
    }
    m_fed = nullptr;
    if (m_device)
        m_device->deleteLater();
    m_device = nullptr;
    m_stream.reset();
    m_attached = false;
}

QString VideoStream::failure() const { return m_stream ? (*m_stream)->failure() : QString(); }

void VideoStream::poll() {
    if (!m_stream)
        return;
    const QString reason = failure();
    if (!reason.isEmpty()) {
        // Players don't always report a failed read as an error (they may
        // keep trying), so stop here.
        stop();
        Q_EMIT failed(reason);
        return;
    }
    setNote((*m_stream)->status());
    if (!m_attached && (*m_stream)->prepared()) {
        auto *player = qobject_cast<QMediaPlayer *>(m_playerObject);
        if (!player)
            return;
        m_attached = true;
        m_fed = player;
        m_device = new HttpDevice((*m_stream)->share());
        player->setSourceDevice(m_device);
        Q_EMIT ready();
    }
}

void VideoStream::setNote(const QString &note) {
    if (m_note != note) {
        m_note = note;
        Q_EMIT noteChanged();
    }
}
