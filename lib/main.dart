import 'package:flutter/material.dart';
import 'theme/app_colors.dart';
import 'screens/home_screen.dart';
import 'screens/analysis_screen.dart';
import 'screens/wallets_screen.dart';
import 'screens/settings_screen.dart';
import 'services/theme_service.dart';

final ThemeService themeService = ThemeService();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
          home: const MainScreen(),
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

class _MainScreenState extends State<MainScreen> {
  final ValueNotifier<int> _selectedIndex = ValueNotifier<int>(0);

  static const List<Widget> _screens = <Widget>[
    HomeScreen(),
    AnalysisScreen(),
    WalletsScreen(),
    SettingsScreen(),
  ];

  static const List<_NavItem> _items = [
    _NavItem(
      icon: Icons.home_rounded,
      outlineIcon: Icons.home_outlined,
      label: 'Home',
    ),
    _NavItem(
      icon: Icons.show_chart_rounded,
      outlineIcon: Icons.show_chart_rounded,
      label: 'Analytics',
    ),
    _NavItem(
      icon: Icons.account_balance_wallet_rounded,
      outlineIcon: Icons.account_balance_wallet_outlined,
      label: 'Wallets',
    ),
    _NavItem(
      icon: Icons.settings_rounded,
      outlineIcon: Icons.settings_outlined,
      label: 'Settings',
    ),
  ];

  @override
  void dispose() {
    _selectedIndex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      backgroundColor: c.bg,
      body: ValueListenableBuilder<int>(
        valueListenable: _selectedIndex,
        builder: (context, index, _) =>
            IndexedStack(index: index, children: _screens),
      ),
      bottomNavigationBar: _FloatingNavBar(
        items: _items,
        selectedIndex: _selectedIndex,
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

  const _FloatingNavBar({required this.items, required this.selectedIndex});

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
                    onTap: () => selectedIndex.value = i,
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
