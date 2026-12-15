import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../domain/models/discovery_feed.dart';
import '../../app/routes.dart';
import '../pages/discovery_page.dart';
import '../pages/downloads_page.dart';
import '../pages/profile_page.dart';
import '../pages/settings_page.dart';
import '../pages/shelf_page.dart';

/// 底部导航的四个入口（发现 / 收藏 / 下载 / 我的）——对齐 HentaiPark：
/// 搜索不占 Tab，改成发现页顶部的搜索框进入；历史与订阅并进「收藏」页。
enum ParkTab { discovery, shelf, downloads, settings }

/// 应用外壳：底部导航 + 四页常驻（IndexedStack 保留滚动位置与 Tab 状态）。
class ParkShell extends StatefulWidget {
  const ParkShell({
    super.key,
    this.initialTab = ParkTab.discovery,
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
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? _) {
        return Scaffold(
          body: IndexedStack(
            index: _index,
            children: <Widget>[
              DiscoveryPage(
                repository: ref.watch(discoveryRepositoryProvider),
                onOpenWork: (DiscoveryItem item) => _openWork(context, item.sourceId, item.work.id),
                onOpenCategory: (String category) {},
                onOpenSearch: () => Navigator.of(context).pushNamed(ParkRoutes.search),
              ),
              const ShelfPage(),
              const DownloadsPage(),
              widget.initialSettingsSection == null
                  ? const ProfilePage()
                  : SettingsPage(initialSection: widget.initialSettingsSection),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.explore_outlined),
                selectedIcon: Icon(Icons.explore),
                label: '发现',
              ),
              NavigationDestination(
                icon: Icon(Icons.bookmark_border),
                selectedIcon: Icon(Icons.bookmark),
                label: '收藏',
              ),
              NavigationDestination(
                icon: Icon(Icons.download_outlined),
                selectedIcon: Icon(Icons.download),
                label: '下载',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline),
                selectedIcon: Icon(Icons.person),
                label: '我的',
              ),
            ],
          ),
        );
      },
    );
  }

  void _select(int index) => setState(() => _index = index);

  void _openWork(BuildContext context, String sourceId, String workId) {
    Navigator.of(context).pushNamed(ParkRoutes.work(sourceId, workId));
  }
}
