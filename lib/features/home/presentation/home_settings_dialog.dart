import 'package:dog_doing/core/data/game_settings_repository.dart';
import 'package:dog_doing/features/leaderboard/data/leaderboard_service.dart';
import 'package:flutter/material.dart';

/// 與首頁／說明彈窗一致的深色＋金屬邊框風格；回傳新設定，取消則 `null`。
Future<GameSettings?> showHomeGameSettingsDialog(
  BuildContext context,
  GameSettings initial,
  LeaderboardService leaderboard,
) {
  return showDialog<GameSettings>(
    context: context,
    barrierColor: const Color(0xB3000000),
    builder: (dialogContext) => _HomeGameSettingsDialog(
      initial: initial,
      leaderboard: leaderboard,
    ),
  );
}

// 與說明／排行榜彈窗共用的色票與金邊質感
const _kFrameGold = Color(0xFFC9A96A);
const _kFrameGoldDim = Color(0xFF8B7355);
const _kPanelBg = Color(0xFF132843);
const _kAccentHeadline = Color(0xFFFFD76A);

class _HomeGameSettingsDialog extends StatefulWidget {
  const _HomeGameSettingsDialog({
    required this.initial,
    required this.leaderboard,
  });

  final GameSettings initial;
  final LeaderboardService leaderboard;

  @override
  State<_HomeGameSettingsDialog> createState() => _HomeGameSettingsDialogState();
}

class _HomeGameSettingsDialogState extends State<_HomeGameSettingsDialog> {
  late double _enemySfxVolume;
  late double _bgmVolume;
  late final TextEditingController _seedController;

  @override
  void initState() {
    super.initState();
    _enemySfxVolume = widget.initial.enemySfxVolume.clamp(0.0, 1.0);
    _bgmVolume = widget.initial.bgmVolume.clamp(0.0, 1.0);
    _seedController = TextEditingController(
      text: widget.initial.randomSeed?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _seedController.dispose();
    super.dispose();
  }

  void _submit() {
    final trimmed = _seedController.text.trim();
    int? seed;
    if (trimmed.isNotEmpty) {
      seed = int.tryParse(trimmed);
      if (seed == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('隨機種子請輸入整數或留空')),
        );
        return;
      }
    }
    Navigator.of(context).pop(
      GameSettings(
        enemySfxVolume: _enemySfxVolume.clamp(0.0, 1.0),
        bgmVolume: _bgmVolume.clamp(0.0, 1.0),
        randomSeed: seed,
      ),
    );
  }

  Future<void> _confirmClearLeaderboard() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF132843),
        title: const Text(
          '清空排行榜？',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
        content: Text(
          '將刪除本機儲存的全部筆數，且無法復原。',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.85), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(foregroundColor: const Color(0xFFE8D5A3)),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF8B3A3A),
              foregroundColor: Colors.white,
            ),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await widget.leaderboard.clearAll();
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('已清空排行榜')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    // 鍵盤彈出時須限制高度並允許捲動，避免 Column 超出可視區域而 overflow。
    final maxDialogHeight = (mq.size.height -
            mq.viewPadding.vertical -
            mq.viewInsets.vertical -
            48)
        .clamp(200.0, double.infinity);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 400, maxHeight: maxDialogHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _kFrameGold, width: 2),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.55),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ListView(
              shrinkWrap: true,
              physics: const ClampingScrollPhysics(),
              padding: EdgeInsets.zero,
              children: [
                ColoredBox(
                  color: const Color(0xFF102544).withValues(alpha: 0.98),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            '設定',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '關閉',
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
                DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0D1F3D), Color(0xFF081222)],
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '音效',
                          style: TextStyle(
                            color: _kAccentHeadline.withValues(alpha: 0.95),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SettingsPanel(
                          child: _VolumeSliderRow(
                            label: '敵人音效',
                            value: _enemySfxVolume,
                            onChanged: (v) => setState(() => _enemySfxVolume = v),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _SettingsPanel(
                          child: _VolumeSliderRow(
                            label: '背景音樂',
                            value: _bgmVolume,
                            onChanged: (v) => setState(() => _bgmVolume = v),
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          '隨機種子',
                          style: TextStyle(
                            color: _kAccentHeadline.withValues(alpha: 0.95),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SettingsPanel(
                          child: TextField(
                            controller: _seedController,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                            ),
                            cursorColor: _kFrameGold,
                            keyboardType: const TextInputType.numberWithOptions(
                              signed: true,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: '預設不填為真隨機',
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.35),
                              ),
                              filled: true,
                              fillColor: const Color(0xFF0E1A2E),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 14,
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _kFrameGoldDim,
                                  width: 1.2,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: _kFrameGold,
                                  width: 1.8,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '用於重現每次遊戲的下落順序、隨機位置、軌跡等',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.52),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 32),
                        Text(
                          '排行榜',
                          style: TextStyle(
                            color: _kAccentHeadline.withValues(alpha: 0.95),
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _SettingsPanel(
                          child: _LeaderboardClearRow(onPressed: _confirmClearLeaderboard),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.of(context).pop(),
                              style: TextButton.styleFrom(
                                foregroundColor: const Color(0xFFE8D5A3),
                              ),
                              child: const Text('取消'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              onPressed: _submit,
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFF2A4570),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                  vertical: 12,
                                ),
                                side: const BorderSide(color: _kFrameGold, width: 1.2),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text('確定'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 與音效區相同的金屬底板：左獎盃圖示、中欄說明、右側膠囊「清除」，整列可點。
class _LeaderboardClearRow extends StatelessWidget {
  const _LeaderboardClearRow({required this.onPressed});

  final VoidCallback onPressed;

  static const _kDangerPillBorder = Color(0xFF7A4A4A);
  static const _kDangerPillBg = Color(0xFF1C1418);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '清空排行榜',
      button: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(10),
          splashColor: _kFrameGold.withValues(alpha: 0.12),
          highlightColor: _kFrameGold.withValues(alpha: 0.06),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF1C2840), Color(0xFF0E1728)],
                    ),
                    border: Border.all(
                      color: _kFrameGoldDim.withValues(alpha: 0.75),
                      width: 1.2,
                    ),
                  ),
                  child: const SizedBox(
                    width: 48,
                    height: 48,
                    child: Center(
                      child: Icon(
                        Icons.emoji_events_outlined,
                        color: Color(0xFFD4B87A),
                        size: 26,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '清空排行榜',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '刪除本機儲存的全部排行紀錄',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.48),
                          fontSize: 12,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VolumeSliderRow extends StatelessWidget {
  const _VolumeSliderRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final pct = (value * 100).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 15,
                  height: 1.35,
                ),
              ),
            ),
            Text(
              '$pct%',
              style: TextStyle(
                color: _kAccentHeadline.withValues(alpha: 0.9),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: _kFrameGold.withValues(alpha: 0.9),
            inactiveTrackColor: Colors.white24,
            thumbColor: const Color(0xFFFFF8E1),
            overlayColor: _kFrameGold.withValues(alpha: 0.22),
          ),
          child: Slider(
            semanticFormatterCallback: (v) => '$label ${(v * 100).round()}%',
            value: value,
            min: 0,
            max: 1,
            divisions: 20,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}

class _SettingsPanel extends StatelessWidget {
  const _SettingsPanel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _kPanelBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _kFrameGoldDim.withValues(alpha: 0.9), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: child,
      ),
    );
  }
}
