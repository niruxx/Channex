#ifdef CHANNEX_DEV

#include "dev_driver.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDropEvent>
#include <QElapsedTimer>
#include <QFile>
#include <QGuiApplication>
#include <QKeyEvent>
#include <QKeySequence>
#include <QMimeData>
#include <QMouseEvent>
#include <QQmlApplicationEngine>
#include <QQmlComponent>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTimer>
#include <QWheelEvent>

void DevDriver::attach(QQmlApplicationEngine *engine) {
    // Report any time the UI thread was blocked.
    if (qEnvironmentVariableIsSet("CHANNEX_DEV_WATCHDOG")) {
        auto *timer = new QTimer(engine);
        auto *last = new QElapsedTimer;
        last->start();
        connect(timer, &QTimer::timeout, engine, [last] {
            if (const qint64 gap = last->restart(); gap > 250)
                fprintf(stderr, "WATCHDOG: UI blocked for %lld ms\n", static_cast<long long>(gap));
        });
        timer->start(20);
    }
    const QString script = qEnvironmentVariable("CHANNEX_DEV_SCRIPT");
    auto *window = qobject_cast<QQuickWindow *>(engine->rootObjects().value(0));
    if (script.isEmpty() || !window)
        return;
    // Shortcuts only work in the focused window, and there may be no window
    // manager here to focus it.
    QTimer::singleShot(200, window, [window] { window->requestActivate(); });
    auto *driver = new DevDriver(window, engine);
    QQmlEngine::setObjectOwnership(driver, QQmlEngine::CppOwnership);
    auto *component = new QQmlComponent(engine, QUrl::fromLocalFile(script), engine);
    QObject *object = component->createWithInitialProperties(
        {{QStringLiteral("app"), QVariant::fromValue(window)}, {QStringLiteral("dev"), QVariant::fromValue(driver)}});
    if (!object) {
        fprintf(stderr, "%s\n", qPrintable(component->errorString()));
        QTimer::singleShot(0, [] { std::_Exit(2); });
    }
}

static void collect(QQuickItem *item, const QString &name, QList<QQuickItem *> &out) {
    if (!item->isVisible())
        return;
    if (item->objectName() == name)
        out.append(item);
    for (QQuickItem *child : item->childItems())
        collect(child, name, out);
}

QList<QQuickItem *> DevDriver::findAll(const QString &objectName) const {
    QList<QQuickItem *> out;
    collect(m_window->contentItem()->parentItem() ? m_window->contentItem()->parentItem() : m_window->contentItem(),
            objectName, out);
    return out;
}

QQuickItem *DevDriver::find(const QString &objectName) const { return findAll(objectName).value(0); }
int DevDriver::countOf(const QString &objectName) const { return static_cast<int>(findAll(objectName).size()); }

static QPointF spot(QQuickItem *item, qreal x, qreal y) {
    return item->mapToScene({x < 0 ? item->width() / 2 : x, y < 0 ? item->height() / 2 : y});
}

void DevDriver::mouse(QEvent::Type type, const QPointF &at, Qt::MouseButton button, Qt::MouseButtons held) {
    QMouseEvent event(type, at, m_window->mapToGlobal(at), button, held, Qt::NoModifier);
    static ulong time = 1000;
    event.setTimestamp(time += 20);
    QCoreApplication::sendEvent(m_window, &event);
}

void DevDriver::click(QQuickItem *item, int button, qreal x, qreal y) {
    if (!item)
        return;
    const auto which = static_cast<Qt::MouseButton>(button);
    const QPointF at = spot(item, x, y);
    mouse(QEvent::MouseMove, at, Qt::NoButton, Qt::NoButton);
    mouse(QEvent::MouseButtonPress, at, which, which);
    mouse(QEvent::MouseButtonRelease, at, which, Qt::NoButton);
}

void DevDriver::hover(QQuickItem *item, qreal x, qreal y) {
    if (item)
        mouse(QEvent::MouseMove, spot(item, x, y), Qt::NoButton, Qt::NoButton);
}

void DevDriver::drag(QQuickItem *item, qreal dx, qreal dy) {
    if (!item)
        return;
    const QPointF from = spot(item, -1, -1);
    mouse(QEvent::MouseButtonPress, from, Qt::LeftButton, Qt::LeftButton);
    for (int i = 1; i <= 10; ++i)
        mouse(QEvent::MouseMove, from + QPointF(dx, dy) * i / 10, Qt::NoButton, Qt::LeftButton);
    mouse(QEvent::MouseButtonRelease, from + QPointF(dx, dy), Qt::LeftButton, Qt::NoButton);
}

void DevDriver::wheel(QQuickItem *item, int delta, int modifiers) {
    if (!item)
        return;
    const QPointF at = spot(item, -1, -1);
    QWheelEvent event(at, m_window->mapToGlobal(at), {}, {0, delta}, Qt::NoButton,
                      static_cast<Qt::KeyboardModifiers>(modifiers), Qt::NoScrollPhase, false);
    QCoreApplication::sendEvent(m_window, &event);
}

void DevDriver::drop(const QString &text) {
    QMimeData data;
    data.setText(text);
    const QPointF at(m_window->width() / 2.0, m_window->height() / 2.0);
    QDragEnterEvent enter(at, Qt::CopyAction, &data, Qt::LeftButton, Qt::NoModifier);
    QCoreApplication::sendEvent(m_window, &enter);
    QDropEvent event(at, Qt::CopyAction, &data, Qt::LeftButton, Qt::NoModifier);
    QCoreApplication::sendEvent(m_window, &event);
}

// Exported by QtGui for its own test library.
Q_GUI_EXPORT bool qt_sendShortcutOverrideEvent(QObject *o, ulong timestamp, int k, Qt::KeyboardModifiers mods,
                                               const QString &text = QString(), bool autorep = false,
                                               ushort count = 1);

static void sendKey(QObject *target, int key, Qt::KeyboardModifiers modifiers, const QString &text) {
    // Shortcuts are matched first, as the platform does it.
    static ulong time = 1000;
    if (qt_sendShortcutOverrideEvent(target, ++time, key, modifiers, text))
        return;
    QKeyEvent press(QEvent::KeyPress, key, modifiers, text);
    QCoreApplication::sendEvent(target, &press);
    QKeyEvent release(QEvent::KeyRelease, key, modifiers, text);
    QCoreApplication::sendEvent(target, &release);
}

void DevDriver::key(const QString &sequence) {
    const QKeyCombination combination = QKeySequence(sequence)[0];
    sendKey(m_window, combination.key(), combination.keyboardModifiers(), {});
}

void DevDriver::type(const QString &text) {
    for (const QChar c : text)
        sendKey(m_window, c.toUpper().unicode(), Qt::NoModifier, c);
}

bool DevDriver::grab(const QString &path) const { return m_window->grabWindow().save(path); }
QString DevDriver::clipboard() const { return QGuiApplication::clipboard()->text(); }

QString DevDriver::readFile(const QString &path) const {
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QString::fromUtf8(file.readAll()) : QString();
}

void DevDriver::log(const QString &text) const { fprintf(stderr, "%s\n", qPrintable(text)); }
void DevDriver::finish(int code) const { QCoreApplication::exit(code); }

#endif
