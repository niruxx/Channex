// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_DEV_DRIVER_H
#define CHANNEX_DEV_DRIVER_H

#include <QEvent>
#include <QObject>
#include <QVariantMap>

class QQmlApplicationEngine;
class QQuickItem;
class QQuickWindow;

/// Debug builds only: lets a script drive the real window. With
/// `CHANNEX_DEV_SCRIPT=/path/test.qml`, that component is created with
/// `app` (the main window) and `dev` (this) set. See tests/ui/.
class DevDriver : public QObject {
    Q_OBJECT

public:
    static void attach(QQmlApplicationEngine *engine);

    /// The first visible item with this objectName, anywhere in the window.
    Q_INVOKABLE QQuickItem *find(const QString &objectName) const;
    /// How many visible items have this objectName.
    Q_INVOKABLE int countOf(const QString &objectName) const;
    /// Real mouse and key events, through the window.
    Q_INVOKABLE void click(QQuickItem *item, int button = Qt::LeftButton, qreal x = -1, qreal y = -1);
    Q_INVOKABLE void hover(QQuickItem *item, qreal x = -1, qreal y = -1);
    Q_INVOKABLE void drag(QQuickItem *item, qreal dx, qreal dy);
    Q_INVOKABLE void wheel(QQuickItem *item, int delta, int modifiers = 0);
    Q_INVOKABLE void key(const QString &sequence);
    Q_INVOKABLE void type(const QString &text);
    /// Drops text on the middle of the window.
    Q_INVOKABLE void drop(const QString &text);
    Q_INVOKABLE bool grab(const QString &path) const;
    Q_INVOKABLE QString env(const QString &name) const { return qEnvironmentVariable(name.toLatin1()); }
    Q_INVOKABLE QString clipboard() const;
    Q_INVOKABLE QString readFile(const QString &path) const;
    Q_INVOKABLE void log(const QString &text) const;
    Q_INVOKABLE void finish(int code) const;

private:
    DevDriver(QQuickWindow *window, QObject *parent) : QObject(parent), m_window(window) {}
    QList<QQuickItem *> findAll(const QString &objectName) const;
    void mouse(QEvent::Type type, const QPointF &at, Qt::MouseButton button, Qt::MouseButtons held);

    QQuickWindow *m_window;
};

#endif
