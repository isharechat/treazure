/// 罗小黑/嘿咻原版矢量插画兼容层与同步落定轻动效组件。
library;

import 'package:material_ui/material_ui.dart';

import '../theme/treazure_theme.dart';
import 'luo_xiaohei_assets.dart';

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
    final asset = switch (scene) {
      YayaScene.restoreBanner => LuoAsset.syncShieldBadge,
      YayaScene.epochAlign => LuoAsset.epochMismatchHero,
      YayaScene.rescueHeal => LuoAsset.heixiuFront,
      YayaScene.calmEmpty => LuoAsset.luoXiaoheiSit,
    };
    return LuoIllustration(asset: asset, width: width, height: height);
  }
}

/// 同步状态落定轻反馈印章（320ms 弹性印章）。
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
