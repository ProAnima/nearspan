#include "tray.h"

#include <libayatana-appindicator/app-indicator.h>
#include <unistd.h>

#include <algorithm>
#include <cctype>
#include <climits>
#include <fstream>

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

bool PanelIsLight() {
  const char* desktop = g_getenv("XDG_CURRENT_DESKTOP");
  if (desktop == nullptr || Lower(desktop).find("kde") == std::string::npos) return false;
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

Tray::Tray(std::function<void(int)> on_menu, std::function<void(bool)> on_connected)
    : on_menu_(std::move(on_menu)), on_connected_(std::move(on_connected)) {}

Tray::~Tray() {
  StopTurning();
  if (indicator_ != nullptr) g_object_unref(indicator_);
  DropMenu();
}

void Tray::OnConnectionChanged(GObject*, gboolean connected, gpointer self) {
  auto* tray = static_cast<Tray*>(self);
  tray->connected_ = connected != FALSE;
  if (tray->on_connected_) tray->on_connected_(tray->connected_);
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
  if (indicator_ == nullptr) {
    const std::string first = "nearspan-" + state + suffix;
    AppIndicator* indicator = app_indicator_new(kIndicatorId, first.c_str(), APP_INDICATOR_CATEGORY_APPLICATION_STATUS);
    indicator_ = G_OBJECT(indicator);
    app_indicator_set_icon_theme_path(indicator, TrayIconDir().c_str());
    g_signal_connect(indicator_, "connection-changed", G_CALLBACK(OnConnectionChanged), this);
    app_indicator_set_status(indicator, APP_INDICATOR_STATUS_ACTIVE);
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
