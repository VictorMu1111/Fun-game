import 'package:material_ui/material_ui.dart';

import '../data/models.dart';

/// 玩法說明（四款遊戲共用一個頁面，依 gameId 顯示不同內容）。
class RulesPage extends StatelessWidget {
  const RulesPage({super.key, required this.gameId});

  final GameId gameId;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String howTitle = switch (gameId) {
      GameId.nonogram => '🧩 怎麼玩數織',
      GameId.minesweeper => '💣 怎麼玩踩地雷',
      GameId.game2048 => '🔢 怎麼玩 2048',
      GameId.match3 => '💎 怎麼玩寶石消消樂',
    };
    final String howBody = switch (gameId) {
      GameId.nonogram =>
        '每一行、每一列旁邊的數字，代表「連續塗黑的格數」。\n'
            '例如「3 1」表示：先連續塗 3 格、至少空 1 格、再塗 1 格。\n'
            '把所有該塗黑的格子找出來，完成後會浮現一張對稱圖案。',
      GameId.minesweeper =>
        '翻開格子會出現數字，代表周圍 8 格中有幾顆地雷。\n'
            '用數字推理出安全格與地雷位置，把所有安全格翻開就過關。\n'
            '開局會自動翻開中央 3×3 安全區，不用擔心第一下就踩雷。',
      GameId.game2048 =>
        '在盤面上滑動，所有方塊會往同一方向移動；'
            '兩個相同數字碰在一起會合併成兩倍。\n'
            '每次有效移動都會多一個 2 或 4；盤面塞滿且無法合併就結束。\n'
            '合出目標方塊（經典模式是 2048）即過關。',
      GameId.match3 =>
        '點選兩顆相鄰的寶石交換位置，讓三個以上同色寶石連成一線即可消除。\n'
            '消除後上方寶石會落下，可能產生連鎖；步數用完前達成關卡目標就過關。\n'
            '戰役模式的關卡會加入收集指定寶石與清除果凍格等目標。\n'
            '困難與極限模式還有岩石和怪獸：岩石不能交換、會擋住掉落；'
            '在怪獸旁邊消除寶石可以累積傷害，打倒怪獸有額外分數。',
    };
    final String controls = switch (gameId) {
      GameId.nonogram =>
        '• 點一下格子：塗黑／取消（或打叉／取消）。\n'
            '• 按住拖曳：連續塗同一種工具。\n'
            '• 長按格子：快速打叉。\n'
            '• 底部工具列：填色／打叉切換、復原、重做、提示、檢查。',
      GameId.minesweeper =>
        '• 點擊未翻開的格子：翻開。\n'
            '• 長按格子：插旗／取消旗子。\n'
            '• 開啟「插旗模式」：點擊格子即插旗，適合手機操作。\n'
            '• 點擊已翻開的數字：若周圍旗子數等於數字，會自動翻開其他鄰格。\n'
            '• 盤面可用雙指縮放，高級 30 欄也看得清楚。',
      GameId.game2048 =>
        '• 在盤面上下左右滑動，或使用底部的方向鍵。\n'
            '• 只有會改變盤面的移動才會生成新方塊。\n'
            '• 右上角可暫停；選單可以重新開始或查看紀錄。',
      GameId.match3 =>
        '• 先點一顆寶石，再點相鄰的一顆交換。\n'
            '• 無法連成三個的交換會自動換回來，不扣步數。\n'
            '• 4 顆直線會生成火箭（清整排或整列）、5 顆生成彩虹寶石、'
            'L／T 形會生成炸彈。\n'
            '• 特殊寶石互相交換，或與彩虹寶石交換，會產生更大的效果。\n'
            '• 既有特殊寶石如果剛好被湊進新的 4／5 連，會先觸發它原本的'
            '整條消除，再一起結算獎勵。\n'
            '• 岩石與怪獸佔住的格子不能交換；怪獸周圍的消除會扣牠的血。',
    };
    final String scoring = switch (gameId) {
      GameId.nonogram || GameId.minesweeper =>
        '基礎分（依難度）＋ 時間獎勵 − 提示扣分 − 錯誤扣分，最低 10 分。\n'
            '• 時間獎勵：在目標時間內完成，最多再拿基礎分的一半。\n'
            '• 提示：每次 −50 分（每局最多 3 次）。\n'
            '• 數織檢查到錯誤：每格 −20 分（不檢查就不扣，但可能做不完）。\n'
            '• 踩地雷踩到地雷：不計分，但會列入勝率統計。',
      GameId.game2048 =>
        '分數就是每次合併後的新方塊數值加總：\n'
            '• 2＋2 合併成 4，得 4 分；4＋4 合併成 8，得 8 分，依此類推。\n'
            '• 沒有時間限制，但每局都會記錄完成時間。\n'
            '• 達到目標方塊即過關；盤面無法再移動則失敗（列入勝率統計）。',
      GameId.match3 =>
        '• 每消除一顆寶石 10 分，連鎖次數越高倍率越高。\n'
            '• 特殊寶石消除有額外加分；果凍格與收集目標會一起計算。\n'
            '• 在怪獸旁邊每消除一顆寶石累積 1 點傷害；'
            '打倒 3 擊或 5 擊怪獸可獲得該關的怪獸獎勵分。\n'
            '• 步數用完前同時達成「分數、收集、果凍」所有目標即過關。\n'
            '• 盤面沒有合法交換時會自動重排，不扣步數。',
    };
    final String tips = switch (gameId) {
      GameId.nonogram =>
        '• 先從「數字很大、接近盤面長度」的行列開始。\n'
            '• 盤面每 5 格有比較粗的線，方便定位。\n'
            '• 不確定的格子先打叉，減少可能性。\n'
            '• 每道題都經過唯一解驗證，不用擔心答案不唯一。',
      GameId.minesweeper =>
        '• 數字 1 的角落格，常常可以馬上找到地雷。\n'
            '• 先處理數字密集的區域，再往外推。\n'
            '• 不確定時先插旗，不要亂翻。\n'
            '• 每局都經過「不用猜」驗證（若顯示提示則代表備援棋盤）。',
      GameId.game2048 =>
        '• 把最大的數字固定在一個角落，不要任意移動它。\n'
            '• 盡量維持一排遞減的方塊，讓合併有空間。\n'
            '• 盤面快滿時，先清出一個方向再繼續合併。\n'
            '• 不要急著往上滑，先想好下一步會生成什麼空間。',
      GameId.match3 =>
        '• 優先找 4 連與 5 連，特殊寶石比單次消除更有價值。\n'
            '• 先觀察落下後可能的連鎖，再決定交換位置。\n'
            '• 果凍格要實際消除上面的寶石才會清掉。\n'
            '• 怪獸旁邊的消除次數會累積；用火箭或炸彈掃過怪獸周圍最有效率。\n'
            '• 卡住時不用擔心，盤面會自動重排。',
    };
    return Scaffold(
      appBar: AppBar(title: Text('${gameId.label} · 玩法說明')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          _section(theme, howTitle, howBody),
          _section(theme, '👆 操作方式', controls),
          _section(theme, '⏱️ 計分方式', scoring),
          _section(
            theme,
            '👨‍👩‍👧‍👦 每日家人挑戰',
            '每天四款遊戲各有一道「每日挑戰」，用日期當種子產生題目。\n'
                '家人各自用自己的手機，選同一天、同一款遊戲，題目會完全相同'
                '（需同一個 App 版本）；'
                '分數與時間會記錄在各自的名字下，回到家用「今日成績」一起比。\n'
                '每日挑戰完全離線，不需要網路、也不需要帳號。',
          ),
          _section(theme, '💡 小技巧', tips),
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
