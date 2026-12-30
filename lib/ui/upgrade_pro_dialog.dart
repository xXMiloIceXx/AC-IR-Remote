import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/monetization_service.dart';

class UpgradeProDialog extends StatefulWidget {
  const UpgradeProDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const UpgradeProDialog(),
    );
  }

  @override
  State<UpgradeProDialog> createState() => _UpgradeProDialogState();
}

class _UpgradeProDialogState extends State<UpgradeProDialog> {
  final MonetizationService _monetization = MonetizationService();
  bool _isProcessing = false;

  Future<void> _handleBuy() async {
    setState(() => _isProcessing = true);
    final errorMsg = await _monetization.buyLifetimeProduct();
    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (errorMsg != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(errorMsg),
          backgroundColor: Colors.redAccent,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  Future<void> _handleRestore() async {
    setState(() => _isProcessing = true);
    final restored = await _monetization.restorePurchases();
    if (!mounted) return;
    setState(() => _isProcessing = false);

    final s = AppLocaleController.instance.strings;
    if (restored || _monetization.isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.tr('pro_restore_ok')),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.tr('pro_restore_empty')),
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: _monetization,
      builder: (context, _) {
        final isPro = _monetization.isPro;
        final product = _monetization.lifetimeProduct;
        final s = AppLocaleController.instance.strings;
        final priceString = product?.price ?? s.tr('pro_buy_default_price');

        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E222B) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 顶部拖动条指示
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withAlpha(80),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // 皇冠/徽章图标
                Center(
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isPro
                            ? [Colors.amber.shade600, Colors.orangeAccent]
                            : [Colors.blueAccent, Colors.indigoAccent],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (isPro ? Colors.amber : Colors.blueAccent).withAlpha(100),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Icon(
                      isPro ? Icons.workspace_premium_rounded : Icons.star_rounded,
                      color: Colors.white,
                      size: 42,
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // 标题
                Center(
                  child: Text(
                    isPro ? s.tr('pro_title_active') : s.tr('pro_title_upgrade'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    isPro ? s.tr('pro_sub_active') : s.tr('pro_sub_upgrade'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.grey,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                // 特权清单
                _buildPerkItem(
                  icon: Icons.block_rounded,
                  color: Colors.redAccent,
                  title: s.tr('pro_perk1_title'),
                  subtitle: s.tr('pro_perk1_sub'),
                ),
                const SizedBox(height: 12),
                _buildPerkItem(
                  icon: Icons.bolt_rounded,
                  color: Colors.amber,
                  title: s.tr('pro_perk2_title'),
                  subtitle: s.tr('pro_perk2_sub'),
                ),
                const SizedBox(height: 12),
                _buildPerkItem(
                  icon: Icons.cloud_done_rounded,
                  color: Colors.blueAccent,
                  title: s.tr('pro_perk3_title'),
                  subtitle: s.tr('pro_perk3_sub'),
                ),
                const SizedBox(height: 24),

                if (!isPro) ...[
                  // 购买按钮（点击调起 Google Play 官方结算，支持测试人员免扣款及促销码）
                  FilledButton(
                    onPressed: _isProcessing ? null : _handleBuy,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: Colors.blueAccent,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: _isProcessing
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.shopping_bag_rounded, size: 20),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  s.tr('pro_buy_btn', {'price': priceString}),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 10),

                  // 恢复购买
                  TextButton(
                    onPressed: _isProcessing ? null : _handleRestore,
                    child: Text(s.tr('pro_restore_btn')),
                  ),
                ] else ...[
                  // 已经是 Pro 状态
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.green.withAlpha(20),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.green.withAlpha(80)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check_circle_rounded, color: Colors.green, size: 22),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            s.tr('pro_active_banner'),
                            style: const TextStyle(
                              color: Colors.green,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (kDebugMode) ...[
                  const SizedBox(height: 10),
                  Center(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.grey,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      ),
                      icon: const Icon(Icons.developer_mode_rounded, size: 15),
                      label: Text(
                        isPro ? s.tr('pro_dev_reset') : s.tr('pro_dev_enable'),
                        style: const TextStyle(fontSize: 12),
                      ),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final nextState = !isPro;
                        await _monetization.setDevTestProStatus(nextState);
                        if (!mounted) return;
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(nextState
                                ? s.tr('pro_dev_enabled_msg')
                                : s.tr('pro_dev_reset_msg')),
                            backgroundColor: nextState ? Colors.green : Colors.blueGrey,
                            duration: const Duration(seconds: 3),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPerkItem({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
  }) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withAlpha(30),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
