// A guard rather than `#pragma once`: the build also reads copies of these.
#ifndef CHANNEX_APP_H
#define CHANNEX_APP_H

#include <QString>

/// Creates the application and runs it until its window closes. `url` is a
/// thread address to open, or empty.
int runApp(const QString &version, const QString &url);

#endif
