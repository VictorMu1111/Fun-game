# 益智離線版（Brain Games Offline）

給家人一起玩的 Android 益智遊戲合集，**完全離線**：沒有網路權限、沒有廣告、沒有帳號、沒有追蹤。所有紀錄只存在手機本機。

## 下載 APK

- [brain-games-v1.0.0-arm64.apk](https://github.com/VictorMu1111/Fun-game/releases/download/v1.0.0/brain-games-v1.0.0-arm64.apk)（arm64，約 18 MB）
- [所有 Releases](https://github.com/VictorMu1111/Fun-game/releases)

> Repo 目前是 Private；家人需先被加入 collaborator 才能下載。APK 使用 debug 簽章，適合側載安裝。

目前包含兩款遊戲：

| 遊戲 | 內容 | 難度 |
| --- | --- | --- |
| 🧩 數織（Nonogram） | 依行列提示塗黑格子，完成後浮現對稱圖案 | 5×5、10×10、15×15、20×20 |
| 💣 踩地雷（Minesweeper） | 用數字推理找出地雷，開局自動翻開中央 3×3 安全區 | 9×9／10 雷、16×16／40 雷、16×30／99 雷 |

## 主要功能

- **每日家人挑戰**：用日期當亂數種子，家人各自用自己的手機選同一天，題目完全相同；分數與時間分別記錄，回家用「今日成績」一起比。整個流程離線，不需要伺服器。
- **多玩家**：可新增家人、改名、切換顏色；紀錄與每日完成狀態依玩家分開。
- **數織品質保證**：每道題目都由求解器驗證**唯一解**，並依需要的推理深度分級；完成圖自動收藏到「圖鑑」。
- **踩地雷品質保證**：生成時用邏輯求解器驗證**不用猜**（基本規則＋子集規則＋全域地雷數）；若真的找不到，會標示「此局未通過不用猜驗證」並提供提示。
- **自動存檔**：離開或切到背景會暫停並存檔，下次可以接續；每款遊戲各保留一份未完成進度。
- **紀錄板**：Top 10、最高分、最快時間、平均時間；踩地雷另有勝率、勝／敗、連勝與最佳連勝。
- **計分**：基礎分（依難度）＋時間獎勵 − 提示×50 − 錯誤×20，最低 10 分。
- **操作友善**：數織支援點擊、拖曳連續塗色、長按打叉、復原／重做、檢查錯誤；踩地雷支援長按插旗、插旗模式、點數字自動連開。
- **深色模式、震動與音效開關**。

## 專案結構

```
lib/
  main.dart                  App 入口與主題切換
  core/
    theme.dart               Material 3 主題、玩家色票
    formats.dart             時間／日期格式
  data/
    models.dart              GameId、GameRecord、StatsSummary、Profile、GalleryEntry、AttemptStats
    storage.dart             SharedPreferences 本機儲存（紀錄、存檔、圖鑑、玩家、設定）
  engine/
    scoring.dart             共用計分公式
    daily.dart               每日挑戰種子（日期 → 整數）
    nonogram/
      difficulty.dart        盤面大小、基礎分、目標時間、允許推理深度
      nonogram_solver.dart   位元遮罩行列求解器（唯一解驗證、技巧分級）
      nonogram_generator.dart 對稱圖案生成、唯一解驗證、同 seed 同題
      nonogram_game.dart     盤面狀態、提示、檢查、復原、計分、存檔
    minesweeper/
      difficulty.dart
      minesweeper_solver.dart 不用猜驗證（基本／子集／全域規則）
      minesweeper_generator.dart 安全區埋雷、重試到不用猜、同 seed 同盤
      minesweeper_game.dart  翻格、連鎖、插旗、數字連開、提示、勝負、存檔
  ui/
    home_page.dart           每日挑戰、遊戲入口、玩家切換
    game_hub_page.dart       難度選擇、繼續上一局、紀錄／規則／圖鑑入口
    nonogram_page.dart       數織遊戲頁與結果結算
    minesweeper_page.dart    踩地雷遊戲頁與結果結算
    records_page.dart        各難度紀錄與統計
    gallery_page.dart        數織圖鑑
    rules_page.dart          玩法說明
    settings_page.dart       主題、震動／音效、玩家、資料清除、隱私
    profile_sheet.dart       玩家切換／新增、今日家人成績
    puzzle_loader.dart       在 Isolate 產生題目（避免大盤面卡 UI）
    widgets/                 數織盤面、踩地雷盤面、完成圖縮圖、載入對話框
test/                        37 個單元／元件測試
tool/                        生成器效能與正確性驗證腳本
```

## 開發指令

此環境的 Flutter 與 JDK 不在 PATH 上：

```bash
export JAVA_HOME="$HOME/development/jdk-17.0.21+9/Contents/Home"
export PATH="$JAVA_HOME/bin:$HOME/development/flutter/bin:$PATH"
export ANDROID_HOME="$HOME/Library/Android/sdk"
```

```bash
flutter pub get
flutter analyze          # 0 issues
flutter test             # 全部測試

# 壓力測試生成器（可加大數量）
flutter test --dart-define=NONOGRAM_TEST_COUNT=20 test/nonogram_solver_test.dart

# 建置 arm64 release APK（個人側載用，目前用 debug key 簽署）
flutter build apk --release --target-platform android-arm64
```

APK 產出位置：`build/app/outputs/flutter-apk/app-release.apk`

### 驗證沒有網路權限

```bash
"$HOME/Library/Android/sdk/build-tools/36.0.0/aapt2" dump permissions \
  build/app/outputs/flutter-apk/app-release.apk
```

## 設計說明

- **數織求解器**：每一條線預先列出所有符合提示的塗法（位元遮罩），用佇列做行列約束傳播；卡住時挑「可能性最少」的線分支，並用 trail 回滾。`solve(maxSolutions: 2)` 可驗證唯一解。生成器只接受唯一解、且推理深度在難度允許範圍內的題目；同一個 seed 一定產生同一道題。
- **踩地雷「不用猜」**：模擬人類已知資訊（已翻開數字、旗子）反覆套用三種規則，直到沒有新資訊；能翻開所有安全格才算通過。生成器先保留開局 3×3 安全區，再隨機埋雷並重試；同一個 seed 一定產生同一盤。
- **每日挑戰**：`DailyChallenge.seedFor(date)`（例如 2026-12-05 → 20261205）餵給生成器。只要 App 版本相同，家人的題目／棋盤就會相同。
- **儲存**：SharedPreferences 搭配 JSON；數織圖鑑用 base64 包裝的 1-bit 點陣圖，避免體積過大。紀錄最多保留 600 筆、圖鑑 150 張。

## 注意事項

- Release APK 目前沿用 Flutter 範本的 **debug 簽章**，適合家人側載安裝；若要上架或長期更新，請建立自己的 keystore 並修改 `android/app/build.gradle.kts` 的 `signingConfig`。
- 每日挑戰的「同題」保證建立在**同一個 App 版本**上；若未來修改生成演算法，不同版本可能產生不同題目。
- 移除 App 會一併清除所有本機紀錄（沒有雲端備份）。

## 版本控制

GitHub：<https://github.com/VictorMu1111/Fun-game>

```bash
git clone https://github.com/VictorMu1111/Fun-game.git
cd Fun-game
flutter pub get
flutter run
```

## 授權

家庭自用專案，未特別指定授權。
