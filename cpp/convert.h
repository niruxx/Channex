// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_CONVERT_H
#define CHANNEX_CONVERT_H

#include <QJSEngine>
#include <QString>
#include <QVariant>

#include "row_model.h"

// Small conversions and constructors for the Rust side.

QVariant variantFromJson(const QString &json);
QString jsonFromVariant(const QVariant &value);
RowModel *newRowModel();
void syncRows(RowModel &model, const QString &json, bool reset);
void deleteRowModel(RowModel *model);
QString standardPath(int location);

#endif
