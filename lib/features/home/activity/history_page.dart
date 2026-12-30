import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:atx_wallet/features/auth/widgets/animated_neon_background.dart';
import 'package:atx_wallet/features/auth/widgets/glass_card.dart';
import 'package:atx_wallet/features/home/activity/ai_agent_chat_page.dart';
import 'package:atx_wallet/features/home/home_page.dart';
import 'package:atx_wallet/features/home/widgets/bottom_nav.dart';
import 'package:atx_wallet/providers/wallet_scope.dart';
import 'package:atx_wallet/services/auth_scope.dart';

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  int _tab = 3;

  void _handleTabChange(int value) {
    if (value == 0) {
      Navigator.of(context).pushReplacementNamed('/home');
      return;
    }
    if (value == 1) {
      Navigator.of(context).pushReplacementNamed('/market');
      return;
    }
    if (value == 2) {
      Navigator.of(context).pushReplacementNamed('/rewards');
      return;
    }
    setState(() => _tab = value);
  }

  Future<void> _openAiAgentChatPage() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AiAgentChatPage()));
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthScope.of(context);
    final wallet = WalletScope.of(context);
    final history = wallet.history;
    final loading = wallet.historyLoading;
    final error = wallet.historyError;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primaryTextColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final mutedTextColor = isDark
        ? const Color(0xFF8E99C0)
        : const Color(0xFF475569);

    Widget content;
    if (loading && history.isEmpty) {
      content = const Center(child: CircularProgressIndicator(strokeWidth: 2));
    } else if (history.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.history_toggle_off_rounded,
              color: isDark ? const Color(0xFF3F4B74) : const Color(0xFF64748B),
              size: 42,
            ),
            const SizedBox(height: 14),
            Text(
              'Еще нет операций',
              style: TextStyle(fontFamily: 'Inter', 
                color: primaryTextColor,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Мы автоматически сохраняем отправки и поступления, даже оффлайн.',
              textAlign: TextAlign.center,
              style: TextStyle(fontFamily: 'Inter', 
                color: isDark ? const Color(0xFF7C86B2) : mutedTextColor,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );
    } else {
      content = ListView.separated(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 190),
        itemBuilder: (context, index) {
          final entry = history[index];
          final isIncoming = entry.incoming;
          final amountSign = isIncoming ? '+' : '-';
          final amountColor = isIncoming
              ? const Color(0xFF5EF2C1)
              : const Color(0xFFFF8484);
          final icon = isIncoming
              ? Icons.arrow_downward_rounded
              : Icons.arrow_outward_rounded;
          final note = entry.note;
          return GlassCard(
            borderRadius: 18,
            padding: EdgeInsets.zero,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: entry.txHash == null
                  ? null
                  : () => _copyTxHash(context, entry.txHash!),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: isIncoming
                      ? const Color(0x2234D399)
                      : const Color(0x22FF8484),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: amountColor),
              ),
              title: Text(
                isIncoming
                    ? 'Получение ${entry.tokenSymbol}'
                    : 'Отправка ${entry.tokenSymbol}',
                style: TextStyle(fontFamily: 'Inter', 
                  color: primaryTextColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                _formatHistorySubtitle(entry.timestamp, note),
                style: TextStyle(fontFamily: 'Inter', 
                  color: isDark ? const Color(0xFF7C86B2) : mutedTextColor,
                  fontSize: 12,
                ),
              ),
              trailing: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$amountSign${_formatNumber(entry.amount, precision: 6)} ${entry.tokenSymbol}',
                    style: TextStyle(fontFamily: 'Inter', 
                      color: amountColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (entry.txHash != null)
                    IconButton(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      tooltip: 'Скопировать хеш',
                      icon: const Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: Color(0xFF9FB1FF),
                      ),
                      onPressed: () => _copyTxHash(context, entry.txHash!),
                    ),
                ],
              ),
            ),
          );
        },
        separatorBuilder: (context, _) => const SizedBox(height: 10),
        itemCount: history.length,
      );
    }

    return Scaffold(
      extendBody: true,
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Stack(
        children: [
          AnimatedNeonBackground(isDark: isDark),
          if (isDark) ...[
            const Positioned(
              top: -40,
              right: -10,
              child: _GlowCircle(
                diameter: 240,
                color: Color.fromARGB(255, 125, 71, 250),
                opacity: 0.8,
              ),
            ),
            const Positioned(
              bottom: -20,
              left: -40,
              child: _GlowCircle(
                diameter: 210,
                color: Color(0xFF7C3AED),
                opacity: 0.8,
              ),
            ),
            const Positioned(
              bottom: -20,
              right: -40,
              child: _GlowCircle(
                diameter: 220,
                color: Color(0xFF34D399),
                opacity: 0.8,
              ),
            ),
          ],
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: HomeTopBar(
                    username: auth.currentUser?.username ?? 'Wallet',
                    isDark: isDark,
                    onWallets: () => showWalletsSheet<void>(context),
                      onSettings: () async {
                        await Navigator.pushNamed(context, '/settings');
                      },
                    onLogout: () async {
                      wallet.clearDevProfile();
                      await auth.logout();
                      if (!context.mounted) return;
                      Navigator.pushReplacementNamed(context, '/login');
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'История операций',
                        style: TextStyle(fontFamily: 'Inter', 
                          color: primaryTextColor,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Последние транзакции кошелька',
                        style: TextStyle(fontFamily: 'Inter', 
                          color: mutedTextColor,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: loading
                              ? null
                              : () => wallet.refreshHistory(),
                          icon: loading
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.refresh_rounded, size: 18),
                          label: Text(
                            'Обновить',
                            style: TextStyle(fontFamily: 'Inter', color: primaryTextColor),
                          ),
                        ),
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Не удалось загрузить историю: $error',
                          style: TextStyle(fontFamily: 'Inter', 
                            color: const Color(0xFFFF8F8F),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomNav(
        index: _tab,
        onChanged: _handleTabChange,
        onQrTap: _openAiAgentChatPage,
        isDark: isDark,
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({
    required this.diameter,
    required this.color,
    this.opacity = 0.55,
  });

  final double diameter;
  final Color color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color.withValues(alpha: opacity),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _copyTxHash(BuildContext context, String hash) async {
  final messenger = ScaffoldMessenger.of(context);
  final isDark = Theme.of(context).brightness == Brightness.dark;
  await Clipboard.setData(ClipboardData(text: hash));
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: isDark ? const Color(0xFF1C1F33) : Colors.white,
      content: Text(
        'Хеш скопирован',
        style: TextStyle(fontFamily: 'Inter', 
          color: isDark ? Colors.white : const Color(0xFF0F172A),
        ),
      ),
      duration: const Duration(seconds: 2),
    ),
  );
}

String _formatHistorySubtitle(DateTime timestamp, String? note) {
  final now = DateTime.now();
  final difference = now.difference(timestamp);
  final datePart = difference.inDays == 0
      ? 'Сегодня'
      : difference.inDays == 1
      ? 'Вчера'
      : '${timestamp.day.toString().padLeft(2, '0')}.${timestamp.month.toString().padLeft(2, '0')}';
  final timePart =
      '${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
  final base = '$datePart, $timePart';
  if (note == null || note.isEmpty) return base;
  return '$base · $note';
}

String _formatNumber(double value, {int precision = 2}) {
  final text = value.toStringAsFixed(precision);
  if (!text.contains('.')) return text;
  return text.replaceAll(RegExp(r'0+$'), '').replaceAll(RegExp(r'\.$'), '');
}
