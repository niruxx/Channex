#include "row_model.h"

#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSet>

static QString keyOf(const QVariantMap &row) { return row.value(QStringLiteral("key")).toString(); }

int RowModel::rowCount(const QModelIndex &parent) const { return parent.isValid() ? 0 : count(); }

QVariant RowModel::data(const QModelIndex &index, int role) const {
    if (!checkIndex(index, CheckIndexOption::IndexIsValid))
        return {};
    return m_rows.at(index.row()).value(QString::fromLatin1(m_roles.value(role)));
}

QVariantMap RowModel::get(int index) const { return m_rows.value(index); }

int RowModel::indexOf(const QString &key) const {
    for (int i = 0; i < count(); ++i) {
        if (keyOf(m_rows.at(i)) == key)
            return i;
    }
    return -1;
}

void RowModel::setRoles(const QVariantMap &row) {
    int role = Qt::UserRole + 1;
    for (auto it = row.keyBegin(); it != row.keyEnd(); ++it)
        m_roles.insert(role++, it->toLatin1());
}

void RowModel::sync(const QByteArray &json, bool reset) {
    QList<QVariantMap> next;
    const QJsonArray array = QJsonDocument::fromJson(json).array();
    next.reserve(array.size());
    for (const QJsonValue &value : array)
        next.append(value.toObject().toVariantMap());

    const int before = count();
    // Views read the roles once, when the model is reset.
    const bool firstRows = m_roles.isEmpty() && !next.isEmpty();
    if (reset || firstRows) {
        beginResetModel();
        if (firstRows)
            setRoles(next.first());
        m_rows = next;
        endResetModel();
        if (count() != before)
            Q_EMIT countChanged();
        return;
    }

    QSet<QString> kept;
    for (const QVariantMap &row : std::as_const(next))
        kept.insert(keyOf(row));
    for (int i = count() - 1; i >= 0; --i) {
        if (!kept.contains(keyOf(m_rows.at(i)))) {
            beginRemoveRows({}, i, i);
            m_rows.removeAt(i);
            endRemoveRows();
        }
    }

    // Keys still in the old list, so that new rows needn't be searched for.
    QSet<QString> present;
    for (const QVariantMap &row : std::as_const(m_rows))
        present.insert(keyOf(row));

    for (int i = 0; i < next.size(); ++i) {
        const QString key = keyOf(next.at(i));
        if (i >= count()) {
            // Everything from here on is new: new posts, usually.
            beginInsertRows({}, i, static_cast<int>(next.size()) - 1);
            m_rows.append(next.mid(i));
            endInsertRows();
            break;
        }
        if (keyOf(m_rows.at(i)) != key) {
            int from = -1;
            for (int j = i + 1; present.contains(key) && j < count(); ++j) {
                if (keyOf(m_rows.at(j)) == key) {
                    from = j;
                    break;
                }
            }
            if (from < 0) {
                beginInsertRows({}, i, i);
                m_rows.insert(i, next.at(i));
                endInsertRows();
                continue;
            }
            beginMoveRows({}, from, from, {}, i);
            m_rows.move(from, i);
            endMoveRows();
        }
        if (m_rows.at(i) != next.at(i)) {
            m_rows[i] = next.at(i);
            const QModelIndex changed = index(i);
            Q_EMIT dataChanged(changed, changed);
        }
    }
    // Only possible if keys repeat, which sites shouldn't do.
    if (count() > next.size()) {
        beginRemoveRows({}, static_cast<int>(next.size()), count() - 1);
        m_rows.resize(next.size());
        endRemoveRows();
    }
    if (count() != before)
        Q_EMIT countChanged();
}
