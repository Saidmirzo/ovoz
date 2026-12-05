#include "desktop_channel.h"

#include <cstring>

#ifdef GDK_WINDOWING_X11
#include <X11/Xlib.h>
#include <X11/extensions/XTest.h>
#include <X11/keysym.h>
#include <gdk/gdkx.h>
#endif

static FlMethodChannel* g_channel = nullptr;
static GtkWindow* g_window = nullptr;

static bool bool_arg(FlValue* args, const char* key, bool fallback) {
  if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) return fallback;
  FlValue* v = fl_value_lookup_string(args, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_BOOL) return fallback;
  return fl_value_get_bool(v);
}

// Sends Ctrl+V to the focused window. X11 only; Wayland does not allow synthetic input.
static bool paste() {
#ifdef GDK_WINDOWING_X11
  GdkDisplay* display = gdk_display_get_default();
  if (display == nullptr || !GDK_IS_X11_DISPLAY(display)) return false;
  Display* dpy = GDK_DISPLAY_XDISPLAY(display);
  int event_base, error_base, major, minor;
  if (!XTestQueryExtension(dpy, &event_base, &error_base, &major, &minor)) return false;
  KeyCode ctrl = XKeysymToKeycode(dpy, XK_Control_L);
  KeyCode v = XKeysymToKeycode(dpy, XK_v);
  if (ctrl == 0 || v == 0) return false;
  g_usleep(60 * 1000);
  XTestFakeKeyEvent(dpy, ctrl, True, CurrentTime);
  XTestFakeKeyEvent(dpy, v, True, CurrentTime);
  XTestFakeKeyEvent(dpy, v, False, CurrentTime);
  XTestFakeKeyEvent(dpy, ctrl, False, CurrentTime);
  XFlush(dpy);
  return true;
#else
  return false;
#endif
}

static void method_call_cb(FlMethodChannel* channel, FlMethodCall* call, gpointer user_data) {
  const gchar* method = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);
  g_autoptr(FlMethodResponse) response = nullptr;

  if (strcmp(method, "captureTarget") == 0 || strcmp(method, "isTrusted") == 0) {
    // The overlay never takes keyboard focus, so the app being typed in stays focused.
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(fl_value_new_bool(TRUE)));
  } else if (strcmp(method, "caretRect") == 0) {
    // No portable caret API on Linux: Dart falls back to the mouse pointer.
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "paste") == 0) {
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(fl_value_new_bool(paste())));
  } else if (strcmp(method, "isWayland") == 0) {
    bool wayland = true;
#ifdef GDK_WINDOWING_X11
    wayland = !GDK_IS_X11_DISPLAY(gdk_display_get_default());
#endif
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(fl_value_new_bool(wayland)));
  } else if (strcmp(method, "showInactive") == 0) {
    gtk_window_set_focus_on_map(g_window, FALSE);
    gtk_widget_show(GTK_WIDGET(g_window));
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "activate") == 0) {
    gtk_window_set_accept_focus(g_window, TRUE);
    gtk_window_set_focus_on_map(g_window, TRUE);
    gtk_window_present(g_window);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "setOverlay") == 0) {
    bool on = bool_arg(args, "on", false);
    gtk_window_set_accept_focus(g_window, !on);
    gtk_window_set_focus_on_map(g_window, !on);
    gtk_window_set_keep_above(g_window, on);
    gtk_window_set_skip_taskbar_hint(g_window, on);
    gtk_window_set_skip_pager_hint(g_window, on);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (strcmp(method, "openAccessibilitySettings") == 0 || strcmp(method, "setDockIcon") == 0) {
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(call, response, nullptr);
}

void desktop_channel_register(FlView* view, GtkWindow* window) {
  g_window = window;
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  FlEngine* engine = fl_view_get_engine(view);
  g_channel = fl_method_channel_new(fl_engine_get_binary_messenger(engine), "uz.ovoz/desktop",
                                    FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(g_channel, method_call_cb, nullptr, nullptr);
}
