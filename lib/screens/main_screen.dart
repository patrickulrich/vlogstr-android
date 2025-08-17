import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:vlogstr/screens/home_screen.dart';
import 'package:vlogstr/screens/discover_screen.dart';
import 'package:vlogstr/screens/recorder_screen.dart';
import 'package:vlogstr/screens/dashboard_screen.dart';
import 'package:vlogstr/screens/settings_screen.dart';

// Provider to notify when user switches away from video tabs (Home/Discover)
final stopVideoPlaybackProvider = StateProvider<bool>((ref) => false);

// Provider to track which tab is currently active
final activeTabIndexProvider = StateProvider<int>((ref) => 0);

class MainScreen extends HookConsumerWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = useState(0);

    final screens = [
      const HomeScreen(),
      const DiscoverScreen(),
      const RecorderScreen(),
      const DashboardScreen(),
      const SettingsScreen(),
    ];

    // Update active tab index and control video playback
    useEffect(() {
      ref.read(activeTabIndexProvider.notifier).state = selectedIndex.value;
      
      // Videos should stop when NOT on video tabs (Home: 0, Discover: 1)
      final isVideoTab = selectedIndex.value == 0 || selectedIndex.value == 1;
      ref.read(stopVideoPlaybackProvider.notifier).state = !isVideoTab;
      
      return null;
    }, [selectedIndex.value]);

    return Scaffold(
      body: IndexedStack(
        index: selectedIndex.value,
        children: screens,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: selectedIndex.value,
        onTap: (index) {
          selectedIndex.value = index;
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        unselectedItemColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.explore),
            label: 'Discover',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.videocam),
            label: 'Record',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.dashboard),
            label: 'Dashboard',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings),
            label: 'Settings',
          ),
        ],
      ),
    );
  }
}