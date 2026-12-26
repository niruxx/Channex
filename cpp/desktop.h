// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_DESKTOP_H
#define CHANNEX_DESKTOP_H

#include <QObject>
#include <QQmlEngine>
#include <QVariantMap>
#include <QtQmlIntegration/qqmlintegration.h>

/// What Channex asks of the desktop it runs on. Everything here uses
/// freedesktop.org interfaces, so it works the same on Plasma, GNOME and
/// standalone compositors, and quietly does without what's missing.
class Desktop : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    /// The desktop asks for less animation.
    Q_PROPERTY(bool reduceMotion READ reduceMotion NOTIFY reduceMotionChanged FINAL)

public:
    static Desktop *instance();
    static Desktop *create(QQmlEngine *, QJSEngine *);

    bool reduceMotion() const { return m_reduceMotion; }

    /// Opens a web or mail address in the user's browser. Any other scheme
    /// is refused: addresses come from posts.
    Q_INVOKABLE bool openUrl(const QString &url);
    Q_INVOKABLE bool openFolder(const QString &path);
    Q_INVOKABLE void copy(const QString &text);
    Q_INVOKABLE void notify(const QString &title, const QString &body);
    /// An address in base64url, to put inside an `image://remote` one.
    Q_INVOKABLE QString encoded(const QString &url) const {
        return QString::fromLatin1(url.toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
    }
    Q_INVOKABLE QString pathFromUrl(const QUrl &url) const { return url.toLocalFile(); }

    /// Hands over to an instance that's already running. False if this is
    /// the first.
    static bool activateRunningInstance(const QStringList &urls);
    void listenForInstances();

Q_SIGNALS:
    void reduceMotionChanged();
    /// Channex was started again, perhaps with a thread address.
    void activated(const QString &url);

private:
    // Private so that QML goes through create(): given a public constructor it
    // would make a second object, which no other launch talks to.
    explicit Desktop(QObject *parent);
    void setReduceMotion(bool reduce);
    void readPortalMotion();

    bool m_reduceMotion = false;
};

/// The `org.freedesktop.Application` interface other launches call.
class ApplicationService : public QObject {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Application")

public:
    explicit ApplicationService(Desktop *desktop) : QObject(desktop), m_desktop(desktop) {}

public Q_SLOTS:
    void Activate(const QVariantMap &platformData);
    void Open(const QStringList &uris, const QVariantMap &platformData);
    void ActivateAction(const QString &, const QVariantList &, const QVariantMap &platformData) {
        Activate(platformData);
    }

private:
    Desktop *m_desktop;
};

#endif
