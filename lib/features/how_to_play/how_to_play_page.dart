import 'package:flutter/material.dart';

/// 以彈窗顯示遊戲說明。
Future<void> showHowToPlayDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => const _HowToPlayDialog(),
  );
}

class _HowToPlayDialog extends StatelessWidget {
  const _HowToPlayDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.82,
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
                          '遊戲說明',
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
                  child: const _HowToPlayScrollContent(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HowToPlayScrollContent extends StatelessWidget {
  const _HowToPlayScrollContent();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      children: const [
        _Headline('目標'),
        _Body('在 5 條命用盡前盡量延長「存活時間」'),
        _Body('敵人會隨存活時間變多、變難，記得要小心應對'),
        SizedBox(height: 20),
        _Headline('操作'),
        _Body('畫面右下半區是「我的刀」攻擊、左下半區是「我的盾」防疫'),
        _Bullet('我的刀（右）：砍殺位於斬殺線上的敵人'),
        _Bullet('我的盾（左）：防疫斬殺線上的冠狀病毒'),
        SizedBox(height: 20),
        _Headline('命數與失敗'),
        _Body('任何敵人或病毒碰到我的刀盾時會扣命，命歸零即遊戲結束'),
        SizedBox(height: 20),
        _Headline('早按與冷卻'),
        _Body('在敵人或病毒尚未到達斬殺線就按刀或盾，不會因「太早」而扣命，但該按鍵會進入短暫冷卻會有一瞬間按鍵無法使用'),
        SizedBox(height: 20),
        _Headline('特殊事件'),
        _Body('每隔一段時間可能發生特殊事件，請小心應對'),
        SizedBox(height: 20),
        _Headline('排行榜'),
        _Body('可以查看歷史前十名的排行紀錄'),
      ],
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline(this.t);

  final String t;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        t,
        style: const TextStyle(
          color: Color(0xFFFFD76A),
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.t);

  final String t;

  @override
  Widget build(BuildContext context) {
    return Text(
      t,
      style: const TextStyle(color: Colors.white70, height: 1.45, fontSize: 15),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.t);

  final String t;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('· ', style: TextStyle(color: Color(0xFF7EB6FF), fontSize: 15, height: 1.45)),
          Expanded(
            child: Text(
              t,
              style: const TextStyle(color: Colors.white70, height: 1.45, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
