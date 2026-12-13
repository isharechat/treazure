/// 原创守护者「芽芽（YaYa）」矢量插画与同步落定轻动效组件。
///
/// 忠实还原 SHARE-16 交付的 3 张 SVG（17-18 个轻量矢量节点）与
/// `treazure_sync_settle.lottie.json`（320ms 弹簧对勾印章）。
/// 约束：插画绝不压在金额、账单行、键盘与确认按钮上，只用于空白处或状态提示区。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/treazure_theme.dart';

enum YayaScene { restoreBanner, epochAlign, rescueHeal, calmEmpty }

class YayaGuardIllustration extends StatelessWidget {
  const YayaGuardIllustration({
    super.key,
    required this.scene,
    this.width = 120,
    this.height = 90,
  });

  final YayaScene scene;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return SizedBox(
      width: width,
      height: height,
      child: CustomPaint(
        painter: _YayaPainter(scene: scene, theme: t),
      ),
    );
  }
}

class _YayaPainter extends CustomPainter {
  _YayaPainter({required this.scene, required this.theme});

  final YayaScene scene;
  final TreazureTheme theme;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = const Color(0xFF3A2416);
    final creamBody = const Color(0xFFFFF8E2);
    final mint = const Color(0xFF9EE093);
    final mintInk = const Color(0xFF2D6728);
    final coral = const Color(0xFFF4978E);
    final coralSoft = const Color(0xFFFDE2DF);
    final coralInk = const Color(0xFF8A251E);
    final lavenderSoft = const Color(0xFFD0C7FC);
    final butter = const Color(0xFFFFF4BD);
    final sky = const Color(0xFF84CCE0);

    final vbW = scene == YayaScene.epochAlign ? 180.0 : 160.0;
    const vbH = 120.0;
    final sx = size.width / vbW;
    final sy = size.height / vbH;
    final scale = sx < sy ? sx : sy;
    final dx = (size.width - vbW * scale) / 2;
    final dy = (size.height - vbH * scale) / 2;

    canvas.save();
    canvas.translate(dx, dy);
    canvas.scale(scale, scale);

    final shadowFill = Paint()..color = ink;
    final groundShadow = Paint()..color = ink.withValues(alpha: 0.16);
    final stroke3 = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final stroke25 = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (scene) {
      case YayaScene.restoreBanner:
        canvas.drawOval(const Rect.fromLTWH(38, 101, 88, 14), groundShadow);
        _drawShield(canvas, 114, 34, shadowFill, null);
        _drawShield(
          canvas,
          111,
          31,
          Paint()..color = lavenderSoft,
          stroke3,
        );
        final check = Path()
          ..moveTo(102, 67)
          ..lineTo(109, 74)
          ..lineTo(122, 59);
        canvas.drawPath(
          check,
          Paint()
            ..color = mintInk
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
        _drawSpirit(canvas, 59, 71, 32, 30, ink, creamBody, mint, coral);
        // 放大镜（只读预览）
        canvas.drawCircle(
          const Offset(30, 84),
          12,
          Paint()..color = sky.withValues(alpha: 0.45),
        );
        canvas.drawCircle(const Offset(30, 84), 12, stroke3);
        canvas.drawLine(
          const Offset(21, 93),
          const Offset(14, 100),
          stroke3..strokeWidth = 4,
        );
      case YayaScene.epochAlign:
        canvas.drawOval(const Rect.fromLTWH(36, 102, 108, 14), groundShadow);
        // 左侧本地未同步笔记本
        _drawBookCard(canvas, 17, 29, butter, ink, shadowFill, stroke3, true);
        // 右侧云端快照笔记本
        _drawBookCard(
          canvas,
          117,
          29,
          lavenderSoft,
          ink,
          shadowFill,
          stroke3,
          false,
        );
        _drawSpirit(canvas, 89, 71, 28, 26, ink, creamBody, mint, coral);
      case YayaScene.rescueHeal:
        canvas.drawOval(const Rect.fromLTWH(34, 102, 92, 14), groundShadow);
        _drawStar(canvas, 26, 39, 9, butter, stroke25);
        _drawStar(canvas, 134, 31, 7, mint, stroke25);
        _drawSpirit(canvas, 63, 69, 30, 28, ink, creamBody, mint, coral);
        // 急救导出盒
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(97, 61, 44, 36),
            const Radius.circular(10),
          ),
          shadowFill,
        );
        final boxRect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(94, 58, 44, 36),
          const Radius.circular(10),
        );
        canvas.drawRRect(boxRect, Paint()..color = coralSoft);
        canvas.drawRRect(boxRect, stroke3);
        final handle = Path()
          ..moveTo(108, 58)
          ..lineTo(108, 50)
          ..lineTo(124, 50)
          ..lineTo(124, 58);
        canvas.drawPath(handle, stroke25);
        final plusPaint = Paint()
          ..color = coralInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(const Offset(116, 68), const Offset(116, 84), plusPaint);
        canvas.drawLine(const Offset(108, 76), const Offset(124, 76), plusPaint);
      case YayaScene.calmEmpty:
        canvas.drawOval(const Rect.fromLTWH(36, 102, 88, 14), groundShadow);
        _drawStar(canvas, 128, 34, 8, butter, stroke25);
        _drawSpirit(canvas, 80, 69, 32, 30, ink, creamBody, mint, coral);
    }

    canvas.restore();
  }

  void _drawShield(
    Canvas canvas,
    double cx,
    double top,
    Paint fill,
    Paint? stroke,
  ) {
    final p = Path()
      ..moveTo(cx, top)
      ..lineTo(cx + 30, top + 10)
      ..lineTo(cx + 30, top + 36)
      ..cubicTo(cx + 30, top + 54, cx + 17, top + 66, cx, top + 72)
      ..cubicTo(cx - 17, top + 66, cx - 30, top + 54, cx - 30, top + 36)
      ..lineTo(cx - 30, top + 10)
      ..close();
    canvas.drawPath(p, fill);
    if (stroke != null) canvas.drawPath(p, stroke);
  }

  void _drawBookCard(
    Canvas canvas,
    double x,
    double y,
    Color fill,
    Color ink,
    Paint shadow,
    Paint stroke,
    bool hasCheck,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 3, y + 3, 44, 54),
        const Radius.circular(10),
      ),
      shadow,
    );
    final card = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, 44, 54),
      const Radius.circular(10),
    );
    canvas.drawRRect(card, Paint()..color = fill);
    canvas.drawRRect(card, stroke);
    final linePaint = Paint()
      ..color = ink
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(x + 8, y + 14), Offset(x + 36, y + 14), linePaint);
    canvas.drawLine(Offset(x + 8, y + 24), Offset(x + 30, y + 24), linePaint);
    if (hasCheck) {
      canvas.drawCircle(
        Offset(x + 31, y + 40),
        8,
        Paint()..color = const Color(0xFF9EE093),
      );
      canvas.drawCircle(Offset(x + 31, y + 40), 8, linePaint..style = PaintingStyle.stroke);
    }
  }

  void _drawStar(
    Canvas canvas,
    double cx,
    double cy,
    double r,
    Color fill,
    Paint stroke,
  ) {
    final p = Path()
      ..moveTo(cx, cy - r)
      ..lineTo(cx + r * 0.3, cy - r * 0.3)
      ..lineTo(cx + r, cy)
      ..lineTo(cx + r * 0.3, cy + r * 0.3)
      ..lineTo(cx, cy + r)
      ..lineTo(cx - r * 0.3, cy + r * 0.3)
      ..lineTo(cx - r, cy)
      ..lineTo(cx - r * 0.3, cy - r * 0.3)
      ..close();
    canvas.drawPath(p, Paint()..color = fill);
    canvas.drawPath(p, stroke);
  }

  void _drawSpirit(
    Canvas canvas,
    double cx,
    double cy,
    double rx,
    double ry,
    Color ink,
    Color cream,
    Color mint,
    Color coral,
  ) {
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 3, cy + 3), width: rx * 2, height: ry * 2),
      Paint()..color = ink,
    );
    final bodyRect = Rect.fromCenter(
      center: Offset(cx, cy),
      width: rx * 2,
      height: ry * 2,
    );
    canvas.drawOval(bodyRect, Paint()..color = cream);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // 嫩芽双叶
    final stemTop = cy - ry;
    canvas.drawLine(
      Offset(cx, stemTop),
      Offset(cx, stemTop - 16),
      Paint()
        ..color = ink
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
    final leafPaint = Paint()..color = mint;
    final leafStroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round;

    final leftLeaf = Path()
      ..moveTo(cx, stemTop - 14)
      ..cubicTo(cx - 10, stemTop - 24, cx - 19, stemTop - 20, cx - 16, stemTop - 11)
      ..cubicTo(cx - 13, stemTop - 5, cx - 4, stemTop - 8, cx, stemTop - 14)
      ..close();
    canvas.drawPath(leftLeaf, leafPaint);
    canvas.drawPath(leftLeaf, leafStroke);

    final rightLeaf = Path()
      ..moveTo(cx, stemTop - 14)
      ..cubicTo(cx + 10, stemTop - 24, cx + 19, stemTop - 20, cx + 16, stemTop - 11)
      ..cubicTo(cx + 13, stemTop - 5, cx + 4, stemTop - 8, cx, stemTop - 14)
      ..close();
    canvas.drawPath(rightLeaf, leafPaint);
    canvas.drawPath(rightLeaf, leafStroke);

    // 豆豆眼 + 腮红 + 微笑
    final eyePaint = Paint()..color = ink;
    canvas.drawCircle(Offset(cx - 10, cy - 4), 3.4, eyePaint);
    canvas.drawCircle(Offset(cx + 10, cy - 4), 3.4, eyePaint);

    final cheekPaint = Paint()..color = coral.withValues(alpha: 0.8);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 17, cy + 3), width: 9, height: 5.5),
      cheekPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 17, cy + 3), width: 9, height: 5.5),
      cheekPaint,
    );

    final smile = Path()
      ..moveTo(cx - 4.5, cy + 2)
      ..quadraticBezierTo(cx, cy + 6, cx + 4.5, cy + 2);
    canvas.drawPath(
      smile,
      Paint()
        ..color = ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _YayaPainter oldDelegate) =>
      oldDelegate.scene != scene || oldDelegate.theme != theme;
}

/// 同步状态落定轻反馈印章（对齐 `treazure_sync_settle.lottie.json` 320ms）。
class SyncSettleSeal extends StatelessWidget {
  const SyncSettleSeal({super.key, this.settled = true, this.size = 24});

  final bool settled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.86, end: 1.0),
      duration: TreazureMotion.settleDuration,
      curve: TreazureMotion.standardCurve,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: settled ? t.mint : t.butter,
          shape: BoxShape.circle,
          border: Border.all(color: t.ink, width: TreazureTheme.strokeHairline),
        ),
        child: Icon(
          settled ? Icons.check_rounded : Icons.sync_rounded,
          size: size * 0.62,
          color: t.onAccentInk,
        ),
      ),
    );
  }
}
