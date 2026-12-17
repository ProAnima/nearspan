#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include <algorithm>
#include <string>
#include <vector>

#include "flutter/generated_plugin_registrant.h"
#include "tray.h"

namespace {

// A link longer than this is not a link the app takes (the Windows
// runner's kMaxLinkBytes).
constexpr size_t kMaxLinkBytes = 8192;
// Started hidden but no panel shows the tray icon after this long: the
// window comes up, so the app is never invisible.
constexpr guint kRevealAfterMs = 15000;
// The panel that showed the icon went away (it crashed, the AppIndicator
// extension was turned off) while the window was in the tray: the window
// comes up unless the panel is back within this.
constexpr guint kRevealWithoutPanelMs = 5000;
// The smallest window, in logical pixels (the Windows runner's).
constexpr int kMinWindowWidth = 400;
constexpr int kMinWindowHeight = 560;
// The window the app opens with, made smaller to fit the screen.
constexpr int kWindowWidth = 1280;
constexpr int kWindowHeight = 840;

bool IsNearspanLink(const std::string& text) {
  static const char kScheme[] = "nearspan:";
  const size_t n = sizeof(kScheme) - 1;
  if (text.size() <= n || text.size() > kMaxLinkBytes) return false;
  return g_ascii_strncasecmp(text.c_str(), kScheme, n) == 0;
}

std::string StringField(FlValue* map, const char* key) {
  FlValue* v = fl_value_lookup_string(map, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_STRING) return std::string();
  return fl_value_get_string(v);
}

bool BoolField(FlValue* map, const char* key, bool fallback) {
  FlValue* v = fl_value_lookup_string(map, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_BOOL) return fallback;
  return fl_value_get_bool(v);
}

int IntField(FlValue* map, const char* key) {
  FlValue* v = fl_value_lookup_string(map, key);
  if (v == nullptr || fl_value_get_type(v) != FL_VALUE_TYPE_INT) return 0;
  return static_cast<int>(fl_value_get_int(v));
}

}  // namespace

// The app is single-instance (GApplication over D-Bus, as the Windows
// runner's mutex): a second start hands its arguments to the first one and
// ends. A nearspan: link among them goes to the app; otherwise the window
// comes forward. Closing the window keeps the app in the tray while a panel
// shows the icon; without one it ends the app (the service keeps running).
struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* window;
  FlView* view;
  FlMethodChannel* tray_channel;
  FlMethodChannel* links_channel;
  Tray* tray;
  std::string* pending_link;
  bool links_ready;
  bool start_hidden;
  bool reported_visible;
  bool iconified;
  // The window is gone (closed without a tray: the app is ending); later
  // starts handed over meanwhile are ignored.
  bool closing;
  guint reveal_timer;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static void report_visible(MyApplication* self) {
  if (self->window == nullptr || self->tray_channel == nullptr) return;
  const bool visible = gtk_widget_get_visible(GTK_WIDGET(self->window)) && !self->iconified;
  if (visible == self->reported_visible) return;
  self->reported_visible = visible;
  fl_method_channel_invoke_method(self->tray_channel, "visible", fl_value_new_bool(visible), nullptr, nullptr,
                                  nullptr);
}

static void restore_window(MyApplication* self) {
  if (self->window == nullptr) return;
  if (self->reveal_timer != 0) {
    g_source_remove(self->reveal_timer);
    self->reveal_timer = 0;
  }
  gtk_widget_show(GTK_WIDGET(self->window));
  gtk_window_present(self->window);
  report_visible(self);
}

static void open_link(MyApplication* self, const std::string& link) {
  if (!IsNearspanLink(link)) return;
  if (self->links_ready && self->links_channel != nullptr) {
    fl_method_channel_invoke_method(self->links_channel, "link", fl_value_new_string(link.c_str()), nullptr, nullptr,
                                    nullptr);
  } else {
    *self->pending_link = link;
  }
  restore_window(self);
}

static gboolean reveal_cb(gpointer user_data) {
  auto* self = MY_APPLICATION(user_data);
  self->reveal_timer = 0;
  if (self->tray == nullptr || !self->tray->connected()) restore_window(self);
  return G_SOURCE_REMOVE;
}

static void update_tray(MyApplication* self, FlValue* args) {
  std::vector<TrayItem> items;
  FlValue* list = fl_value_lookup_string(args, "items");
  if (list != nullptr && fl_value_get_type(list) == FL_VALUE_TYPE_LIST) {
    for (size_t i = 0; i < fl_value_get_length(list); i++) {
      FlValue* m = fl_value_get_list_value(list, i);
      if (fl_value_get_type(m) != FL_VALUE_TYPE_MAP) continue;
      TrayItem item;
      item.id = IntField(m, "id");
      item.label = StringField(m, "label");
      item.enabled = BoolField(m, "enabled", true);
      item.separator = BoolField(m, "separator", false);
      item.bold = BoolField(m, "bold", false);
      items.push_back(std::move(item));
    }
  }
  if (self->tray == nullptr) {
    self->tray = new Tray(
        [self](int id) {
          if (self->tray_channel != nullptr) {
            fl_method_channel_invoke_method(self->tray_channel, "menu", fl_value_new_int(id), nullptr, nullptr,
                                            nullptr);
          }
        },
        [self](bool connected) {
          if (connected) {
            // Started hidden and a panel shows the icon: no need to reveal.
            if (self->reveal_timer != 0) {
              g_source_remove(self->reveal_timer);
              self->reveal_timer = 0;
            }
            return;
          }
          // The panel went away with the window in the tray: nothing would
          // show the app, so the window comes up unless the panel returns.
          if (self->window != nullptr && !gtk_widget_get_visible(GTK_WIDGET(self->window)) &&
              self->reveal_timer == 0) {
            self->reveal_timer = g_timeout_add(kRevealWithoutPanelMs, reveal_cb, self);
          }
        });
  }
  // The overlay label says the state in words: what a screen reader reads
  // for the icon.
  self->tray->Update(StringField(args, "mark"), StringField(args, "overlayLabel"), items);
}

static void tray_call_cb(FlMethodChannel*, FlMethodCall* call, gpointer user_data) {
  auto* self = MY_APPLICATION(user_data);
  const gchar* method = fl_method_call_get_name(call);
  FlValue* args = fl_method_call_get_args(call);
  g_autoptr(FlMethodResponse) response = nullptr;
  if (g_strcmp0(method, "update") == 0) {
    if (args == nullptr || fl_value_get_type(args) != FL_VALUE_TYPE_MAP) {
      response = FL_METHOD_RESPONSE(fl_method_error_response_new("args", "expected a map", nullptr));
    } else {
      update_tray(self, args);
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    }
  } else if (g_strcmp0(method, "show") == 0) {
    restore_window(self);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "frame") == 0) {
    // The app's theme: GTK's title bar and window frame follow it.
    const bool dark =
        args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP && BoolField(args, "dark", false);
    g_object_set(gtk_settings_get_default(), "gtk-application-prefer-dark-theme", dark ? TRUE : FALSE, nullptr);
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
  } else if (g_strcmp0(method, "quit") == 0) {
    response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    fl_method_call_respond(call, response, nullptr);
    g_application_quit(G_APPLICATION(self));
    return;
  } else {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  }
  fl_method_call_respond(call, response, nullptr);
}

static void links_call_cb(FlMethodChannel*, FlMethodCall* call, gpointer user_data) {
  auto* self = MY_APPLICATION(user_data);
  g_autoptr(FlMethodResponse) response = nullptr;
  if (g_strcmp0(fl_method_call_get_name(call), "take") != 0) {
    response = FL_METHOD_RESPONSE(fl_method_not_implemented_response_new());
  } else {
    self->links_ready = true;
    if (self->pending_link->empty()) {
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(nullptr));
    } else {
      g_autoptr(FlValue) link = fl_value_new_string(self->pending_link->c_str());
      response = FL_METHOD_RESPONSE(fl_method_success_response_new(link));
      self->pending_link->clear();
    }
  }
  fl_method_call_respond(call, response, nullptr);
}

// The × button: into the tray while a panel shows the icon.
static gboolean delete_cb(GtkWidget* widget, GdkEvent*, gpointer user_data) {
  auto* self = MY_APPLICATION(user_data);
  if (self->tray != nullptr && self->tray->connected()) {
    gtk_widget_hide(widget);
    report_visible(self);
    return TRUE;
  }
  return FALSE;
}

static gboolean window_state_cb(GtkWidget*, GdkEventWindowState* event, gpointer user_data) {
  auto* self = MY_APPLICATION(user_data);
  self->iconified = (event->new_window_state & GDK_WINDOW_STATE_ICONIFIED) != 0;
  report_visible(self);
  return FALSE;
}

static void visibility_cb(GtkWidget*, gpointer user_data) { report_visible(MY_APPLICATION(user_data)); }

static void first_frame_cb(MyApplication* self, FlView*) {
  if (!self->start_hidden) restore_window(self);
}

// The window was destroyed (closed without a tray): nothing may use it or
// its view any more.
static void window_destroyed_cb(GtkWidget*, gpointer user_data) {
  auto* self = MY_APPLICATION(user_data);
  self->closing = true;
  self->window = nullptr;
  self->view = nullptr;
  if (self->reveal_timer != 0) {
    g_source_remove(self->reveal_timer);
    self->reveal_timer = 0;
  }
}

static void create_window(MyApplication* self) {
  EnableGnomeAppIndicator();
  GtkWindow* window = GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(self)));
  self->window = window;
  gtk_window_set_title(window, "Nearspan");
  gtk_window_set_icon_name(window, APPLICATION_ID);

  int width = kWindowWidth, height = kWindowHeight;
  GdkDisplay* display = gdk_display_get_default();
  GdkMonitor* monitor = display != nullptr ? gdk_display_get_primary_monitor(display) : nullptr;
  if (monitor == nullptr && display != nullptr) monitor = gdk_display_get_monitor(display, 0);
  if (monitor != nullptr) {
    GdkRectangle area;
    gdk_monitor_get_workarea(monitor, &area);
    width = std::min(width, area.width * 9 / 10);
    height = std::min(height, area.height * 9 / 10);
  }
  gtk_window_set_default_size(window, std::max(width, kMinWindowWidth), std::max(height, kMinWindowHeight));
  GdkGeometry hints = {};
  hints.min_width = kMinWindowWidth;
  hints.min_height = kMinWindowHeight;
  gtk_window_set_geometry_hints(window, nullptr, &hints, GDK_HINT_MIN_SIZE);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(project, self->dart_entrypoint_arguments);
  FlView* view = fl_view_new(project);
  self->view = view;
  GdkRGBA background;
  gdk_rgba_parse(&background, "#000000");
  fl_view_set_background_color(view, &background);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb), self);
  g_signal_connect(window, "delete-event", G_CALLBACK(delete_cb), self);
  g_signal_connect(window, "window-state-event", G_CALLBACK(window_state_cb), self);
  g_signal_connect(window, "show", G_CALLBACK(visibility_cb), self);
  g_signal_connect(window, "hide", G_CALLBACK(visibility_cb), self);
  g_signal_connect(window, "destroy", G_CALLBACK(window_destroyed_cb), self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  FlBinaryMessenger* messenger = fl_engine_get_binary_messenger(fl_view_get_engine(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->tray_channel = fl_method_channel_new(messenger, "nearspan/tray", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->tray_channel, tray_call_cb, self, nullptr);
  self->links_channel = fl_method_channel_new(messenger, "nearspan/links", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(self->links_channel, links_call_cb, self, nullptr);

  if (self->start_hidden) self->reveal_timer = g_timeout_add(kRevealAfterMs, reveal_cb, self);
  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::command_line: the first start (here) and every
// later one (handed over by D-Bus).
static int my_application_command_line(GApplication* application, GApplicationCommandLine* command_line) {
  MyApplication* self = MY_APPLICATION(application);
  gint argc = 0;
  g_auto(GStrv) argv = g_application_command_line_get_arguments(command_line, &argc);
  std::string link;
  bool tray = false;
  for (gint i = 1; i < argc; i++) {
    if (g_strcmp0(argv[i], "--tray") == 0) tray = true;
    if (link.empty() && IsNearspanLink(argv[i])) link = argv[i];
  }
  if (self->closing) return 0;
  if (self->window == nullptr) {
    // Started in the tray at sign-in: the app itself begins as not visible
    // (main.dart). With a link the window opens, so the app is not told
    // --tray either.
    self->start_hidden = tray && link.empty();
    self->reported_visible = !self->start_hidden;
    GPtrArray* dart_args = g_ptr_array_new();
    for (gint i = 1; i < argc; i++) {
      if (!link.empty() && g_strcmp0(argv[i], "--tray") == 0) continue;
      g_ptr_array_add(dart_args, g_strdup(argv[i]));
    }
    g_ptr_array_add(dart_args, nullptr);
    self->dart_entrypoint_arguments = reinterpret_cast<char**>(g_ptr_array_free(dart_args, FALSE));
    if (!link.empty()) *self->pending_link = link;
    create_window(self);
    return 0;
  }
  if (!link.empty()) {
    open_link(self, link);
  } else if (!tray) {
    restore_window(self);
  }
  return 0;
}

// Implements GApplication::activate: a start without a command line (a
// desktop launching the app over D-Bus).
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->closing) return;
  if (self->window == nullptr) {
    self->dart_entrypoint_arguments = g_new0(char*, 1);
    create_window(self);
    return;
  }
  restore_window(self);
}

static void my_application_shutdown(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  if (self->reveal_timer != 0) {
    g_source_remove(self->reveal_timer);
    self->reveal_timer = 0;
  }
  delete self->tray;
  self->tray = nullptr;
  g_clear_object(&self->tray_channel);
  g_clear_object(&self->links_channel);
  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  delete self->pending_link;
  self->pending_link = nullptr;
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->command_line = my_application_command_line;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {
  self->pending_link = new std::string();
  self->reported_visible = true;
}

MyApplication* my_application_new() {
  // The program name is the application id, so desktops match the window
  // with net.proanima.nearspan.desktop.
  g_set_prgname(APPLICATION_ID);
  return MY_APPLICATION(g_object_new(my_application_get_type(), "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_HANDLES_COMMAND_LINE, nullptr));
}
