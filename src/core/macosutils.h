// SPDX-License-Identifier: GPL-3.0-or-later
// SPDX-FileCopyrightText: 2026 Le Snap Contributors

#pragma once

#include <QtGlobal>

#if defined(Q_OS_MACOS)

class QWidget;

// Thin wrappers around the AppKit calls Le Snap needs. Implemented in
// macosutils.mm so the Objective-C stays out of the C++ sources.
namespace MacOSUtils {

// Show or hide the Dock icon (NSApplicationActivationPolicyRegular vs
// NSApplicationActivationPolicyAccessory).
void setDockIconVisible(bool visible);

// Prepare a capture overlay window before it is shown:
// - put it above the menu bar and Dock (NSFloatingWindowLevel, which is what
//   Qt::WindowStaysOnTopHint gives, sits below both);
// - make it open on the Space the user is looking at, including a full-screen
//   app's Space, instead of making macOS switch Spaces to show it;
// - keep it visible when the app is not active, so it never hides itself.
void prepareOverlayWindow(QWidget* widget);

// Remember the app that is frontmost right now and make Le Snap the active
// app, so the first click on the overlay starts a selection instead of being
// swallowed to activate the window.
void activateForCapture();

// Give focus back to the app that was frontmost before activateForCapture().
// Without this, macOS activates Le Snap's next window (for example an open
// Configuration window on another Space) and switches Spaces to show it.
void restoreFocusAfterCapture();

// Launch Le Snap at login. Uses SMAppService on macOS 13+, which works for
// the app wherever it is installed; older systems fall back to a System
// Events login item pointing at the running bundle.
bool setLaunchAtLogin(bool enabled);
bool launchAtLoginEnabled();

} // namespace MacOSUtils

#endif
