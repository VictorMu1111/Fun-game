import 'package:material_ui/material_ui.dart';

/// 顯示「載入中」對話框，執行 [task] 後自動關閉。
///
/// 題目生成放在 Isolate 裡跑，避免大盤面卡住畫面。
Future<T> runWithLoading<T>({
  required BuildContext context,
  required String message,
  required Future<T> Function() task,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) => PopScope(
      canPop: false,
      child: AlertDialog(
        content: Row(
          children: <Widget>[
            const SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 20),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    ),
  );
  navigator.push(route);
  await Future<void>.delayed(const Duration(milliseconds: 60));
  try {
    return await task();
  } finally {
    if (route.isActive) navigator.removeRoute(route);
  }
}
