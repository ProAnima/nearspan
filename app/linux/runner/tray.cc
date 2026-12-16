#include "tray.h"

#include <libayatana-appindicator/app-indicator.h>
#include <unistd.h>

#include <algorithm>
#include <cctype>
#include <climits>
#include <fstream>
#include <vector>

namespace {

constexpr char kIndicatorId[] = "net.proanima.nearspan";
// One turn of the working arc in the brand's working period
// (motion.core_states.working.period), in the frames make_assets.py draws:
// the Windows runner's kTrayTurnMs and kTrayTurnFrames.
constexpr guint kTrayTurnMs = 1400;
constexpr int kTrayTurnFrames = 8;

std::string ExeDir() {
  char path[PATH_MAX];
  ssize_t n = readlink("/proc/self/exe", path, sizeof(path) - 1);
  if (n <= 0) return ".";
  std::string exe(path, static_cast<size_t>(n));
  return exe.substr(0, exe.find_last_of('/'));
}

std::string Lower(std::string s) {
  std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return std::tolower(c); });
  return s;
}

}  // namespace

std::string TrayIconDir() { return ExeDir() + "/data/flutter_assets/assets/tray/linux"; }

namespace {

// KDE Plasma: its colour scheme says.
bool KdePanelIsLight() {
  const char* config = g_get_user_config_dir();
  std::ifstream in(std::string(config) + "/kdeglobals");
  std::string line;
  bool general = false;
  while (std::getline(in, line)) {
    if (!line.empty() && line[0] == '[') {
      general = line == "[General]";
      continue;
    }
    if (general && line.rfind("ColorScheme=", 0) == 0) {
      return Lower(line).find("dark") == std::string::npos;
    }
  }
  // Plasma's default scheme, Breeze, has a light panel since Plasma 6.
  return true;
}

// Whether a GTK 3 theme of this name is installed; GTK draws with Adwaita
// when it is not.
bool ThemeInstalled(const std::string& name) {
  const std::string tail = "/" + name + "/gtk-3.0/gtk.css";
  std::vector<std::string> dirs = {std::string(g_get_home_dir()) + "/.themes",
                                   std::string(g_get_user_data_dir()) + "/themes"};
  for (const gchar* const* d = g_get_system_data_dirs(); *d != nullptr; d++) {
    dirs.push_back(std::string(*d) + "/themes");
  }
  for (const auto& dir : dirs) {
    if (g_file_test((dir + tail).c_str(), G_FILE_TEST_EXISTS)) return true;
  }
  return false;
}

// Whether a GTK theme's light variant (the one a panel draws with: the app
// may ask GTK for the dark one for its own window) draws the panel light:
// Xfce's panel where the theme styles it (Greybird's is dark under a light
// window), else a window's background.
bool ThemeIsLight(const char* name) {
  GtkCssProvider* provider = gtk_css_provider_get_named(name, nullptr);  // GTK's own
  if (provider == nullptr) return true;
  GtkWidgetPath* path = gtk_widget_path_new();
  gtk_widget_path_append_type(path, GTK_TYPE_WINDOW);
  gtk_widget_path_iter_add_class(path, -1, "background");
  gtk_widget_path_iter_add_class(path, -1, "xfce4-panel");
  GtkStyleContext* context = gtk_style_context_new();
  gtk_style_context_set_path(context, path);
  gtk_style_context_add_provider(context, GTK_STYLE_PROVIDER(provider), GTK_STYLE_PROVIDER_PRIORITY_USER);
  GdkRGBA* color = nullptr;
  gtk_style_context_get(context, GTK_STATE_FLAG_NORMAL, "background-color", &color, nullptr);
  bool light = true;
  if (color != nullptr) {
    light = 0.2126 * color->red + 0.7152 * color->green + 0.0722 * color->blue > 0.5;
    gdk_rgba_free(color);
  }
  g_object_unref(context);
  gtk_widget_path_unref(path);
  return light;
}

}  // namespace

void EnableGnomeAppIndicator() {
  const char* env = g_getenv("XDG_CURRENT_DESKTOP");
  if (env == nullptr || Lower(env).find("gnome") == std::string::npos) return;
  // Ubuntu's own extension is on in its GNOME session already.
  const char* kUbuntu = "ubuntu-appindicators@ubuntu.com";
  const char* kUpstream = "appindicatorsupport@rgcjonas.gmail.com";
  auto installed = [](const char* uuid) {
    for (const char* dir : {"/usr/share/gnome-shell/extensions/", "/usr/local/share/gnome-shell/extensions/"}) {
      if (g_file_test((std::string(dir) + uuid).c_str(), G_FILE_TEST_IS_DIR)) return true;
    }
    g_autofree gchar* own = g_build_filename(g_get_user_data_dir(), "gnome-shell", "extensions", uuid, nullptr);
    return g_file_test(own, G_FILE_TEST_IS_DIR) != FALSE;
  };
  if (installed(kUbuntu) || !installed(kUpstream)) return;
  // Once: whoever turns it off afterwards keeps it off.
  g_autofree gchar* marker = g_build_filename(g_get_user_config_dir(), "nearspan", "gnome-appindicator", nullptr);
  if (g_file_test(marker, G_FILE_TEST_EXISTS)) return;
  GSettingsSchemaSource* source = g_settings_schema_source_get_default();
  if (source == nullptr) return;
  g_autoptr(GSettingsSchema) schema = g_settings_schema_source_lookup(source, "org.gnome.shell", TRUE);
  if (schema == nullptr || !g_settings_schema_has_key(schema, "enabled-extensions")) return;
  g_autoptr(GSettings) shell = g_settings_new("org.gnome.shell");
  g_auto(GStrv) enabled = g_settings_get_strv(shell, "enabled-extensions");
  if (!g_strv_contains(enabled, kUpstream)) {
    g_autoptr(GStrvBuilder) builder = g_strv_builder_new();
    g_strv_builder_addv(builder, const_cast<const char**>(enabled));
    g_strv_builder_add(builder, kUpstream);
    g_auto(GStrv) next = g_strv_builder_end(builder);
    g_settings_set_strv(shell, "enabled-extensions", next);
    g_settings_sync();
  }
  g_autofree gchar* dir = g_path_get_dirname(marker);
  g_mkdir_with_parents(dir, 0700);
  g_file_set_contents(marker, "", 0, nullptr);
}

bool PanelIsLight() {
  const char* env = g_getenv("XDG_CURRENT_DESKTOP");
  const std::string desktop = Lower(env != nullptr ? env : "");
  if (desktop.find("kde") != std::string::npos) return KdePanelIsLight();
  // Their panels are dark whatever the theme: GNOME's top bar, Ubuntu's,
  // elementary's, Cinnamon's and Budgie's.
  for (const char* dark : {"gnome", "unity", "pantheon", "cinnamon", "budgie"}) {
    if (desktop.find(dark) != std::string::npos) return false;
  }
  // Xfce, MATE, LXDE and the rest draw the panel with the GTK theme.
  gchar* name = nullptr;
  g_object_get(gtk_settings_get_default(), "gtk-theme-name", &name, nullptr);
  std::string theme = name != nullptr ? name : "";
  g_free(name);
  if (theme.empty() || !ThemeInstalled(theme)) theme = "Adwaita";
  if (Lower(theme).find("dark") != std::string::npos) return false;
  return ThemeIsLight(theme.c_str());
}

Tray::Tray(std::function<void(int)> on_menu, std::function<void(bool)> on_connected)
    : on_menu_(std::move(on_menu)), on_connected_(std::move(on_connected)) {}

Tray::~Tray() {
  if (theme_handler_ != 0) g_signal_handler_disconnect(gtk_settings_get_default(), theme_handler_);
  StopTurning();
  if (indicator_ != nullptr) g_object_unref(indicator_);
  DropMenu();
}

void Tray::OnConnectionChanged(GObject*, gboolean connected, gpointer self) {
  auto* tray = static_cast<Tray*>(self);
  tray->connected_ = connected != FALSE;
  if (tray->on_connected_) tray->on_connected_(tray->connected_);
}

void Tray::OnThemeChanged(GObject*, GParamSpec*, gpointer self) {
  auto* tray = static_cast<Tray*>(self);
  if (tray->indicator_ == nullptr) return;
  const std::string suffix = PanelIsLight() ? "-light" : "";
  if (tray->mark_ == "working") {
    tray->turn_suffix_ = suffix;  // the next frame
  } else {
    tray->SetIcon("nearspan-" + tray->mark_ + suffix);
  }
}

void Tray::OnItemActivated(GtkMenuItem* item, gpointer self) {
  auto* tray = static_cast<Tray*>(self);
  int id = GPOINTER_TO_INT(g_object_get_data(G_OBJECT(item), "nearspan-id"));
  if (id != 0 && tray->on_menu_) tray->on_menu_(id);
}

void Tray::SetIcon(const std::string& icon) {
  if (icon == icon_) return;
  icon_ = icon;
  app_indicator_set_icon_full(APP_INDICATOR(indicator_), icon.c_str(), title_.c_str());
}

void Tray::StopTurning() {
  if (turn_timer_ != 0) {
    g_source_remove(turn_timer_);
    turn_timer_ = 0;
  }
}

gboolean Tray::OnTurn(gpointer self) {
  auto* tray = static_cast<Tray*>(self);
  tray->turn_frame_ = (tray->turn_frame_ + 1) % kTrayTurnFrames;
  tray->SetIcon("nearspan-working-" + std::to_string(tray->turn_frame_) + tray->turn_suffix_);
  return G_SOURCE_CONTINUE;
}

void Tray::Update(const std::string& mark, const std::string& title, const std::vector<TrayItem>& items) {
  const std::string suffix = PanelIsLight() ? "-light" : "";
  const std::string state = mark.empty() ? std::string("offline") : mark;
  title_ = title;
  mark_ = state;
  if (indicator_ == nullptr) {
    const std::string first = "nearspan-" + state + suffix;
    AppIndicator* indicator = app_indicator_new(kIndicatorId, first.c_str(), APP_INDICATOR_CATEGORY_APPLICATION_STATUS);
    indicator_ = G_OBJECT(indicator);
    app_indicator_set_icon_theme_path(indicator, TrayIconDir().c_str());
    g_signal_connect(indicator_, "connection-changed", G_CALLBACK(OnConnectionChanged), this);
    app_indicator_set_status(indicator, APP_INDICATOR_STATUS_ACTIVE);
    // A theme switched while running: the mark follows the panel.
    theme_handler_ = g_signal_connect(gtk_settings_get_default(), "notify::gtk-theme-name", G_CALLBACK(OnThemeChanged),
                                      this);
  }
  AppIndicator* indicator = APP_INDICATOR(indicator_);
  // assets/tray/linux/nearspan-<mark>[-light].svg, and for working the
  // turning frames nearspan-working-<n>[-light].png (make_assets.py).
  if (state == "working") {
    turn_suffix_ = suffix;
    if (turn_timer_ == 0) {
      turn_frame_ = 0;
      SetIcon("nearspan-working-0" + suffix);
      turn_timer_ = g_timeout_add(kTrayTurnMs / kTrayTurnFrames, OnTurn, this);
    }
  } else {
    StopTurning();
    SetIcon("nearspan-" + state + suffix);
  }
  app_indicator_set_title(indicator, title.c_str());

  // The same shape as the menu shown (the state's headline changes every
  // few seconds): its items change in place, so a menu the person has open
  // stays open.
  bool same = menu_ != nullptr && shape_.size() == items.size();
  for (size_t i = 0; same && i < items.size(); i++) {
    same = shape_[i] == (items[i].separator ? 0 : items[i].id);
  }
  if (same) {
    for (size_t i = 0; i < items.size(); i++) {
      if (items[i].separator) continue;
      GtkMenuItem* widget = GTK_MENU_ITEM(widgets_[i]);
      if (g_strcmp0(gtk_menu_item_get_label(widget), items[i].label.c_str()) != 0) {
        gtk_menu_item_set_label(widget, items[i].label.c_str());
      }
      gtk_widget_set_sensitive(GTK_WIDGET(widget), items[i].enabled);
    }
    return;
  }

  GtkWidget* menu = gtk_menu_new();
  // Ours as well as the indicator's: it drops its reference to the old menu
  // when it gets a new one.
  g_object_ref_sink(menu);
  GtkWidget* open_item = nullptr;
  std::vector<int> shape;
  std::vector<GtkWidget*> widgets;
  for (const auto& item : items) {
    GtkWidget* widget;
    if (item.separator) {
      widget = gtk_separator_menu_item_new();
    } else {
      widget = gtk_menu_item_new_with_label(item.label.c_str());
      gtk_widget_set_sensitive(widget, item.enabled);
      g_object_set_data(G_OBJECT(widget), "nearspan-id", GINT_TO_POINTER(item.id));
      g_signal_connect(widget, "activate", G_CALLBACK(OnItemActivated), this);
      // The bold item (Open) is what a middle click on the icon does, as a
      // click on the Windows tray icon opens the window.
      if (item.bold) open_item = widget;
    }
    gtk_menu_shell_append(GTK_MENU_SHELL(menu), widget);
    shape.push_back(item.separator ? 0 : item.id);
    widgets.push_back(widget);
  }
  gtk_widget_show_all(menu);
  app_indicator_set_menu(indicator, GTK_MENU(menu));
  if (open_item != nullptr) app_indicator_set_secondary_activate_target(indicator, open_item);
  DropMenu();
  menu_ = menu;
  shape_ = std::move(shape);
  widgets_ = std::move(widgets);
}

void Tray::DropMenu() {
  if (menu_ == nullptr) return;
  gtk_widget_destroy(menu_);
  g_object_unref(menu_);
  menu_ = nullptr;
  shape_.clear();
  widgets_.clear();
}
