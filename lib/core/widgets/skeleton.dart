import 'package:flutter/material.dart';

/// Shimmering placeholder shown while data loads.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHigh;
    final highlight = scheme.surfaceContainerHighest;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (rect) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [base, highlight, base],
            stops: [(t - 0.3).clamp(0, 1), t, (t + 0.3).clamp(0, 1)],
          ).createShader(rect),
          child: child,
        );
      },
    );
  }
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = 8});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// A list of match-tile shaped skeletons.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 8, this.header = true});

  final int count;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: count,
        itemBuilder: (context, i) {
          final showHeader = header && i % 4 == 0;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showHeader) ...[
                  const Row(
                    children: [
                      SkeletonBox(width: 22, height: 22, radius: 4),
                      SizedBox(width: 10),
                      SkeletonBox(width: 140, height: 14),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                const Row(
                  children: [
                    SkeletonBox(width: 40, height: 14),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              SkeletonBox(width: 20, height: 20, radius: 4),
                              SizedBox(width: 8),
                              Expanded(child: SkeletonBox(height: 12)),
                              SizedBox(width: 40),
                            ],
                          ),
                          SizedBox(height: 10),
                          Row(
                            children: [
                              SkeletonBox(width: 20, height: 20, radius: 4),
                              SizedBox(width: 8),
                              Expanded(child: SkeletonBox(height: 12)),
                              SizedBox(width: 60),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 14),
                    SkeletonBox(width: 18, height: 30),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Generic block skeleton for detail pages.
class SkeletonDetail extends StatelessWidget {
  const SkeletonDetail({super.key});

  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: const [
          Center(child: SkeletonBox(width: 84, height: 84, radius: 42)),
          SizedBox(height: 16),
          Center(child: SkeletonBox(width: 180, height: 20)),
          SizedBox(height: 24),
          SkeletonBox(height: 120, radius: 16),
          SizedBox(height: 12),
          SkeletonBox(height: 80, radius: 16),
          SizedBox(height: 12),
          SkeletonBox(height: 160, radius: 16),
        ],
      ),
    );
  }
}
