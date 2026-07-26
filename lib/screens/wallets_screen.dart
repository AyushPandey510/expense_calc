import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.bg,
      appBar: AppBar(title: const Text('Wallets')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: context.colors.primarySoft,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.account_balance_wallet_rounded,
                  color: context.colors.primary,
                  size: 28,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Wallets coming soon',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: context.colors.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Manage linked bank accounts and\ncards from here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: context.colors.inkMuted, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
