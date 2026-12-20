/// 罗小黑 & 嘿咻原版 SVG 矢量资产与贴纸手绘组件。
///
/// 15 张原版 SVG 资产来源于 Stitch 项目 `Treazure · 罗小黑原版主题`，
/// 打包于 `assets/theme/luo_xiaohei/`。
library;

import 'package:vector_graphics/vector_graphics.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/treazure_theme.dart';

enum LuoAsset {
  luoXiaoheiSit('assets/theme/luo_xiaohei/luo_xiaohei_sit.svg'),
  luoXiaoheiCoffee('assets/theme/luo_xiaohei/luo_xiaohei_coffee.svg'),
  luoXiaoheiFab('assets/theme/luo_xiaohei/luo_xiaohei_fab.svg'),
  luoXiaoheiAvatarSync('assets/theme/luo_xiaohei/luo_xiaohei_avatar_sync.svg'),
  luoXiaoheiSearchPeek('assets/theme/luo_xiaohei/luo_xiaohei_search_peek.svg'),
  heixiuFront('assets/theme/luo_xiaohei/heixiu_front.svg'),
  heixiuPeek('assets/theme/luo_xiaohei/heixiu_peek.svg'),
  heixiuMiniBadge('assets/theme/luo_xiaohei/heixiu_mini_badge.svg'),
  spatialSyncHero('assets/theme/luo_xiaohei/spatial_sync_hero.svg'),
  loginHeroTrio('assets/theme/luo_xiaohei/login_hero_trio.svg'),
  ledgerStackLuoXiaohei(
    'assets/theme/luo_xiaohei/ledger_stack_luo_xiaohei.svg',
  ),
  accountWalletHeixiu('assets/theme/luo_xiaohei/account_wallet_heixiu.svg'),
  categoryCubesTrio('assets/theme/luo_xiaohei/category_cubes_trio.svg'),
  epochMismatchHero('assets/theme/luo_xiaohei/epoch_mismatch_hero.svg'),
  syncShieldBadge('assets/theme/luo_xiaohei/sync_shield_badge.svg');

  const LuoAsset(this.assetPath);

  final String assetPath;
}

class LuoIllustration extends StatelessWidget {
  const LuoIllustration({
    super.key,
    required this.asset,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.semanticLabel,
  });

  final LuoAsset asset;
  final double? width;
  final double? height;
  final BoxFit fit;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: VectorGraphic(
        loader: AssetBytesLoader(asset.assetPath),
        width: width,
        height: height,
        fit: fit,
        semanticsLabel: semanticLabel,
      ),
    );
  }
}

/// 签名罗小黑黑猫耳朵深黑 Hero 卡（顶部突出左右尖猫耳，内耳薄荷绿）。
class CatEarHeroCard extends StatelessWidget {
  const CatEarHeroCard({
    super.key,
    required this.child,
    this.readOnly = false,
    this.padding = const EdgeInsets.all(TreazureTheme.spaceLg),
    this.earWidth = 46,
    this.earHeight = 28,
    this.earInset = 26,
  });

  final Widget child;
  final bool readOnly;
  final EdgeInsetsGeometry padding;
  final double earWidth;
  final double earHeight;
  final double earInset;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final bgColor = readOnly ? t.readOnlySurface : t.heroBlack;
    final borderColor = readOnly ? t.readOnlyInk : t.ink;

    return RepaintBoundary(
      child: Padding(
        padding: EdgeInsets.only(top: earHeight - 8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              top: -(earHeight - 7),
              left: earInset,
              child: IgnorePointer(
                child: CustomPaint(
                  size: Size(earWidth, earHeight),
                  painter: _CatEarPainter(
                    isLeft: true,
                    outerColor: readOnly
                        ? t.readOnlySurface
                        : const Color(0xFF14100D),
                    strokeColor: borderColor,
                    innerColor: readOnly
                        ? t.readOnlyInk.withValues(alpha: 0.35)
                        : const Color(0xFFA3E496),
                  ),
                ),
              ),
            ),
            Positioned(
              top: -(earHeight - 7),
              right: earInset,
              child: IgnorePointer(
                child: CustomPaint(
                  size: Size(earWidth, earHeight),
                  painter: _CatEarPainter(
                    isLeft: false,
                    outerColor: readOnly
                        ? t.readOnlySurface
                        : const Color(0xFF14100D),
                    strokeColor: borderColor,
                    innerColor: readOnly
                        ? t.readOnlyInk.withValues(alpha: 0.35)
                        : const Color(0xFFA3E496),
                  ),
                ),
              ),
            ),
            Container(
              padding: padding,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
                border: Border.all(
                  color: borderColor,
                  width: TreazureTheme.strokeRegular,
                ),
                boxShadow: readOnly ? const [] : t.hardMd,
              ),
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}

class _CatEarPainter extends CustomPainter {
  const _CatEarPainter({
    required this.isLeft,
    required this.outerColor,
    required this.strokeColor,
    required this.innerColor,
  });

  final bool isLeft;
  final Color outerColor;
  final Color strokeColor;
  final Color innerColor;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 46.0;
    final sy = size.height / 28.0;
    canvas.save();
    canvas.scale(sx, sy);

    final outer = Path();
    final inner = Path();
    if (isLeft) {
      outer
        ..moveTo(4, 26)
        ..lineTo(8, 3)
        ..lineTo(38, 24)
        ..close();
      inner
        ..moveTo(10, 22)
        ..lineTo(12.5, 8.5)
        ..lineTo(30, 20)
        ..close();
    } else {
      outer
        ..moveTo(42, 26)
        ..lineTo(38, 3)
        ..lineTo(8, 24)
        ..close();
      inner
        ..moveTo(36, 22)
        ..lineTo(33.5, 8.5)
        ..lineTo(16, 20)
        ..close();
    }

    canvas.drawPath(outer, Paint()..color = outerColor);
    canvas.drawPath(
      outer,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(inner, Paint()..color = innerColor);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CatEarPainter oldDelegate) =>
      oldDelegate.isLeft != isLeft ||
      oldDelegate.outerColor != outerColor ||
      oldDelegate.strokeColor != strokeColor ||
      oldDelegate.innerColor != innerColor;
}

/// `36x14` 迷你罗小黑猫耳（薄荷绿内耳），用于记一笔顶部三段切换当前选中项上方。
class MiniCatEars extends StatelessWidget {
  const MiniCatEars({super.key, this.width = 36, this.height = 14});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size(width, height),
        painter: const _MiniCatEarsPainter(),
      ),
    );
  }
}

class _MiniCatEarsPainter extends CustomPainter {
  const _MiniCatEarsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 36.0, size.height / 14.0);
    final darkFill = Paint()..color = const Color(0xFF14100D);
    final stroke = Paint()
      ..color = const Color(0xFF3A2416)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeJoin = StrokeJoin.round;
    final mintFill = Paint()..color = const Color(0xFFA3E496);

    final leftOuter = Path()
      ..moveTo(4, 13)
      ..lineTo(7, 2)
      ..lineTo(14, 11)
      ..close();
    final leftInner = Path()
      ..moveTo(6.2, 10.8)
      ..lineTo(7.5, 4.5)
      ..lineTo(11.5, 9.8)
      ..close();

    final rightOuter = Path()
      ..moveTo(32, 13)
      ..lineTo(29, 2)
      ..lineTo(22, 11)
      ..close();
    final rightInner = Path()
      ..moveTo(29.8, 10.8)
      ..lineTo(28.5, 4.5)
      ..lineTo(24.5, 9.8)
      ..close();

    canvas.drawPath(leftOuter, darkFill);
    canvas.drawPath(leftOuter, stroke);
    canvas.drawPath(leftInner, mintFill);

    canvas.drawPath(rightOuter, darkFill);
    canvas.drawPath(rightOuter, stroke);
    canvas.drawPath(rightInner, mintFill);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MiniCatEarsPainter oldDelegate) => false;
}

/// 闪烁四角金星（`#FFC233`），用于预算提示与同步高光点缀。
class TwinkleStar extends StatefulWidget {
  const TwinkleStar({super.key, this.size = 12, this.color});

  final double size;
  final Color? color;

  @override
  State<TwinkleStar> createState() => _TwinkleStarState();
}

class _TwinkleStarState extends State<TwinkleStar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final CurvedAnimation _curved;
  late final Animation<double> _opacityAnim;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);
    _curved = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut);
    _opacityAnim = Tween<double>(begin: 0.5, end: 1.0).animate(_curved);
    _scaleAnim = Tween<double>(begin: 0.8, end: 1.0).animate(_curved);
  }

  @override
  void dispose() {
    _curved.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? TreazureTheme.of(context).starYellow;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _opacityAnim,
        child: ScaleTransition(
          scale: _scaleAnim,
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _TwinkleStarPainter(color: color),
          ),
        ),
      ),
    );
  }
}

class _TwinkleStarPainter extends CustomPainter {
  const _TwinkleStarPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 16.0, size.height / 16.0);
    final path = Path()
      ..moveTo(8, 0)
      ..lineTo(9.8, 6.2)
      ..lineTo(16, 8)
      ..lineTo(9.8, 9.8)
      ..lineTo(8, 16)
      ..lineTo(6.2, 9.8)
      ..lineTo(0, 8)
      ..lineTo(6.2, 6.2)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TwinkleStarPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 正式原型 01/02/03 统一的圆角 Hero 卡 + 罗小黑与嘿咻坐姿组合。
///
/// 卡片主体为完整圆角矩形（正式稿 3x 核对：无缺口，角色叠坐右上角外沿），
/// 底部配 0 模糊硬阴影与 `#3A2416` 描边。类名保留历史命名 Notched*。
/// 正式原型各卡缘的透明插画，保留各帧的裁切。
enum OfficialHeroMascot {
  ledger('ledger_peek', top: -14.5, right: 8),
  stats('stats_peek', top: -14.5, right: 8),
  accounts('accounts_peek', top: -14.5, right: 8),
  books('books_peek', top: -14.5, right: 8);

  const OfficialHeroMascot(
    this.fileName, {
    required this.top,
    required this.right,
  });

  final String fileName;
  final double top;
  final double right;
}

/// 正式「我的」游客态及登录注册复用的云朵插画（38:2082）。
class CloudMascotIllustration extends StatelessWidget {
  const CloudMascotIllustration({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/theme/official/cloud_pair.png',
    width: width,
    height: width * 95 / 116,
    fit: BoxFit.contain,
    excludeFromSemantics: true,
  );
}

class NotchedMascotHeroCard extends StatelessWidget {
  const NotchedMascotHeroCard({
    super.key,
    required this.child,
    this.backgroundColor,
    this.mascot,
    this.readOnly = false,
    this.padding = const EdgeInsets.fromLTRB(16, 14, 16, 14),
    this.notchWidth = 104,
    this.notchHeight = 0,
    this.radius = 22,
  });

  final Widget child;
  final Color? backgroundColor;
  final OfficialHeroMascot? mascot;
  final bool readOnly;
  final EdgeInsetsGeometry padding;
  final double notchWidth;
  final double notchHeight;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final fill = readOnly ? t.readOnlySurface : (backgroundColor ?? t.butter);
    final stroke = readOnly ? t.readOnlyInk : t.ink;
    final art = mascot;

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _NotchedHeroCardPainter(
                  fillColor: fill,
                  strokeColor: stroke,
                  shadowColor: readOnly ? Colors.transparent : t.shadowColor,
                  notchWidth: notchWidth,
                  notchHeight: 0,
                  radius: radius,
                ),
              ),
            ),
            Padding(padding: padding, child: child),
            if (art != null)
              Positioned(
                top: art.top,
                right: art.right,
                child: IgnorePointer(
                  child: Image.asset(
                    'assets/theme/official/${art.fileName}.png',
                    width: 104,
                    height: 62,
                    fit: BoxFit.contain,
                    excludeFromSemantics: true,
                  ),
                ),
              )
            else
              Positioned(
                top: -16,
                right: 8,
                child: IgnorePointer(
                  child: SizedBox(
                    width: 96,
                    height: 58,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.bottomRight,
                      children: const [
                        Positioned(
                          left: 4,
                          bottom: 0,
                          child: LuoIllustration(
                            asset: LuoAsset.luoXiaoheiSit,
                            width: 62,
                            height: 58,
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: LuoIllustration(
                            asset: LuoAsset.heixiuFront,
                            width: 34,
                            height: 28,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NotchedHeroCardPainter extends CustomPainter {
  const _NotchedHeroCardPainter({
    required this.fillColor,
    required this.strokeColor,
    required this.shadowColor,
    required this.notchWidth,
    required this.notchHeight,
    required this.radius,
  });

  final Color fillColor;
  final Color strokeColor;
  final Color shadowColor;
  final double notchWidth;
  final double notchHeight;
  final double radius;

  Path _buildPath(Size size) {
    final w = size.width;
    final h = size.height;
    final r = radius.clamp(8.0, h / 2);
    // 正式稿为完整圆角矩形，角色叠坐右上角；不再切缺口。
    if (notchHeight <= 0 || w < notchWidth + r * 2 || h < notchHeight + r * 2) {
      return Path()..addRRect(
        RRect.fromRectAndRadius(Offset.zero & Size(w, h), Radius.circular(r)),
      );
    }
    final step = w - notchWidth;
    return Path()
      ..moveTo(r, 0)
      ..lineTo(step, 0)
      ..lineTo(step + 12, notchHeight)
      ..lineTo(w - r, notchHeight)
      ..quadraticBezierTo(w, notchHeight, w, notchHeight + r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildPath(size);
    if (shadowColor.a > 0) {
      canvas.save();
      canvas.translate(0, 3.5);
      canvas.drawPath(path, Paint()..color = shadowColor);
      canvas.restore();
    }
    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = strokeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _NotchedHeroCardPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor ||
      oldDelegate.strokeColor != strokeColor ||
      oldDelegate.shadowColor != shadowColor ||
      oldDelegate.notchWidth != notchWidth ||
      oldDelegate.notchHeight != notchHeight ||
      oldDelegate.radius != radius;
}
