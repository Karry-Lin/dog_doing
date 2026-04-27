import 'package:dog_doing/features/leaderboard/data/leaderboard_entry.dart';
import 'package:dog_doing/features/leaderboard/data/leaderboard_service.dart';
import 'package:flutter/material.dart';

/// 以彈窗顯示本地排行榜。
///
/// [useRootNavigator] 預設 `false`（與 [showDialog] 常見寫法一致），便於**疊在
/// 其他 `showDialog` 上**（例如從遊戲結束彈窗開榜單、關閉榜單時底層仍在）。
/// 需改掛在根導航器時再改為 `true`。
Future<void> showLeaderboardDialog(
  BuildContext context,
  LeaderboardService service, {
  bool useRootNavigator = false,
}) {
  return showDialog<void>(
    context: context,
    useRootNavigator: useRootNavigator,
    builder: (context) => _LeaderboardDialog(service: service),
  );
}

class _LeaderboardDialog extends StatelessWidget {
  const _LeaderboardDialog({required this.service});

  final LeaderboardService service;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: const Color(0xFF102544).withValues(alpha: 0.95),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '排行榜',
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
              Expanded(
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF0D1F3D), Color(0xFF081222)],
                    ),
                  ),
                  child: LeaderboardListBody(service: service),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 排行榜列表本體（無外框標題列），供彈窗或嵌入使用。
class LeaderboardListBody extends StatelessWidget {
  const LeaderboardListBody({super.key, required this.service});

  final LeaderboardService service;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: LeaderboardService.revision,
      builder: (context, _, __) {
        final rows = service.getEntriesSync();
        if (rows.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                '尚無紀錄，去開一局再回來吧！',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54, fontSize: 16),
              ),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          itemCount: rows.length,
          separatorBuilder: (_, __) => const Divider(height: 1, color: Color(0x22FFFFFF)),
          itemBuilder: (context, i) {
            final e = rows[i];
            final rank = i + 1;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              leading: _RankLeading(rank: rank),
              title: Text(
                '存活 ${formatDurationMs(e.survivalMs)}',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                '殺敵 ${e.killCount}  ·  防疫 ${e.guardHitCount}  ·  ${_dateLabel(e.playedAt)}',
                style: const TextStyle(color: Colors.white54, fontSize: 13),
              ),
            );
          },
        );
      },
    );
  }
}

String _dateLabel(DateTime t) {
  final local = t.toLocal();
  return '${local.year.toString().padLeft(4, '0')}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')} '
      '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

class _RankLeading extends StatelessWidget {
  const _RankLeading({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    if (rank <= 3) {
      return _TopThreeIcon(rank: rank);
    }
    return _RankNumberChip(rank: rank);
  }
}

/// 第 1～3 名以獎盃圖示＋金／銀／銅色區分，避免與單純數字行外觀重複。
class _TopThreeIcon extends StatelessWidget {
  const _TopThreeIcon({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFFFD76A);
    // 僅由 [_RankLeading] 在 rank 1～3 時呼叫
    final (Color bg, Color iconColor, String label) = switch (rank) {
      1 => (gold.withValues(alpha: 0.28), gold, '第 1 名'),
      2 => (
        const Color(0xFF9CA3AF).withValues(alpha: 0.28),
        const Color(0xFFE2E8F0),
        '第 2 名',
      ),
      3 => (
        const Color(0xFFB08D57).withValues(alpha: 0.28),
        const Color(0xFFE8B89A),
        '第 3 名',
      ),
      _ => (const Color(0xFF1E293B), Colors.white54, '名次'),
    };
    return Semantics(
      label: label,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: iconColor.withValues(alpha: 0.5)),
          boxShadow: [
            BoxShadow(
              color: iconColor.withValues(alpha: 0.18),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          Icons.emoji_events_rounded,
          size: 26,
          color: iconColor,
          shadows: [
            Shadow(
              color: iconColor.withValues(alpha: 0.35),
              offset: const Offset(0, 1),
              blurRadius: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _RankNumberChip extends StatelessWidget {
  const _RankNumberChip({required this.rank});

  final int rank;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '第 $rank 名',
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white60.withValues(alpha: 0.35)),
        ),
        child: Text(
          '$rank',
          style: const TextStyle(
            color: Colors.white60,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ),
    );
  }
}
