import 'package:flutter/material.dart';
import '../main.dart';
import '../theme/app_colors.dart';
import '../services/database_service.dart';
import '../services/sms_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final DatabaseService _dbService = DatabaseService();
  final SmsService _smsService = SmsService();

  void _showSnack(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? context.colors.debit : null,
      ),
    );
  }

  Future<void> _syncNow() async {
    try {
      final status = await _smsService.ensureSmsPermission();
      if (status != SmsPermissionStatus.granted) {
        if (mounted) {
          await _showSmsPermissionDenied(status, retry: _syncNow);
        }
        return;
      }

      _showSnack('Syncing SMS…');
      final txns = await _smsService.getAllSms(days: 0);
      if (txns.isNotEmpty) {
        await _dbService.insertTransactions(txns);
        _showSnack('Synced ${txns.length} transactions');
      } else {
        _showSnack('No bank SMS found');
      }
    } catch (e) {
      _showSnack('Sync failed: $e', isError: true);
    }
  }

  /// Friendly guidance when SMS permission is missing. If the user denied
  /// permanently, offer to jump to the system Settings screen; otherwise
  /// offer to ask again.
  Future<void> _showSmsPermissionDenied(
    SmsPermissionStatus status, {
    required VoidCallback retry,
  }) async {
    final permanently = status == SmsPermissionStatus.deniedPermanently;
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: context.colors.surface,
        title: Text(
          permanently ? 'SMS access is blocked' : 'SMS access needed',
          style: TextStyle(
            color: context.colors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          permanently
              ? 'You denied SMS access and the app can no longer ask for it. '
                  'Open Settings to allow reading bank SMS.'
              : 'Allow SMS access so the app can read your bank transaction '
                  'messages. All data stays on your device.',
          style: TextStyle(color: context.colors.inkMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('cancel'),
            child: Text(
              'Cancel',
              style: TextStyle(color: context.colors.inkMuted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx)
                .pop(permanently ? 'settings' : 'retry'),
            child: Text(
              permanently ? 'Open Settings' : 'Try Again',
              style: TextStyle(
                color: context.colors.primary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (action == 'settings') {
      await _smsService.openAppSettings();
    } else if (action == 'retry') {
      retry();
    }
  }

  Future<void> _clearAllData() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('Clear All Data?', style: TextStyle(color: context.colors.ink)),
        backgroundColor: context.colors.surface,
        content: Text(
          'This will permanently delete all your transactions. This action cannot be undone.',
          style: TextStyle(color: context.colors.inkMuted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: context.colors.inkMuted)),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Delete', style: TextStyle(color: context.colors.debit)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _dbService.deleteAllTransactions();
        _showSnack('All transactions deleted');
      } catch (e) {
        _showSnack('Failed to clear data: $e', isError: true);
      }
    }
  }

  void _showThemePicker() {
    showDialog(
      context: context,
      builder: (ctx) => _ThemeDialog(),
    );
  }

  String get _themeLabel {
    switch (themeService.themeMode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System Default';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.colors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Text(
                'Settings',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: 24),
              _buildSection(
                context,
                title: 'General',
                children: [
                  _buildTile(
                    onTap: _showThemePicker,
                    icon: isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                    iconBg: isDark ? context.colors.primarySoft : const Color(0xFFFEE2E2),
                    iconColor: isDark ? context.colors.primary : context.colors.debit,
                    title: 'Theme',
                    subtitle: _themeLabel,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildSection(
                context,
                title: 'Data',
                children: [
                  _buildTile(
                    onTap: _syncNow,
                    icon: Icons.sync_rounded,
                    iconBg: context.colors.primarySoft,
                    iconColor: context.colors.primary,
                    title: 'Sync Now',
                    subtitle: 'Load all bank SMS',
                  ),
                  _buildTile(
                    onTap: _clearAllData,
                    icon: Icons.delete_outline_rounded,
                    iconBg: context.colors.debitSoft,
                    iconColor: context.colors.debit,
                    title: 'Clear All Data',
                    subtitle: 'Delete all transactions',
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _buildSection(
                context,
                title: 'About',
                children: [
                  _buildTile(
                    icon: Icons.info_outline_rounded,
                    iconBg: context.colors.primarySoft,
                    iconColor: context.colors.primary,
                    title: 'App Version',
                    subtitle: '1.0.0',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSection(
    BuildContext context, {
    required String title,
    required List<Widget> children,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: context.colors.inkMuted,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 10),
        Material(
          color: context.colors.surface,
          borderRadius: BorderRadius.circular(18),
          elevation: 0,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Column(children: children),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTile({
    VoidCallback? onTap,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, size: 20, color: iconColor),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: context.colors.ink,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 13, color: context.colors.inkMuted),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        size: 20,
        color: context.colors.inkFaint,
      ),
    );
  }
}

// ---------------------------------------------------------------------
// Theme picker dialog
// ---------------------------------------------------------------------
class _ThemeDialog extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        'Theme',
        style: TextStyle(color: context.colors.ink, fontWeight: FontWeight.w700),
      ),
      backgroundColor: context.colors.surface,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _themeOption(
            context: context,
            mode: ThemeMode.light,
            icon: Icons.light_mode_rounded,
            label: 'Light',
          ),
          _themeOption(
            context: context,
            mode: ThemeMode.dark,
            icon: Icons.dark_mode_rounded,
            label: 'Dark',
          ),
          _themeOption(
            context: context,
            mode: ThemeMode.system,
            icon: Icons.brightness_auto_rounded,
            label: 'System Default',
          ),
        ],
      ),
    );
  }

  Widget _themeOption({
    required BuildContext context,
    required ThemeMode mode,
    required IconData icon,
    required String label,
  }) {
    final isActive = themeService.themeMode == mode;

    return ListTile(
      leading: Icon(
        icon,
        color: isActive ? context.colors.primary : context.colors.inkMuted,
      ),
      title: Text(
        label,
        style: TextStyle(
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          color: context.colors.ink,
        ),
      ),
      trailing: isActive
          ? Icon(Icons.check_rounded, color: context.colors.primary)
          : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onTap: () {
        themeService.setThemeMode(mode);
        Navigator.of(context).pop();
      },
    );
  }
}
