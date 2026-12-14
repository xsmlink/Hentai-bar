import 'package:material_ui/material_ui.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/repository_providers.dart';
import '../../domain/models/discovery_feed.dart';
import '../../domain/models/search_result.dart';
import '../../app/routes.dart';
import '../pages/discovery_page.dart';
import '../pages/downloads_page.dart';
import '../pages/search_page.dart';
import '../pages/settings_page.dart';
import '../pages/shelf_page.dart';

/// 底部导航的五个入口（发现 / 搜索 / 书架 / 下载 / 我的）。
/// 历史并入书架的「最近阅读」，设置并入「我的」（`docs/reference-gap-matrix.md`）。
enum ParkTab { discovery, search, shelf, downloads, settings }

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
                onOpenSearch: () => _select(ParkTab.search.index),
              ),
              SearchPage(
                repository: ref.watch(searchRepositoryProvider),
                onOpenHit: (SearchHit hit) => _openWork(context, hit.sourceId, hit.work.id),
              ),
              const ShelfPage(),
              const DownloadsPage(),
              SettingsPage(initialSection: widget.initialSettingsSection),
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
                icon: Icon(Icons.search),
                selectedIcon: Icon(Icons.search),
                label: '搜索',
              ),
              NavigationDestination(
                icon: Icon(Icons.bookmarks_outlined),
                selectedIcon: Icon(Icons.bookmarks),
                label: '书架',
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
