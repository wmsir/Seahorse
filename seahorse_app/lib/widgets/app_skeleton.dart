import 'package:flutter/material.dart';

/// 轻量呼吸脉冲骨架屏组件（支持深浅色模式与系统减弱动态效果）
class AppSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const AppSkeletonBox({
    Key? key,
    this.width,
    required this.height,
    this.borderRadius = 10,
  }) : super(key: key);

  @override
  State<AppSkeletonBox> createState() => _AppSkeletonBoxState();
}

class _AppSkeletonBoxState extends State<AppSkeletonBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final disableAnimations = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final baseColor = isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final hiColor = isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9);

    if (disableAnimations) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: Color.lerp(baseColor, hiColor, _controller.value),
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}

/// 卡片骨架占位（列表/网格加载过渡，消除加载期闪现 0 元或空白抖动）
class AppSkeletonCard extends StatelessWidget {
  final double height;

  const AppSkeletonCard({Key? key, this.height = 112}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: height,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              AppSkeletonBox(width: 44, height: 18, borderRadius: 6),
              SizedBox(width: 8),
              Expanded(child: AppSkeletonBox(height: 16, borderRadius: 6)),
              SizedBox(width: 24),
              AppSkeletonBox(width: 56, height: 22, borderRadius: 11),
            ],
          ),
          AppSkeletonBox(width: 180, height: 12, borderRadius: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              AppSkeletonBox(width: 96, height: 20, borderRadius: 6),
              AppSkeletonBox(width: 76, height: 30, borderRadius: 10),
            ],
          ),
        ],
      ),
    );
  }
}
