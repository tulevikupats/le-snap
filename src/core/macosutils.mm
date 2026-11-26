// SPDX-License-Identifier: GPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Le Snap Contributors

#include "macosutils.h"

#import <AppKit/AppKit.h>
#import <ServiceManagement/ServiceManagement.h>

#include <QCoreApplication>
#include <QDebug>
#include <QDir>
#include <QProcess>

#include <QWidget>

namespace {

// NSMainMenuWindowLevel (24) + 2: above the menu bar, its status items and
// the Dock, but below pop-up menus so Qt menus remain visible.
constexpr NSInteger captureWindowLevel = NSMainMenuWindowLevel + 2;

// The app that was frontmost when a capture started. Strong reference under
// ARC/MRC alike: we retain it manually because this file may be built
// without ARC.
NSRunningApplication* previousApp = nil;

NSWindow* nsWindowFor(QWidget* widget)
{
    if (widget == nullptr) {
        return nil;
    }
    auto* view = reinterpret_cast<NSView*>(widget->winId());
    return view != nil ? view.window : nil;
}

} // namespace

namespace MacOSUtils {

void setDockIconVisible(bool visible)
{
    [NSApp setActivationPolicy:visible ? NSApplicationActivationPolicyRegular
                                       : NSApplicationActivationPolicyAccessory];
}

void prepareOverlayWindow(QWidget* widget)
{
    NSWindow* window = nsWindowFor(widget);
    if (window == nil) {
        return;
    }
    [window setLevel:captureWindowLevel];
    // MoveToActiveSpace: show on the current Space instead of switching.
    // FullScreenAuxiliary: allowed on top of a full-screen app's Space.
    // IgnoresCycle: keep it out of Cmd+` window cycling.
    NSWindowCollectionBehavior behavior =
      window.collectionBehavior | NSWindowCollectionBehaviorMoveToActiveSpace |
      NSWindowCollectionBehaviorFullScreenAuxiliary |
      NSWindowCollectionBehaviorIgnoresCycle;
    // MoveToActiveSpace and CanJoinAllSpaces are mutually exclusive.
    behavior &= ~NSWindowCollectionBehaviorCanJoinAllSpaces;
    [window setCollectionBehavior:behavior];
    // Qt::Tool windows become NSPanels, which hide on deactivation by
    // default. The overlay must stay up even if another app grabs focus.
    [window setHidesOnDeactivate:NO];
}

void activateForCapture()
{
    NSRunningApplication* front =
      [[NSWorkspace sharedWorkspace] frontmostApplication];
    NSRunningApplication* me = [NSRunningApplication currentApplication];
    if (front != nil && ![front isEqual:me]) {
        [previousApp release];
        previousApp = [front retain];
    }
    if (@available(macOS 14.0, *)) {
        [NSApp activate];
    } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
        [NSApp activateIgnoringOtherApps:YES];
#pragma clang diagnostic pop
    }
}

void restoreFocusAfterCapture()
{
    NSRunningApplication* app = previousApp;
    previousApp = nil;
    if (app == nil) {
        return;
    }
    // Only hand focus back if Le Snap is still the active app; if the user
    // already clicked into another app, leave it alone.
    if ([NSApp isActive] && ![app isTerminated]) {
        if (@available(macOS 14.0, *)) {
            [app activateWithOptions:0];
        } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            [app activateWithOptions:NSApplicationActivateIgnoringOtherApps];
#pragma clang diagnostic pop
        }
    }
    [app release];
}

namespace {

QString bundlePath()
{
    // .../Le Snap.app/Contents/MacOS -> .../Le Snap.app
    QDir dir(QCoreApplication::applicationDirPath());
    dir.cdUp();
    dir.cdUp();
    return dir.absolutePath();
}

bool runSystemEvents(const QString& script)
{
    QProcess process;
    process.start(QStringLiteral("osascript"),
                  { QStringLiteral("-e"), script });
    if (!process.waitForFinished() || process.exitCode() != 0) {
        qWarning() << "Unable to change login items:"
                   << process.readAllStandardError();
        return false;
    }
    return true;
}

} // namespace

bool setLaunchAtLogin(bool enabled)
{
    if (@available(macOS 13.0, *)) {
        SMAppService* service = [SMAppService mainAppService];
        NSError* error = nil;
        BOOL ok = enabled ? [service registerAndReturnError:&error]
                          : [service unregisterAndReturnError:&error];
        if (!ok) {
            qWarning() << "Unable to change login item:"
                       << QString::fromNSString(error.localizedDescription);
        }
        return ok;
    }
    QString path = bundlePath();
    path.replace(QLatin1String("\\"), QLatin1String("\\\\"))
      .replace(QLatin1String("\""), QLatin1String("\\\""));
    if (enabled) {
        return runSystemEvents(
          QStringLiteral("tell application \"System Events\" to make login "
                         "item at end with properties {path:\"%1\", "
                         "hidden:false}")
            .arg(path));
    }
    return runSystemEvents(
      QStringLiteral("tell application \"System Events\" to delete "
                     "(every login item whose path is \"%1\")")
        .arg(path));
}

bool launchAtLoginEnabled()
{
    if (@available(macOS 13.0, *)) {
        return [SMAppService mainAppService].status ==
               SMAppServiceStatusEnabled;
    }
    // Older systems: trust the stored setting.
    return true;
}

} // namespace MacOSUtils
