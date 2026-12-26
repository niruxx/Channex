// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_ROW_MODEL_H
#define CHANNEX_ROW_MODEL_H

#include <QAbstractListModel>
#include <QVariantMap>
#include <QtQmlIntegration/qqmlintegration.h>

/// A list of rows built in Rust (see `channex_core::view`), one role per
/// field. `sync` applies a new list as the smallest set of changes it can
/// find by comparing each row's `key`, so views keep their scroll position
/// and untouched delegates when a thread or catalog is refreshed.
class RowModel : public QAbstractListModel {
    Q_OBJECT
    QML_ELEMENT
    QML_UNCREATABLE("Provided by the backend")
    Q_PROPERTY(int count READ count NOTIFY countChanged FINAL)

public:
    explicit RowModel(QObject *parent = nullptr) : QAbstractListModel(parent) {}

    int count() const { return static_cast<int>(m_rows.size()); }
    int rowCount(const QModelIndex &parent = {}) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override { return m_roles; }

    /// The whole row at `index`, or an empty map.
    Q_INVOKABLE QVariantMap get(int index) const;
    /// The index of the row with this key, or -1.
    Q_INVOKABLE int indexOf(const QString &key) const;

    /// Replaces the rows with a JSON array of objects. `reset` drops the
    /// old rows first (they belong to something else entirely).
    void sync(const QByteArray &json, bool reset);

Q_SIGNALS:
    void countChanged();

private:
    void setRoles(const QVariantMap &row);

    QList<QVariantMap> m_rows;
    QHash<int, QByteArray> m_roles;
};

#endif
