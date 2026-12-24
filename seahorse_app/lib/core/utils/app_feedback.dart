import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/theme_controller.dart';

/// 统一交互触感与轻提示反馈工具（避免重复叠弹窗与生硬提示）
class AppFeedback {
  static void lightTap() {
    if (!ThemeController.instance.hapticsEnabled) return;
    HapticFeedback.lightImpact();
  }

  static void selection() {
    if (!ThemeController.instance.hapticsEnabled) return;
    HapticFeedback.selectionClick();
  }

  static void mediumImpact() {
    if (!ThemeController.instance.hapticsEnabled) return;
    HapticFeedback.mediumImpact();
  }

  static void showToast(
    BuildContext context,
    String message, {
    Color? backgroundColor,
    IconData? icon,
    Duration duration = const Duration(seconds: 2),
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = backgroundColor ?? (isDark ? const Color(0xFF334155) : const Color(0xFF1E293B));
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
        backgroundColor: bg,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        duration: duration,
        action: action,
      ),
    );
  }

  static void success(BuildContext context, String message, {SnackBarAction? action}) {
    lightTap();
    showToast(
      context,
      message,
      backgroundColor: const Color(0xFF047857),
      icon: Icons.check_circle_outline,
      action: action,
    );
  }

  static void warning(BuildContext context, String message, {SnackBarAction? action}) {
    mediumImpact();
    showToast(
      context,
      message,
      backgroundColor: const Color(0xFFB45309),
      icon: Icons.info_outline,
      duration: const Duration(seconds: 3),
      action: action,
    );
  }

  static void error(BuildContext context, String message, {SnackBarAction? action}) {
    mediumImpact();
    showToast(
      context,
      message,
      backgroundColor: const Color(0xFFDC2626),
      icon: Icons.error_outline,
      duration: const Duration(seconds: 4),
      action: action,
    );
  }
}
