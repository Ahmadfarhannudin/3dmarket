import 'package:go_router/go_router.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:flutter/material.dart';

import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/navigation/main_tab.dart';
import 'package:_3dmarket/features/auth/domain/auth_session.dart';
import 'package:_3dmarket/core/widgets/bottom_nav.dart';
import 'package:_3dmarket/features/home/presentation/home_screen.dart';
import 'package:_3dmarket/features/explore/presentation/explore_screen.dart';
import 'package:_3dmarket/features/my_assets/presentation/my_assets_screen.dart';
import 'package:_3dmarket/features/profile/presentation/profile_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key, this.initialIndex = 0, this.child});

  final int initialIndex;
  final Widget? child;

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  late int _currentIndex = widget.initialIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    MainTab.index.value = widget.initialIndex;
    MainTab.index.addListener(_onTabChanged);
  }

  @override
  void didUpdateWidget(MainScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialIndex != _currentIndex) {
      _currentIndex = widget.initialIndex;
      // Navigasi bisa datang dari luar bottom nav (mis. badge kategori di
      // beranda memakai context.go). Samakan penanda tab global agar tap
      // berikutnya pada bottom nav tetap memicu perpindahan.
      MainTab.index.value = widget.initialIndex;
    }
  }

  void _onTabChanged() {
    if (!mounted) return;
    final index = MainTab.index.value;
    if (index != _currentIndex) {
      setState(() => _currentIndex = index);
    }
    // Selalu selaraskan URL dengan tab aktif, termasuk saat posisi notifier
    // sudah sama tetapi rute tertinggal karena navigasi dari luar bottom nav.
    final target = _locationFor(_currentIndex);
    if (GoRouterState.of(context).matchedLocation != target) {
      context.go(target);
    }
  }

  static String _locationFor(int index) => switch (index) {
    MainTab.explore => AppRouter.explore,
    MainTab.myAssets => AppRouter.myAssets,
    MainTab.profile => AppRouter.profile,
    _ => AppRouter.main,
  };

  void _selectTab(int index) {
    // Tamu yang menekan menu Profil langsung diarahkan ke halaman login.
    if (index == MainTab.profile && !AuthSession.instance.isLoggedIn) {
      context.go(AppRouter.login);
      return;
    }
    if (MainTab.index.value != index) {
      MainTab.index.value = index;
      return;
    }
    // Tab sudah ditandai aktif: pastikan rutenya benar-benar tab tersebut.
    final target = _locationFor(index);
    if (GoRouterState.of(context).matchedLocation != target) {
      context.go(target);
    }
  }

  @override
  void dispose() {
    MainTab.index.removeListener(_onTabChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body:
          widget.child ??
          IndexedStack(
            index: _currentIndex,
            children: const [
              HomeScreen(),
              ExploreScreen(),
              MyAssetsScreen(),
              ProfileScreen(),
            ],
          ),
      bottomNavigationBar: BottomNavBar(
        currentIndex: _currentIndex,
        onTap: _selectTab,
      ),
    );
  }
}
