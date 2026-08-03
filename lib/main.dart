import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'theme/app_colors.dart';
import 'screens/splash_screen.dart';
import 'screens/home_screen.dart';
import 'screens/transactions_screen.dart';
import 'screens/analysis_screen.dart';
import 'screens/settings_screen.dart';
import 'services/theme_service.dart';

final ThemeService themeService = ThemeService();

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  FlutterNativeSplash.preserve(widgetsBinding: binding);
  runApp(const ExpenseCalcApp());
}

class ExpenseCalcApp extends StatelessWidget {
  const ExpenseCalcApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeService,
      builder: (context, _) {
        return MaterialApp(
          title: 'XpenseCalc',
          debugShowCheckedModeBanner: false,
          themeMode: themeService.themeMode,
          theme: _buildTheme(AppColors.light, Brightness.light),
          darkTheme: _buildTheme(AppColors.dark, Brightness.dark),
          home: const SplashScreen(),
        );
      },
    );
  }

  ThemeData _buildTheme(AppColors colors, Brightness brightness) {
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: colors.bg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: colors.primary,
        brightness: brightness,
        primary: colors.primary,
        surface: colors.surface,
      ),
      fontFamily: 'Roboto',
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.bg,
        foregroundColor: colors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colors.ink,
          fontSize: 19,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: colors.ink,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      textTheme: const TextTheme().apply(
        bodyColor: colors.ink,
        displayColor: colors.ink,
      ),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<int> _selectedIndex = ValueNotifier<int>(0);
  final PageController _pageController = PageController();
  DateTime? _lastBackPress;
  late final AnimationController _spinController;
  late final Animation<double> _spinAnim;

  static const List<Widget> _screens = [
    HomeScreen(),
    TransactionsScreen(),
    AnalysisScreen(),
    SettingsScreen(),
  ];

  static const List<_NavItem> _items = [
    _NavItem(
      icon: Icons.home_rounded,
      outlineIcon: Icons.home_outlined,
      label: 'Home',
    ),
    _NavItem(
      icon: Icons.receipt_long_rounded,
      outlineIcon: Icons.receipt_long_outlined,
      label: 'Transactions',
    ),
    _NavItem(
      icon: Icons.show_chart_rounded,
      outlineIcon: Icons.show_chart_rounded,
      label: 'Analytics',
    ),
    _NavItem(
      icon: Icons.settings_rounded,
      outlineIcon: Icons.settings_outlined,
      label: 'Settings',
    ),
  ];

  @override
  void initState() {
    super.initState();
    // 360° spin used when navigating via the bottom bar: the whole app
    // rotates once around its vertical axis before settling on the target tab.
    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _spinAnim = CurvedAnimation(
      parent: _spinController,
      curve: Curves.easeInOutCubic,
    );
    // Guarantee the controller always lands on the finished (360°) value,
    // even if a tap interrupts a run that is mid-flight.
    _spinController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _spinController.value = 1;
      } else if (status == AnimationStatus.dismissed) {
        _spinController.value = 0;
      }
    });
  }

  @override
  void dispose() {
    _spinController.dispose();
    _selectedIndex.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _onNavTap(int index) {
    if (index == _selectedIndex.value) return;
    // Jump straight to the target tab, then spin the app once to reveal it.
    _pageController.jumpToPage(index);
    _selectedIndex.value = index;
    _playTabSpin();
  }

  /// Always restarts the 360° spin cleanly from 0 and lets it run to
  /// completion. A tap mid-spin restarts from 0 rather than leaving the
  /// controller stuck between frames.
  void _playTabSpin() {
    _spinController.stop();
    _spinController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        final now = DateTime.now();
        if (_lastBackPress != null &&
            now.difference(_lastBackPress!) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
        } else {
          _lastBackPress = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
            ),
          );
        }
      },
      child: AnimatedBuilder(
        animation: _spinAnim,
        builder: (context, child) {
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(_spinAnim.value * 2 * math.pi),
            child: child,
          );
        },
        child: Scaffold(
          backgroundColor: c.bg,
          body: PageView(
            controller: _pageController,
            onPageChanged: (i) => _selectedIndex.value = i,
            children: _screens,
          ),
          bottomNavigationBar: _FloatingNavBar(
            items: _items,
            selectedIndex: _selectedIndex,
            onTap: _onNavTap,
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final IconData icon;
  final IconData outlineIcon;
  final String label;

  const _NavItem({
    required this.icon,
    required this.outlineIcon,
    required this.label,
  });
}

class _FloatingNavBar extends StatelessWidget {
  final List<_NavItem> items;
  final ValueNotifier<int> selectedIndex;
  final void Function(int) onTap;

  const _FloatingNavBar({
    required this.items,
    required this.selectedIndex,
    required this.onTap,
  });

  static const _decoration = BoxDecoration(
    color: Color(0xFFFFFFFF),
    borderRadius: BorderRadius.all(Radius.circular(22)),
  );

  static const _decorationDark = BoxDecoration(
    color: Color(0xFF1A1D27),
    borderRadius: BorderRadius.all(Radius.circular(22)),
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SafeArea(
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: isDark ? _decorationDark : _decoration,
        child: ValueListenableBuilder<int>(
          valueListenable: selectedIndex,
          builder: (context, index, _) {
            final c = context.colors;
            return Row(
              children: List.generate(items.length, (i) {
                final isActive = i == index;
                final item = items[i];
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onTap(i),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isActive ? c.creditSoft : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isActive ? item.icon : item.outlineIcon,
                            size: 21,
                            color: isActive ? c.credit : c.inkFaint,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isActive ? c.credit : c.inkFaint,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            );
          },
        ),
      ),
    );
  }
}
