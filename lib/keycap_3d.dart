import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'options.dart';

class BoardThemeStyle {
  final Color outerTop;
  final Color outerBottom;
  final Color outerHighlight;
  final Color outerBorder;
  final Color deckColor;
  final Color deckBorder;
  final Color accentGlow;
  final Color headerIcon;
  final Color handleColor;

  const BoardThemeStyle({
    required this.outerTop,
    required this.outerBottom,
    required this.outerHighlight,
    required this.outerBorder,
    required this.deckColor,
    required this.deckBorder,
    required this.accentGlow,
    required this.headerIcon,
    required this.handleColor,
  });

  static BoardThemeStyle forTheme(KeyboardTheme theme, int side) {
    return switch (theme) {
      KeyboardTheme.neon => BoardThemeStyle(
        outerTop: const Color(0xff141c2e),
        outerBottom: const Color(0xff070a14),
        outerHighlight: side == 0
            ? const Color(0xff38e8ff)
            : const Color(0xffb566ff),
        outerBorder: side == 0
            ? const Color(0xff18b8e6)
            : const Color(0xff8e42f5),
        deckColor: const Color(0xff04070e),
        deckBorder: const Color(0xff101829),
        accentGlow: side == 0
            ? const Color(0xff00e5ff)
            : const Color(0xffa73dff),
        headerIcon: side == 0
            ? const Color(0xff52f2ff)
            : const Color(0xffc98aff),
        handleColor: side == 0
            ? const Color(0xff1ce6ff)
            : const Color(0xffa747ff),
      ),
      KeyboardTheme.pastel => const BoardThemeStyle(
        outerTop: Color(0xffd7c2f0),
        outerBottom: Color(0xff9f83c7),
        outerHighlight: Color(0xfff6ecff),
        outerBorder: Color(0xffb296da),
        deckColor: Color(0xff7f66a8),
        deckBorder: Color(0xff6b5294),
        accentGlow: Color(0xfff5a8d4),
        headerIcon: Color(0xff3b2654),
        handleColor: Color(0xff5b3e7d),
      ),
      KeyboardTheme.retro => const BoardThemeStyle(
        outerTop: Color(0xff6b4530),
        outerBottom: Color(0xff3a2215),
        outerHighlight: Color(0xff96674a),
        outerBorder: Color(0xff4e301f),
        deckColor: Color(0xff26150d),
        deckBorder: Color(0xff1a0e08),
        accentGlow: Color(0xffe06020),
        headerIcon: Color(0xffefe1c6),
        handleColor: Color(0xffd8b982),
      ),
      KeyboardTheme.flat || KeyboardTheme.monochrome => const BoardThemeStyle(
        outerTop: Color(0xff343944),
        outerBottom: Color(0xff1a1d24),
        outerHighlight: Color(0xff5c6373),
        outerBorder: Color(0xff2b2f38),
        deckColor: Color(0xff101217),
        deckBorder: Color(0xff0a0b0e),
        accentGlow: Color(0xffcfd5e0),
        headerIcon: Color(0xffe8e4da),
        handleColor: Color(0xffb7bec9),
      ),
      KeyboardTheme.gaming => BoardThemeStyle(
        outerTop: const Color(0xff232038),
        outerBottom: const Color(0xff0d0c17),
        outerHighlight: const Color(0xff5a4885),
        outerBorder: side == 0
            ? const Color(0xffd928c4)
            : const Color(0xff8e36ff),
        deckColor: const Color(0xff07060f),
        deckBorder: const Color(0xff141124),
        accentGlow: side == 0
            ? const Color(0xffff26d0)
            : const Color(0xff8d33ff),
        headerIcon: side == 0
            ? const Color(0xffff5ee0)
            : const Color(0xffb678ff),
        handleColor: side == 0
            ? const Color(0xffff26d0)
            : const Color(0xff8d33ff),
      ),
    };
  }
}

class KeycapPalette {
  final Color topLight;
  final Color topDark;
  final Color topRim;
  final Color leftWall;
  final Color rightWall;
  final Color bottomSkirtTop;
  final Color bottomSkirtBottom;
  final Color wellColor;
  final Color glowColor;
  final Color textColor;
  final Color pressedTop;
  final Color pressedText;
  final Color? slashColor;
  final double cornerRadius;
  final double topCornerRadius;
  final bool translucentSkirt;
  final bool glossyDome;
  final bool carbonTexture;
  final bool sharpBevel;

  const KeycapPalette({
    required this.topLight,
    required this.topDark,
    required this.topRim,
    required this.leftWall,
    required this.rightWall,
    required this.bottomSkirtTop,
    required this.bottomSkirtBottom,
    required this.wellColor,
    required this.glowColor,
    required this.textColor,
    required this.pressedTop,
    required this.pressedText,
    this.slashColor,
    this.cornerRadius = 8,
    this.topCornerRadius = 6,
    this.translucentSkirt = false,
    this.glossyDome = false,
    this.carbonTexture = false,
    this.sharpBevel = false,
  });

  static KeycapPalette resolve({
    required KeyboardTheme theme,
    required String keyName,
    required int side,
    required int row,
    required int column,
    required int rowLength,
  }) {
    final t = rowLength <= 1
        ? (side == 0 ? 0.0 : 1.0)
        : ((side * 0.52) + (column / max(1, rowLength - 1)) * 0.48)
            .clamp(0.0, 1.0);

    switch (theme) {
      case KeyboardTheme.neon:
        final neonHue = Color.lerp(
          const Color(0xff00f0ff),
          const Color(0xffc038ff),
          t,
        )!;
        final isAccentKey =
            keyName == 'Shift' || keyName == 'Enter' || keyName == 'Space';
        return KeycapPalette(
          topLight: isAccentKey
              ? Color.lerp(const Color(0xff13273d), neonHue, 0.24)!
              : const Color(0xff152438),
          topDark: isAccentKey
              ? Color.lerp(const Color(0xff0a1322), neonHue, 0.14)!
              : const Color(0xff0a111e),
          topRim: Color.lerp(neonHue, Colors.white, 0.45)!,
          leftWall: Color.lerp(const Color(0xff0a1324), neonHue, 0.45)!,
          rightWall: Color.lerp(const Color(0xff080f1c), neonHue, 0.35)!,
          bottomSkirtTop: Color.lerp(const Color(0xff0c192b), neonHue, 0.62)!,
          bottomSkirtBottom: Color.lerp(neonHue, Colors.white, 0.22)!,
          wellColor: const Color(0xff03060c),
          glowColor: neonHue,
          textColor: Colors.white,
          pressedTop: Color.lerp(neonHue, Colors.white, 0.18)!,
          pressedText: const Color(0xff06101c),
          cornerRadius: 8.5,
          topCornerRadius: 6,
          translucentSkirt: true,
        );

      case KeyboardTheme.pastel:
        final Color base;
        if (keyName == 'Space') {
          base = const Color(0xffa9edd1); // soft mint
        } else if (keyName == 'Shift' || keyName == 'Enter') {
          base = const Color(0xfff9b2d3); // bubblegum pink
        } else if (keyName == 'Ctrl' || keyName == 'Win' || keyName == 'Alt') {
          base = const Color(0xffb5dff9); // baby blue
        } else {
          const cycle = [
            Color(0xfff6d8eb), // blush pearl
            Color(0xfff9b7d6), // soft pink
            Color(0xffd7bef8), // lilac
            Color(0xffbae2fa), // sky blue
            Color(0xfff2e4f8), // lavender cream
          ];
          base = cycle[(row * 3 + column + side * 2) % cycle.length];
        }
        return KeycapPalette(
          topLight: Color.lerp(base, Colors.white, 0.42)!,
          topDark: base,
          topRim: Colors.white.withValues(alpha: 0.92),
          leftWall: Color.lerp(base, const Color(0xff6b4d8a), 0.22)!,
          rightWall: Color.lerp(base, const Color(0xff593d75), 0.32)!,
          bottomSkirtTop: Color.lerp(base, const Color(0xff5e3e7a), 0.28)!,
          bottomSkirtBottom: Color.lerp(base, const Color(0xff462b61), 0.46)!,
          wellColor: const Color(0xff664d8f),
          glowColor: Colors.white.withValues(alpha: 0.35),
          textColor: const Color(0xff2c1d3d),
          pressedTop: Color.lerp(base, const Color(0xffd289ff), 0.32)!,
          pressedText: const Color(0xff1e122c),
          cornerRadius: 11,
          topCornerRadius: 8.5,
          glossyDome: true,
        );

      case KeyboardTheme.retro:
        final isOrange =
            keyName == 'Shift' || keyName == 'Enter' || keyName == 'Esc';
        final isTeal =
            keyName == 'Ctrl' ||
            keyName == 'Fn' ||
            keyName == 'Alt' ||
            keyName == 'Win' ||
            keyName == ',' ||
            keyName == '.' ||
            keyName == 'Tab' ||
            keyName == 'Caps' ||
            keyName == 'Back' ||
            keyName == 'Del';
        if (isOrange) {
          return const KeycapPalette(
            topLight: Color(0xfff06e2b),
            topDark: Color(0xffd44d12),
            topRim: Color(0xffffa26b),
            leftWall: Color(0xffb53f0c),
            rightWall: Color(0xff993308),
            bottomSkirtTop: Color(0xff9d3609),
            bottomSkirtBottom: Color(0xff6e2103),
            wellColor: Color(0xff1f110a),
            glowColor: Color(0x00000000),
            textColor: Color(0xfffff8ef),
            pressedTop: Color(0xffff803d),
            pressedText: Color(0xff261206),
            cornerRadius: 7.5,
            topCornerRadius: 5.5,
            sharpBevel: true,
          );
        }
        if (isTeal) {
          return const KeycapPalette(
            topLight: Color(0xff3d8480),
            topDark: Color(0xff2a6361),
            topRim: Color(0xff6db5b0),
            leftWall: Color(0xff235250),
            rightWall: Color(0xff1a403e),
            bottomSkirtTop: Color(0xff1d4644),
            bottomSkirtBottom: Color(0xff112e2d),
            wellColor: Color(0xff1f110a),
            glowColor: Color(0x00000000),
            textColor: Color(0xfff2f8f7),
            pressedTop: Color(0xff52a8a3),
            pressedText: Color(0xff0d2423),
            cornerRadius: 7.5,
            topCornerRadius: 5.5,
            sharpBevel: true,
          );
        }
        return const KeycapPalette(
          topLight: Color(0xfff7ecd4),
          topDark: Color(0xffe3d2b0),
          topRim: Color(0xfffffaf0),
          leftWall: Color(0xffcbb793),
          rightWall: Color(0xffb59f79),
          bottomSkirtTop: Color(0xffbda883),
          bottomSkirtBottom: Color(0xff8f7a58),
          wellColor: Color(0xff1f110a),
          glowColor: Color(0x00000000),
          textColor: Color(0xff2b1f17),
          pressedTop: Color(0xffffe2a8),
          pressedText: Color(0xff1d130d),
          cornerRadius: 7.5,
          topCornerRadius: 5.5,
          sharpBevel: true,
        );

      case KeyboardTheme.flat:
      case KeyboardTheme.monochrome:
        final isLightKey =
            keyName == 'Shift' || keyName == 'Space' || keyName == 'Enter';
        if (isLightKey) {
          return const KeycapPalette(
            topLight: Color(0xfff4f0e8),
            topDark: Color(0xffdfdad0),
            topRim: Color(0xffffffff),
            leftWall: Color(0xffc5c0b5),
            rightWall: Color(0xffa9a397),
            bottomSkirtTop: Color(0xffb2aca0),
            bottomSkirtBottom: Color(0xff847e73),
            wellColor: Color(0xff0c0e12),
            glowColor: Color(0x00000000),
            textColor: Color(0xff1d2026),
            pressedTop: Color(0xffffffff),
            pressedText: Color(0xff111318),
            cornerRadius: 7,
            topCornerRadius: 4.5,
            sharpBevel: true,
          );
        }
        return const KeycapPalette(
          topLight: Color(0xff424854),
          topDark: Color(0xff2c313b),
          topRim: Color(0xff676f80),
          leftWall: Color(0xff252932),
          rightWall: Color(0xff1b1e25),
          bottomSkirtTop: Color(0xff1f232b),
          bottomSkirtBottom: Color(0xff111318),
          wellColor: Color(0xff0b0d11),
          glowColor: Color(0x00000000),
          textColor: Color(0xfff5f7fa),
          pressedTop: Color(0xff5b6374),
          pressedText: Color(0xffffffff),
          cornerRadius: 7,
          topCornerRadius: 4.5,
          sharpBevel: true,
        );

      case KeyboardTheme.gaming:
        final isAccent =
            keyName == 'Shift' || keyName == 'Enter' || keyName == 'Space';
        final underglow = isAccent
            ? const Color(0xffff22d0)
            : Color.lerp(
                const Color(0xffb933ff),
                const Color(0xffff26c9),
                t,
              )!;
        return KeycapPalette(
          topLight: const Color(0xff322e4a),
          topDark: const Color(0xff1d1b2f),
          topRim: isAccent
              ? const Color(0xffff63e1)
              : const Color(0xff6c5a99),
          leftWall: const Color(0xff1c192e),
          rightWall: const Color(0xff131122),
          bottomSkirtTop: Color.lerp(const Color(0xff1a162e), underglow, 0.34)!,
          bottomSkirtBottom: Color.lerp(
            const Color(0xff140f24),
            underglow,
            0.78,
          )!,
          wellColor: const Color(0xff06050d),
          glowColor: underglow,
          textColor: isAccent ? const Color(0xffff4be0) : Colors.white,
          pressedTop: Color.lerp(const Color(0xff3b2358), underglow, 0.45)!,
          pressedText: Colors.white,
          slashColor: isAccent ? const Color(0xffff2ad4) : null,
          cornerRadius: 5,
          topCornerRadius: 3.5,
          carbonTexture: true,
          sharpBevel: true,
        );
    }
  }
}

class Keycap3D extends StatefulWidget {
  final KeycapPalette palette;
  final bool pressed;
  final double unit;
  final double margin;
  final Widget child;

  const Keycap3D({
    super.key,
    required this.palette,
    required this.pressed,
    required this.unit,
    required this.margin,
    required this.child,
  });

  @override
  State<Keycap3D> createState() => _Keycap3DState();
}

class _Keycap3DState extends State<Keycap3D>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _releaseHold;
  DateTime? _pressedAt;

  static const _minVisibleHold = Duration(milliseconds: 95);

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      value: widget.pressed ? 1.0 : 0.0,
    );
  }

  @override
  void didUpdateWidget(Keycap3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pressed == oldWidget.pressed) return;
    if (widget.pressed) {
      _releaseHold?.cancel();
      _pressedAt = DateTime.now();
      _controller.animateTo(
        1.0,
        duration: const Duration(milliseconds: 45),
        curve: Curves.easeOutCubic,
      );
    } else {
      final elapsed = _pressedAt == null
          ? _minVisibleHold
          : DateTime.now().difference(_pressedAt!);
      final remaining = _minVisibleHold - elapsed;
      if (remaining > Duration.zero) {
        _releaseHold?.cancel();
        _releaseHold = Timer(remaining, _animateRelease);
      } else {
        _animateRelease();
      }
    }
  }

  void _animateRelease() {
    if (!mounted || widget.pressed) return;
    _controller.animateTo(
      0.0,
      duration: const Duration(milliseconds: 170),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _releaseHold?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final insetMargin = min(widget.unit * 0.09, widget.margin * 0.8 + 1.0);
    return Padding(
      padding: EdgeInsets.all(insetMargin),
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final p = _controller.value.clamp(0.0, 1.0);
          final sideBevel = (widget.unit * 0.115).clamp(4.0, 7.5);
          final idleTopBevel = (widget.unit * 0.045).clamp(2.0, 3.5);
          final idleBottomSkirt = (widget.unit * 0.21).clamp(7.5, 13.5);
          final travel = idleBottomSkirt * 0.72;
          final topBevel = idleTopBevel + travel * p;
          final bottomSkirt = idleBottomSkirt - travel * p;

          return CustomPaint(
            painter: _Keycap3DPainter(
              palette: widget.palette,
              press: p,
              sideBevel: sideBevel,
              topBevel: topBevel,
              bottomSkirt: bottomSkirt,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                sideBevel + 2,
                topBevel + 1,
                sideBevel + 2,
                bottomSkirt + 1,
              ),
              child: Transform.scale(
                scale: 1.0 - 0.045 * p,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Keycap3DPainter extends CustomPainter {
  final KeycapPalette palette;
  final double press;
  final double sideBevel;
  final double topBevel;
  final double bottomSkirt;

  const _Keycap3DPainter({
    required this.palette,
    required this.press,
    required this.sideBevel,
    required this.topBevel,
    required this.bottomSkirt,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 4 || size.height <= 4) return;
    final fullRect = Offset.zero & size;

    // 1. Recessed dark switch well in the board deck.
    final wellRRect = RRect.fromRectAndRadius(
      fullRect,
      Radius.circular(palette.cornerRadius + 1.5),
    );
    canvas.drawRRect(wellRRect, Paint()..color = palette.wellColor);

    // 2. Base footprint (subtle compression when pressed).
    final shrinkX = 0.7 * press;
    final baseRect = Rect.fromLTRB(
      0.5 + shrinkX,
      0.5 + press * 0.8,
      size.width - 0.5 - shrinkX,
      size.height - 0.5,
    );
    final baseRRect = RRect.fromRectAndRadius(
      baseRect,
      Radius.circular(palette.cornerRadius),
    );

    // 3. Drop shadow & theme underglow (collapses shadow and surges glow on press).
    final shadowBlur = 6.0 * (1.0 - press * 0.75);
    final shadowDy = 3.5 * (1.0 - press * 0.85);
    canvas.drawRRect(
      baseRRect.shift(Offset(0, shadowDy)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.62 * (1.0 - press * 0.45))
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, max(0.5, shadowBlur)),
    );

    if (palette.glowColor.a > 0) {
      final glowAlpha = palette.translucentSkirt
          ? (0.48 + 0.42 * press)
          : (0.34 + 0.48 * press);
      final glowBlur = (palette.translucentSkirt ? 8.0 : 7.0) + 5.0 * press;
      canvas.drawRRect(
        baseRRect.shift(Offset(0, 1.5 - press)),
        Paint()
          ..color = palette.glowColor.withValues(alpha: glowAlpha.clamp(0, 1))
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, glowBlur),
      );
    }

    // 4. Sculpted top face rect (physically moves down as `press` increases).
    final topRect = Rect.fromLTRB(
      baseRect.left + sideBevel,
      baseRect.top + topBevel,
      baseRect.right - sideBevel,
      baseRect.bottom - bottomSkirt,
    );
    if (topRect.width <= 1 || topRect.height <= 1) return;
    final topRRect = RRect.fromRectAndRadius(
      topRect,
      Radius.circular(palette.topCornerRadius),
    );

    // 5. Clip to baseRRect and paint the 4 distinct 3D bevel walls.
    canvas.save();
    canvas.clipRRect(baseRRect);

    // Base fill fallback
    canvas.drawRect(baseRect, Paint()..color = palette.bottomSkirtTop);

    // Top bevel wall
    final topWall = Path()
      ..moveTo(baseRect.left, baseRect.top)
      ..lineTo(baseRect.right, baseRect.top)
      ..lineTo(topRect.right, topRect.top)
      ..lineTo(topRect.left, topRect.top)
      ..close();
    canvas.drawPath(
      topWall,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(palette.topRim, palette.leftWall, 0.25)!,
            palette.leftWall,
          ],
        ).createShader(
          Rect.fromLTRB(baseRect.left, baseRect.top, baseRect.right, topRect.top),
        ),
    );

    // Left bevel wall (catches top-left light)
    final leftWall = Path()
      ..moveTo(baseRect.left, baseRect.top)
      ..lineTo(topRect.left, topRect.top)
      ..lineTo(topRect.left, topRect.bottom)
      ..lineTo(baseRect.left, baseRect.bottom)
      ..close();
    canvas.drawPath(
      leftWall,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.leftWall,
            Color.lerp(palette.leftWall, palette.bottomSkirtBottom, 0.45)!,
          ],
        ).createShader(baseRect),
    );

    // Right bevel wall (darker side shadow)
    final rightWall = Path()
      ..moveTo(topRect.right, topRect.top)
      ..lineTo(baseRect.right, baseRect.top)
      ..lineTo(baseRect.right, baseRect.bottom)
      ..lineTo(topRect.right, topRect.bottom)
      ..close();
    canvas.drawPath(
      rightWall,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.rightWall,
            Color.lerp(palette.rightWall, palette.bottomSkirtBottom, 0.55)!,
          ],
        ).createShader(baseRect),
    );

    // Front / Bottom Skirt (tallest, most prominent 3D depth wall!)
    final bottomWall = Path()
      ..moveTo(topRect.left, topRect.bottom)
      ..lineTo(topRect.right, topRect.bottom)
      ..lineTo(baseRect.right, baseRect.bottom)
      ..lineTo(baseRect.left, baseRect.bottom)
      ..close();
    canvas.drawPath(
      bottomWall,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.bottomSkirtTop,
            palette.bottomSkirtBottom,
          ],
        ).createShader(
          Rect.fromLTRB(
            baseRect.left,
            topRect.bottom,
            baseRect.right,
            baseRect.bottom,
          ),
        ),
    );

    // Crisp diagonal corner bevel creases (key 3D cue for chamfered caps).
    final creaseAlpha = palette.sharpBevel ? 0.34 : 0.16;
    final lightCrease = Paint()
      ..color = Colors.white.withValues(alpha: creaseAlpha)
      ..strokeWidth = 1.0;
    final darkCrease = Paint()
      ..color = Colors.black.withValues(alpha: creaseAlpha + 0.1)
      ..strokeWidth = 1.0;
    // Top-left & bottom-left ridges
    canvas.drawLine(baseRect.topLeft, topRect.topLeft, lightCrease);
    canvas.drawLine(topRect.bottomLeft, baseRect.bottomLeft, lightCrease);
    // Top-right & bottom-right ridges
    canvas.drawLine(baseRect.topRight, topRect.topRight, darkCrease);
    canvas.drawLine(topRect.bottomRight, baseRect.bottomRight, darkCrease);

    // Translucent neon bottom edge highlight band.
    if (palette.translucentSkirt) {
      canvas.drawRRect(
        baseRRect.deflate(0.75),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 + press * 0.8
          ..color = Color.lerp(
            palette.glowColor,
            Colors.white,
            0.35 + press * 0.35,
          )!.withValues(alpha: 0.9),
      );
    }

    // Gaming bottom-right diagonal accent slashes on Shift / Enter / Space.
    if (palette.slashColor != null) {
      final slashPaint = Paint()
        ..color = palette.slashColor!.withValues(alpha: 0.92)
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      final sx = baseRect.right - 14;
      final sy = baseRect.bottom - 3.5;
      canvas.drawLine(Offset(sx, sy), Offset(sx + 6, sy - 6), slashPaint);
      canvas.drawLine(
        Offset(sx - 6, sy),
        Offset(sx, sy - 6),
        slashPaint..strokeWidth = 1.8,
      );
    }

    canvas.restore();

    // 6. Raised Top Face (concave dish or plump glossy dome).
    final topStart = Color.lerp(palette.topLight, palette.pressedTop, press)!;
    final topEnd = Color.lerp(
      palette.topDark,
      Color.lerp(palette.pressedTop, Colors.black, 0.15)!,
      press,
    )!;
    canvas.drawRRect(
      topRRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topStart, topEnd],
        ).createShader(topRect),
    );

    // Subtle concave finger dish shadow (or glossy specular dome for Pastel).
    canvas.save();
    canvas.clipRRect(topRRect);

    if (palette.glossyDome) {
      // Plump pearlescent specular crescent near top of Pastel keycaps.
      final glossRect = Rect.fromLTWH(
        topRect.left + topRect.width * 0.08,
        topRect.top + 1.5,
        topRect.width * 0.84,
        topRect.height * 0.42,
      );
      canvas.drawOval(
        glossRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white.withValues(alpha: 0.52),
              Colors.white.withValues(alpha: 0.0),
            ],
          ).createShader(glossRect),
      );
    } else {
      // Subtle concave dish shading for mechanical sculpted caps.
      canvas.drawOval(
        topRect.deflate(2.5),
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(0.0, 0.15),
            radius: 0.85,
            colors: [
              Colors.black.withValues(alpha: 0.12 + press * 0.06),
              Colors.transparent,
            ],
          ).createShader(topRect),
      );
    }

    // Gaming carbon-fiber diagonal hatch pattern on top face.
    if (palette.carbonTexture) {
      final hatch = Paint()
        ..color = Colors.white.withValues(alpha: 0.045)
        ..strokeWidth = 1.0;
      const step = 5.0;
      for (double x = -topRect.height; x < topRect.width + topRect.height; x += step) {
        canvas.drawLine(
          Offset(topRect.left + x, topRect.top),
          Offset(topRect.left + x - topRect.height, topRect.bottom),
          hatch,
        );
      }
    }

    // Press impact flash across top face so clicks are unmistakably visible.
    if (press > 0.01) {
      canvas.drawRRect(
        topRRect,
        Paint()
          ..color = (palette.glowColor.a > 0 ? palette.glowColor : Colors.white)
              .withValues(alpha: 0.24 * press),
      );
    }

    canvas.restore();

    // 7. Crisp top-face specular rim highlight (stronger along top edge).
    canvas.drawRRect(
      topRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = palette.translucentSkirt ? 1.35 : 1.0
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette.topRim.withValues(alpha: 0.92),
            palette.topRim.withValues(alpha: palette.translucentSkirt ? 0.55 : 0.18),
          ],
        ).createShader(topRect),
    );
  }

  @override
  bool shouldRepaint(_Keycap3DPainter oldDelegate) =>
      oldDelegate.press != press ||
      oldDelegate.palette != palette ||
      oldDelegate.sideBevel != sideBevel ||
      oldDelegate.topBevel != topBevel ||
      oldDelegate.bottomSkirt != bottomSkirt;
}
