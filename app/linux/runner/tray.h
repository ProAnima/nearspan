#ifndef RUNNER_TRAY_H_
#define RUNNER_TRAY_H_

#include <gtk/gtk.h>

#include <functional>
#include <string>
#include <vector>

// One entry of the tray menu, as lib/core/tray.dart describes it.
struct TrayItem {
  int id = 0;
  std::string label;
  bool enabled = true;
  bool separator = false;
  bool bold = false;
};

// The tray icon: a StatusNotifierItem through libayatana-appindicator,
// which KDE, Xfce, Cinnamon and MATE show, and GNOME with the AppIndicator
// extension (on in Ubuntu, to install in Fedora). It shows the brand's
// state mark (assets/tray/linux/nearspan-<mark>.svg, rule sys-state; the
// brand draws SVG for Linux, and the working arc turns in PNG frames, as on
// Windows) and the menu. A panel shows no tooltip, so the state's headline
// is the menu's first line, as on Windows.
class Tray {
 public:
  // on_menu gets the id of a chosen item; on_connected whether a panel
  // shows the icon (no panel: the window must not hide in the tray).
  Tray(std::function<void(int)> on_menu, std::function<void(bool)> on_connected);
  ~Tray();

  Tray(const Tray&) = delete;
  Tray& operator=(const Tray&) = delete;

  // Sets the mark (live, working, error, offline), the title (what a
  // screen reader says for the icon) and the menu. The icon appears on the
  // first call.
  void Update(const std::string& mark, const std::string& title, const std::vector<TrayItem>& items);

  // Whether a panel shows the icon now.
  bool connected() const { return connected_; }

 private:
  static void OnConnectionChanged(GObject* indicator, gboolean connected, gpointer self);
  static void OnItemActivated(GtkMenuItem* item, gpointer self);
  static gboolean OnTurn(gpointer self);
  void SetIcon(const std::string& icon);
  void StopTurning();
  void DropMenu();

  std::function<void(int)> on_menu_;
  std::function<void(bool)> on_connected_;
  GObject* indicator_ = nullptr;
  // The menu (our reference), the shape it was built for (each item's id,
  // 0 for a separator) and its items.
  GtkWidget* menu_ = nullptr;
  std::vector<int> shape_;
  std::vector<GtkWidget*> widgets_;
  bool connected_ = false;
  // The icon shown, and what a screen reader says for it.
  std::string icon_;
  std::string title_;
  // The working arc turning: its timer, frame and the panel's suffix.
  guint turn_timer_ = 0;
  int turn_frame_ = 0;
  std::string turn_suffix_;
};

// The folder of the tray icons next to the executable.
std::string TrayIconDir();

// Whether the panel the icon sits on is light (KDE Plasma with a light
// colour scheme); GNOME's top bar and most others are dark.
bool PanelIsLight();

#endif  // RUNNER_TRAY_H_
