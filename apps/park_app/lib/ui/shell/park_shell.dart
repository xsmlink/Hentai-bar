import 'package:material_ui/material_ui.dart';

import '../pages/downloads_page.dart';
import '../pages/history_page.dart';
import '../pages/settings_page.dart';
import '../pages/shelf_page.dart';

/// 底部导航的四个入口（P3 交付的四页）。
enum ParkTab { shelf, history, downloads, settings }

/// 应用外壳：底部导航 + 四页常驻（IndexedStack 保留滚动位置与 Tab 状态）。
class ParkShell extends StatefulWidget {
  const ParkShell({
    super.key,
    this.initialTab = ParkTab.shelf,
    this.initialSettingsSection,
  });

  final ParkTab initialTab;

  /// 深链 `/settings/<slug>` 时要在设置页定位的分组。
  final SettingsSection? initialSettingsSection;

  @override
  State<ParkShell> createState() => _ParkShellState();
}

class _ParkShellState extends State<ParkShell> {
  late int _index = widget.initialTab.index;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: <Widget>[
          const ShelfPage(),
          const HistoryPage(),
          const DownloadsPage(),
          SettingsPage(initialSection: widget.initialSettingsSection),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (int index) =>
            setState(() => _index = index),
        destinations: const <NavigationDestination>[
          NavigationDestination(
            icon: Icon(Icons.bookmarks_outlined),
            selectedIcon: Icon(Icons.bookmarks),
            label: '书架',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_toggle_off_outlined),
            selectedIcon: Icon(Icons.history),
            label: '历史',
          ),
          NavigationDestination(
            icon: Icon(Icons.download_outlined),
            selectedIcon: Icon(Icons.download),
            label: '下载',
          ),
          NavigationDestination(
            icon: Icon(Icons.tune_outlined),
            selectedIcon: Icon(Icons.tune),
            label: '设置',
          ),
        ],
      ),
    );
  }
}
