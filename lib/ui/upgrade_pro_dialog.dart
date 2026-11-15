import 'package:flutter/material.dart';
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
    await _monetization.restorePurchases();
    if (!mounted) return;
    setState(() => _isProcessing = false);

    if (_monetization.isPro) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 成功恢复 Google Play 终身 Pro 配套！'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('当前 Google 账号名下暂无已购记录。如果您是第一次购买，请点击上方的「立即升级」按钮。'),
          duration: Duration(seconds: 4),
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
        final priceString = product?.price ?? '永久终身配套';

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
                    isPro ? '您已尊享 Pro 终身版' : '升级至 Pro 终身买断版',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 22,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    isPro
                        ? '已永久绑定您的 Google Play 账号 · 免除所有广告'
                        : '一次付费 · 终身使用 · 彻底告别广告干扰',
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
                  title: '永久移除所有广告',
                  subtitle: '彻底清除底部横幅与插页广告，界面纯净如一',
                ),
                const SizedBox(height: 12),
                _buildPerkItem(
                  icon: Icons.bolt_rounded,
                  color: Colors.amber,
                  title: '零干扰毫秒级红外发射',
                  subtitle: '开关机、调温、风速、扫风，顺滑无缝响应',
                ),
                const SizedBox(height: 12),
                _buildPerkItem(
                  icon: Icons.cloud_done_rounded,
                  color: Colors.blueAccent,
                  title: '终身绑定 Google Play 账号',
                  subtitle: '换新机、重装应用只需点击恢复，永久自动生效',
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
                              Text(
                                '购买终身配套 ($priceString)',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 10),

                  // 恢复购买
                  TextButton(
                    onPressed: _isProcessing ? null : _handleRestore,
                    child: const Text('已购买过？点此恢复 Google 账号权益'),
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
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_rounded, color: Colors.green, size: 22),
                        SizedBox(width: 8),
                        Text(
                          '所有 Pro 功能及去广告已终身激活',
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.grey,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    ),
                    icon: const Icon(Icons.developer_mode_rounded, size: 15),
                    label: Text(
                      isPro ? '🛠️ 开发者测试：恢复为免费带广告版' : '🛠️ 开发者测试：一键激活 Pro 终身无广告',
                      style: const TextStyle(fontSize: 12),
                    ),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final nextState = !isPro;
                      await _monetization.setDevTestProStatus(nextState);
                      messenger.showSnackBar(
                        SnackBar(
                          content: Text(nextState
                              ? '🎉 开发者测试：已激活 Pro 终身版（已去除全部广告）！'
                              : '🔄 开发者测试：已重置为免费版（广告已恢复）。'),
                          backgroundColor: nextState ? Colors.green : Colors.blueGrey,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                    },
                  ),
                ),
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
