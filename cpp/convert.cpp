#include "convert.h"

#include <QJSValue>
#include <QJsonArray>
#include <QJsonDocument>
#include <QStandardPaths>

// JSON documents have an array or object at the top; wrapping lets plain
// values through too.
QVariant variantFromJson(const QString &json) {
    const QByteArray wrapped = '[' + json.toUtf8() + ']';
    return QJsonDocument::fromJson(wrapped).array().at(0).toVariant();
}

QString jsonFromVariant(const QVariant &value) {
    const QVariant plain =
        value.metaType() == QMetaType::fromType<QJSValue>() ? value.value<QJSValue>().toVariant() : value;
    const QJsonArray wrapped{QJsonValue::fromVariant(plain)};
    const QByteArray json = QJsonDocument(wrapped).toJson(QJsonDocument::Compact);
    return QString::fromUtf8(json.sliced(1, json.size() - 2));
}

RowModel *newRowModel() {
    auto *model = new RowModel;
    // The backend object that made it lives as long as the app or its view.
    QJSEngine::setObjectOwnership(model, QJSEngine::CppOwnership);
    return model;
}

void deleteRowModel(RowModel *model) { model->deleteLater(); }

void syncRows(RowModel &model, const QString &json, bool reset) { model.sync(json.toUtf8(), reset); }

QString standardPath(int location) {
    return QStandardPaths::writableLocation(static_cast<QStandardPaths::StandardLocation>(location));
}
