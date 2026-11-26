// SPDX-License-Identifier: GPL-3.0-or-later
// SPDX-FileCopyrightText: 2017-2019 Alejandro Sirgo Rica & Contributors

#include "globalvalues.h"

#include <QApplication>
#include <QFontMetrics>
#if defined(Q_OS_MACOS)
#include <QOperatingSystemVersion>
#endif

int GlobalValues::buttonBaseSize()
{
    return QFontMetrics(qApp->font()).lineSpacing() * 2.2;
}

QString GlobalValues::versionInfo()
{
    return QStringLiteral("Le Snap " APP_VERSION " (" FLAMESHOT_GIT_HASH ")"
                          "\nCompiled with Qt " QT_VERSION_STR);
}

QString GlobalValues::iconPath()
{
#if USE_MONOCHROME_ICON
    return QString(":img/app/flameshot.monochrome.svg");
#else
    return { ":img/app/lesnap-icon.png" };
#endif
}

QString GlobalValues::iconPathPNG()
{
#if USE_MONOCHROME_ICON
    return QString(":img/app/flameshot.monochrome.png");
#else
    return { ":img/app/lesnap-icon.png" };
#endif
}

QString GlobalValues::trayIconPath()
{
#if defined(Q_OS_MACOS)
    // Menu bar template image (black + alpha); TrayIcon marks it as a mask so
    // macOS tints it for light/dark menu bars. QIcon picks up the @2x file.
    return { ":img/app/lesnap-tray.png" };
#elif USE_MONOCHROME_ICON
    return { ":img/app/flameshot.monochrome.png" };
#else
    return { ":img/app/flameshot.png" };
#endif
}
