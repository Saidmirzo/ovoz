#ifndef RUNNER_DESKTOP_CHANNEL_H_
#define RUNNER_DESKTOP_CHANNEL_H_

#include <flutter_linux/flutter_linux.h>
#include <gtk/gtk.h>

// Native helpers for the desktop overlay (channel "uz.ovoz/desktop").
void desktop_channel_register(FlView* view, GtkWindow* window);

#endif  // RUNNER_DESKTOP_CHANNEL_H_
