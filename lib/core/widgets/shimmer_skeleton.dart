import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Layout presets matching each major screen so loading states feel structured
/// instead of showing a blank centered spinner.
enum SkeletonPreset { cards, list, profile, detail, account }

/// Pure-Flutter animated shimmer skeleton with zero third-party packages.
class ShimmerSkeleton extends StatefulWidget {
  const ShimmerSkeleton({
    super.key,
    this.preset = SkeletonPreset.cards,
  });

  final SkeletonPreset preset;

  @override
  State<ShimmerSkeleton> createState() => _ShimmerSkeletonState();
}

class _ShimmerSkeletonState extends State<ShimmerSkeleton>
    with SingleTickerProviderStateMixin {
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
    final isDark = AppTheme.isDark(context);
    final baseColor =
        isDark ? const Color(0xFF1B2740) : const Color(0xFFE5EAF2);
    final highlightColor =
        isDark ? const Color(0xFF283859) : const Color(0xFFF3F6FA);

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = -1.2 + (_controller.value * 2.4);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 0.6, -0.2),
            end: Alignment(slide + 0.6, 0.2),
            colors: <Color>[baseColor, highlightColor, baseColor],
            stops: const <double>[0.1, 0.5, 0.9],
          ).createShader(bounds),
          child: child,
        );
      },
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: switch (widget.preset) {
          SkeletonPreset.cards => _CardsPlaceholder(color: baseColor),
          SkeletonPreset.list => _ListPlaceholder(color: baseColor),
          SkeletonPreset.profile => _ProfilePlaceholder(color: baseColor),
          SkeletonPreset.detail => _DetailPlaceholder(color: baseColor),
          SkeletonPreset.account => _AccountPlaceholder(color: baseColor),
        },
      ),
    );
  }
}

class _Bone extends StatelessWidget {
  const _Bone({
    required this.color,
    this.width,
    this.height = 14,
    this.radius = 8,
  });

  final Color color;
  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

class _CardsPlaceholder extends StatelessWidget {
  const _CardsPlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List<Widget>.generate(
        3,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: index == 2 ? 0 : 12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.borderColor(context)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Bone(color: color, height: 84, radius: 12),
                const SizedBox(height: 12),
                _Bone(color: color, width: 190, height: 16),
                const SizedBox(height: 8),
                _Bone(color: color, width: 130, height: 12),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    _Bone(color: color, width: 76, height: 24, radius: 999),
                    const SizedBox(width: 8),
                    _Bone(color: color, width: 92, height: 24, radius: 999),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ListPlaceholder extends StatelessWidget {
  const _ListPlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List<Widget>.generate(
        6,
        (index) => Padding(
          padding: EdgeInsets.only(bottom: index == 5 ? 0 : 10),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.borderColor(context)),
            ),
            child: Row(
              children: <Widget>[
                _Bone(color: color, width: 48, height: 48, radius: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _Bone(color: color, width: 150, height: 15),
                      const SizedBox(height: 8),
                      _Bone(color: color, width: 110, height: 12),
                    ],
                  ),
                ),
                _Bone(color: color, width: 46, height: 24, radius: 999),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfilePlaceholder extends StatelessWidget {
  const _ProfilePlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.borderColor(context)),
          ),
          child: Row(
            children: <Widget>[
              _Bone(color: color, width: 72, height: 72, radius: 36),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _Bone(color: color, width: 170, height: 18),
                    const SizedBox(height: 8),
                    _Bone(color: color, width: 120, height: 13),
                    const SizedBox(height: 8),
                    _Bone(color: color, width: 90, height: 22, radius: 999),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Bone(color: color, height: 44, radius: 12),
        const SizedBox(height: 12),
        _Bone(color: color, height: 92, radius: 16),
        const SizedBox(height: 12),
        _Bone(color: color, height: 110, radius: 16),
        const SizedBox(height: 12),
        _Bone(color: color, height: 150, radius: 16),
      ],
    );
  }
}

class _DetailPlaceholder extends StatelessWidget {
  const _DetailPlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Bone(color: color, height: 144, radius: 16),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(child: _Bone(color: color, height: 34, radius: 999)),
            const SizedBox(width: 8),
            Expanded(child: _Bone(color: color, height: 34, radius: 999)),
            const SizedBox(width: 8),
            Expanded(child: _Bone(color: color, height: 34, radius: 999)),
          ],
        ),
        const SizedBox(height: 14),
        _Bone(color: color, height: 78, radius: 14),
        const SizedBox(height: 10),
        _Bone(color: color, height: 78, radius: 14),
        const SizedBox(height: 10),
        _Bone(color: color, height: 78, radius: 14),
      ],
    );
  }
}

class _AccountPlaceholder extends StatelessWidget {
  const _AccountPlaceholder({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Bone(color: color, height: 140, radius: 16),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            _Bone(color: color, width: 70, height: 34, radius: 999),
            const SizedBox(width: 8),
            _Bone(color: color, width: 92, height: 34, radius: 999),
            const SizedBox(width: 8),
            _Bone(color: color, width: 76, height: 34, radius: 999),
          ],
        ),
        const SizedBox(height: 12),
        _Bone(color: color, height: 72, radius: 14),
        const SizedBox(height: 10),
        _Bone(color: color, height: 72, radius: 14),
        const SizedBox(height: 10),
        _Bone(color: color, height: 72, radius: 14),
      ],
    );
  }
}
