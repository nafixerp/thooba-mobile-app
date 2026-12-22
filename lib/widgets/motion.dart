import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

abstract final class AppMotion {
  static const quick = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 360);
  static const slow = Duration(milliseconds: 700);
  static const curve = Curves.easeOutCubic;
}

class Reveal extends StatefulWidget {
  const Reveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = const Offset(0, .08),
  });

  final Widget child;
  final Duration delay;
  final Offset offset;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppMotion.slow);
    final curved = CurvedAnimation(parent: _controller, curve: AppMotion.curve);
    _opacity = Tween(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween(begin: widget.offset, end: Offset.zero).animate(curved);
    _start();
  }

  Future<void> _start() async {
    if (widget.delay > Duration.zero) await Future<void>.delayed(widget.delay);
    if (mounted) _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class BrandGlowBackground extends StatefulWidget {
  const BrandGlowBackground({super.key, required this.child});

  final Widget child;

  @override
  State<BrandGlowBackground> createState() => _BrandGlowBackgroundState();
}

class _BrandGlowBackgroundState extends State<BrandGlowBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = reduceMotion ? .5 : _controller.value;
        return DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF210B08), Color(0xFF5A0C04), Color(0xFF190806)],
            ),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -90 + 34 * t,
                top: -110 + 24 * t,
                child: const _Glow(size: 270, opacity: .15),
              ),
              Positioned(
                left: -125 + 32 * (1 - t),
                bottom: -120 + 24 * t,
                child: const _Glow(size: 300, opacity: .09),
              ),
              if (!reduceMotion)
                Positioned(
                  left: 34 + math.sin(t * math.pi) * 28,
                  top: 145,
                  child: const _Glow(size: 8, opacity: .65),
                ),
              Positioned.fill(child: child!),
            ],
          ),
        );
      },
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [
          AppColors.goldLight.withValues(alpha: opacity),
          AppColors.gold.withValues(alpha: 0),
        ],
      ),
    ),
  );
}

class AnimatedTabStage extends StatelessWidget {
  const AnimatedTabStage({
    super.key,
    required this.index,
    required this.children,
  });

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Stack(
    children: List.generate(children.length, (i) {
      final selected = i == index;
      return Offstage(
        offstage: !selected,
        child: TickerMode(
          enabled: selected,
          child: AnimatedOpacity(
            opacity: selected ? 1 : 0,
            duration: AppMotion.medium,
            curve: AppMotion.curve,
            child: AnimatedSlide(
              offset: selected ? Offset.zero : const Offset(.025, 0),
              duration: AppMotion.medium,
              curve: AppMotion.curve,
              child: children[i],
            ),
          ),
        ),
      );
    }),
  );
}
