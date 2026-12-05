import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// 玩法說明（兩款遊戲共用一個頁面，依 gameId 顯示不同內容）。
class RulesPage extends StatelessWidget {
  const RulesPage({super.key, required this.gameId});

  final GameId gameId;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool nonogram = gameId == GameId.nonogram;
    return Scaffold(
      appBar: AppBar(title: Text('${gameId.label} · 玩法說明')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          _section(
            theme,
            nonogram ? '🧩 怎麼玩數織' : '💣 怎麼玩踩地雷',
            nonogram
                ? '每一行、每一列旁邊的數字，代表「連續塗黑的格數」。\n'
                    '例如「3 1」表示：先連續塗 3 格、至少空 1 格、再塗 1 格。\n'
                    '把所有該塗黑的格子找出來，完成後會浮現一張對稱圖案。'
                : '翻開格子會出現數字，代表周圍 8 格中有幾顆地雷。\n'
                    '用數字推理出安全格與地雷位置，把所有安全格翻開就過關。\n'
                    '開局會自動翻開中央 3×3 安全區，不用擔心第一下就踩雷。',
          ),
          _section(
            theme,
            '👆 操作方式',
            nonogram
                ? '• 點一下格子：塗黑／取消（或打叉／取消）。\n'
                    '• 按住拖曳：連續塗同一種工具。\n'
                    '• 長按格子：快速打叉。\n'
                    '• 底部工具列：填色／打叉切換、復原、重做、提示、檢查。'
                : '• 點擊未翻開的格子：翻開。\n'
                    '• 長按格子：插旗／取消旗子。\n'
                    '• 開啟「插旗模式」：點擊格子即插旗，適合手機操作。\n'
                    '• 點擊已翻開的數字：若周圍旗子數等於數字，會自動翻開其他鄰格。\n'
                    '• 盤面可用雙指縮放，高級 30 欄也看得清楚。',
          ),
          _section(
            theme,
            '⏱️ 計分方式',
            '基礎分（依難度）＋ 時間獎勵 − 提示扣分 − 錯誤扣分，最低 10 分。\n'
                '• 時間獎勵：在目標時間內完成，最多再拿基礎分的一半。\n'
                '• 提示：每次 −50 分（每局最多 3 次）。\n'
                '• 數織檢查到錯誤：每格 −20 分（不檢查就不扣，但可能做不完）。\n'
                '• 踩地雷踩到地雷：不計分，但會列入勝率統計。',
          ),
          _section(
            theme,
            '👨‍👩‍👧‍👦 每日家人挑戰',
            '每天兩種遊戲各有一道「每日挑戰」，用日期當種子產生題目。\n'
                '家人各自用自己的手機，選同一天、同一款遊戲，題目會完全相同'
                '（需同一個 App 版本）；'
                '分數與時間會記錄在各自的名字下，回到家用「今日成績」一起比。\n'
                '每日挑戰完全離線，不需要網路、也不需要帳號。',
          ),
          _section(
            theme,
            '💡 小技巧',
            nonogram
                ? '• 先從「數字很大、接近盤面長度」的行列開始。\n'
                    '• 盤面每 5 格有比較粗的線，方便定位。\n'
                    '• 不確定的格子先打叉，減少可能性。\n'
                    '• 每道題都經過唯一解驗證，不用擔心答案不唯一。'
                : '• 數字 1 的角落格，常常可以馬上找到地雷。\n'
                    '• 先處理數字密集的區域，再往外推。\n'
                    '• 不確定時先插旗，不要亂翻。\n'
                    '• 每局都經過「不用猜」驗證（若顯示提示則代表備援棋盤）。',
          ),
          _section(
            theme,
            '🔒 隱私',
            '這個 App 完全離線：沒有網路權限、沒有廣告、沒有分析工具，'
                '所有紀錄只存在這台手機的本地儲存空間。'
                '移除 App 時，紀錄也會一起消失。',
          ),
        ],
      ),
    );
  }

  Widget _section(ThemeData theme, String title, String body) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              body,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}
