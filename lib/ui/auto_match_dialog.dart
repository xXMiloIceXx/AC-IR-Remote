import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../l10n/app_localizations.dart';
import '../models/remote_model.dart';
import '../services/ir_service.dart';
import '../services/protocols/protocol_registry.dart';
import '../services/remote_repository.dart';

/// Interactive bottom-sheet wizard that steps through candidate IR protocols
/// for the active brand so users can test and lock in the working code.
class AutoMatchDialog extends StatefulWidget {
  final RemoteRepository repository;

  const AutoMatchDialog({super.key, required this.repository});

  static Future<bool?> show(
    BuildContext context, {
    required RemoteRepository repository,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AutoMatchDialog(repository: repository),
    );
  }

  @override
  State<AutoMatchDialog> createState() => _AutoMatchDialogState();
}

class _AutoMatchDialogState extends State<AutoMatchDialog> {
  late final List<({String id, String displayName})> _candidates;
  int _currentIndex = 0;
  bool _isSending = false;
  bool _isError = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    _candidates = widget.repository.getModelsForBrand(widget.repository.currentBrand);
    final currentIdx = _candidates.indexWhere(
      (c) => c.id == widget.repository.currentRemoteId,
    );
    if (currentIdx >= 0) {
      _currentIndex = currentIdx;
    }
  }

  Future<void> _sendTestSignal() async {
    if (_candidates.isEmpty || _isSending) return;
    final candidate = _candidates[_currentIndex];
    final encoder = ProtocolRegistry.getById(candidate.id);
    final minT = encoder?.minTemp ?? 16;
    final maxT = encoder?.maxTemp ?? 30;
    final testState = AcDeviceState(
      isPowerOn: true,
      mode: AcMode.cool,
      fan: 1,
      temp: 24.clamp(minT, maxT),
      swing: AcSwing.auto,
    );

    final signal = widget.repository.getSignalForRemote(
      candidate.id,
      testState,
      powerOverride: true,
    );

    if (signal == null) {
      final s = AppLocaleController.instance.strings;
      setState(() {
        _isError = true;
        _statusMessage = s.tr('match_no_signal');
      });
      return;
    }

    setState(() {
      _isSending = true;
      _isError = false;
      _statusMessage = null;
    });
    HapticFeedback.mediumImpact();

    final s = AppLocaleController.instance.strings;
    try {
      await IrService.transmit(signal);
      if (mounted) {
        setState(() {
          _isError = false;
          _statusMessage = s.tr('match_sent', {
            'current': '${_currentIndex + 1}',
            'total': '${_candidates.length}',
          });
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isError = true;
          _statusMessage = s.tr('match_failed', {'error': '$e'});
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  Future<void> _confirmCurrent() async {
    if (_candidates.isEmpty) return;
    final candidate = _candidates[_currentIndex];
    await widget.repository.selectRemote(candidate.id);
    if (mounted) {
      Navigator.pop(context, true);
    }
  }

  void _stepCandidate(int delta) {
    if (_candidates.isEmpty) return;
    setState(() {
      _currentIndex = (_currentIndex + delta + _candidates.length) % _candidates.length;
      _isError = false;
      _statusMessage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final s = AppLocaleController.instance.strings;
    final brand = widget.repository.currentBrand;
    final hasCandidates = _candidates.isNotEmpty;
    final candidate = hasCandidates ? _candidates[_currentIndex] : null;
    final progress = hasCandidates ? (_currentIndex + 1) / _candidates.length : 0.0;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E222B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        left: 22,
        right: 22,
        top: 18,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(Icons.auto_fix_high_rounded, color: brand.brandColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.tr('match_title', {'brand': s.brandShortName(brand)}),
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (hasCandidates)
                Chip(
                  label: Text(
                    s.tr('match_plan', {
                      'current': '${_currentIndex + 1}',
                      'total': '${_candidates.length}',
                    }),
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: brand.brandColor,
                    ),
                  ),
                  backgroundColor: brand.brandColor.withAlpha(25),
                  visualDensity: VisualDensity.compact,
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (hasCandidates) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: isDark ? Colors.white12 : Colors.black12,
                color: brand.brandColor,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF262B36) : const Color(0xFFF4F6FA),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: brand.brandColor.withAlpha(60)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    candidate!.displayName,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.tr('match_instruction'),
                    style: const TextStyle(fontSize: 12, color: Colors.grey, height: 1.4),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _isSending ? null : _sendTestSignal,
              style: FilledButton.styleFrom(
                backgroundColor: brand.brandColor,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.sensors_rounded),
              label: Text(
                s.tr('match_test_btn'),
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: _isError
                      ? Colors.redAccent
                      : (isDark ? Colors.greenAccent : Colors.green[700]),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _candidates.length > 1 ? () => _stepCandidate(-1) : null,
                    icon: const Icon(Icons.chevron_left_rounded),
                    label: Text(s.tr('match_prev')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _candidates.length > 1 ? () => _stepCandidate(1) : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                    label: Text(s.tr('match_next')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FilledButton.tonalIcon(
              onPressed: _confirmCurrent,
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                backgroundColor: Colors.green.withAlpha(isDark ? 55 : 30),
                foregroundColor: isDark ? Colors.greenAccent : Colors.green[800],
              ),
              icon: const Icon(Icons.check_circle_rounded),
              label: Text(
                s.tr('match_confirm'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ] else
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(s.tr('match_empty'), textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
