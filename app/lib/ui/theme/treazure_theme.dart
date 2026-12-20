/// Treazure 设计系统：浅色暖白手账 & 深色「夜里的手账」ThemeExtension。
///
/// 规范源自 SHARE-11 `Treazure_v1_设计Token.md` 与 SHARE-16 `treazure_motion_tokens.json`：
/// - 暖白底 `#FAF9F3` + 可可色 `#3A2416` 描边/硬阴影（0 模糊）
/// - 深色底 `#1B1510` + 暖奶油 `#F3E7D3` 描边/文字 + `#000000` 硬阴影
/// - 全部数字样式强制 `FontFeature.tabularFigures()`
library;

import 'package:material_ui/material_ui.dart';

import 'treazure_transitions.dart';

/// 动效弹簧参数（严格对齐 `treazure_motion_tokens.json`）。
abstract final class TreazureMotion {
  static const SpringDescription tactilePressSpring = SpringDescription(
    mass: 1.0,
    stiffness: 520.0,
    damping: 26.0,
  );
  static const SpringDescription syncStatusSettleSpring = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 24.0,
  );
  static const SpringDescription bannerRevealSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 28.0,
  );
  static const SpringDescription criticalSheetEnterSpring = SpringDescription(
    mass: 1.0,
    stiffness: 340.0,
    damping: 26.0,
  );

  static const Duration pressDuration = Duration(milliseconds: 120);
  static const Duration settleDuration = Duration(milliseconds: 320);
  static const Duration bannerDuration = Duration(milliseconds: 200);
  static const Duration sheetDuration = Duration(milliseconds: 240);

  static const Curve pressCurve = Cubic(0.34, 1.56, 0.64, 1.0);
  static const Curve standardCurve = Cubic(0.2, 0.8, 0.2, 1.0);
}

@immutable
class TreazureTheme extends ThemeExtension<TreazureTheme> {
  const TreazureTheme({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.surfaceSunken,
    required this.ink,
    required this.inkSoft,
    required this.inkFaint,
    required this.divider,
    required this.heroNight,
    required this.shadowColor,
    required this.mint,
    required this.mintDeep,
    required this.mintInk,
    required this.butter,
    required this.butterDeep,
    required this.lavender,
    required this.lavenderSoft,
    required this.coral,
    required this.coralSoft,
    required this.coralInk,
    required this.sky,
    required this.income,
    required this.readOnlySurface,
    required this.readOnlyInk,
    this.starYellow = const Color(0xFFFFC233),
    this.teal = const Color(0xFF248EA6),
    this.butterLight = const Color(0xFFFFF8C8),
    this.heroBlack = const Color(0xFF14100D),
    this.softMint = const Color(0xFFE3F4DF),
    this.softButter = const Color(0xFFFBF0B2),
    this.sheetCanvas = const Color(0xFFF8F6EF),
    this.progressTrack = const Color(0xFFE8DCC6),
    this.progressOver = const Color(0xFFD66C61),
  });

  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color surfaceSunken;
  final Color ink;
  final Color inkSoft;
  final Color inkFaint;
  final Color divider;
  final Color heroNight;
  final Color shadowColor;
  final Color mint;
  final Color mintDeep;
  final Color mintInk;
  final Color butter;
  final Color butterDeep;
  final Color lavender;
  final Color lavenderSoft;
  final Color coral;
  final Color coralSoft;
  final Color coralInk;
  final Color sky;
  final Color income;
  final Color readOnlySurface;
  final Color readOnlyInk;
  final Color starYellow;
  final Color teal;
  final Color butterLight;
  final Color heroBlack;
  final Color softMint;
  final Color softButter;
  final Color sheetCanvas;
  final Color progressTrack;
  final Color progressOver;

  // —— 间距 ——
  static const double space2xs = 4;
  static const double spaceXs = 8;
  static const double spaceSm = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 20;
  static const double spaceXl = 24;
  static const double space2xl = 32;

  // —— 圆角 ——
  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 16;
  static const double radiusXl = 20;
  static const double radiusPill = 9999;

  // —— 描边 ——
  static const double strokeHairline = 1.5;
  static const double strokeRegular = 2.0;
  static const double strokeBold = 3.0;

  static const TreazureTheme light = TreazureTheme(
    isDark: false,
    canvas: Color(0xFFFAF9F3),
    surface: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFF2EEE4),
    ink: Color(0xFF3A2416),
    inkSoft: Color(0xFF745B49),
    inkFaint: Color(0xFF9A9288),
    divider: Color(0xFFE2DCD2),
    heroNight: Color(0xFF18140F),
    shadowColor: Color(0xFF3A2416),
    mint: Color(0xFF9EE093),
    mintDeep: Color(0xFF7AC86E),
    mintInk: Color(0xFF2D6728),
    butter: Color(0xFFFFF4BD),
    butterDeep: Color(0xFFF7CA44),
    lavender: Color(0xFFA799F5),
    lavenderSoft: Color(0xFFD0C7FC),
    coral: Color(0xFFF4978E),
    coralSoft: Color(0xFFFDE2DF),
    coralInk: Color(0xFFA63832),
    sky: Color(0xFF84CCE0),
    income: Color(0xFF2F8A35),
    readOnlySurface: Color(0xFFEFEBE3),
    readOnlyInk: Color(0xFFA39A8E),
    starYellow: Color(0xFFFFC233),
    teal: Color(0xFF248EA6),
    butterLight: Color(0xFFFFF8C8),
    heroBlack: Color(0xFF14100D),
    softMint: Color(0xFFE3F4DF),
    softButter: Color(0xFFFBF0B2),
    sheetCanvas: Color(0xFFF8F6EF),
    progressTrack: Color(0xFFE8DCC6),
    progressOver: Color(0xFFD66C61),
  );

  static const TreazureTheme dark = TreazureTheme(
    isDark: true,
    canvas: Color(0xFF1B1510),
    surface: Color(0xFF261D16),
    surfaceSunken: Color(0xFF2F241B),
    ink: Color(0xFFF3E7D3),
    inkSoft: Color(0xFFC4B49F),
    inkFaint: Color(0xFF968776),
    divider: Color(0xFF3B2E23),
    heroNight: Color(0xFF0F0C09),
    shadowColor: Color(0xFF000000),
    mint: Color(0xFFA8E89D),
    mintDeep: Color(0xFF7AC86E),
    mintInk: Color(0xFF1D3E1A),
    butter: Color(0xFFF7E9A6),
    butterDeep: Color(0xFFF7CA44),
    lavender: Color(0xFFB9AEF7),
    lavenderSoft: Color(0xFF3C335E),
    coral: Color(0xFFF6A79F),
    coralSoft: Color(0xFF472522),
    coralInk: Color(0xFFFFD8D3),
    sky: Color(0xFF92D4E6),
    income: Color(0xFF7BD06F),
    readOnlySurface: Color(0xFF2A2119),
    readOnlyInk: Color(0xFF7E7265),
    starYellow: Color(0xFFFFC233),
    teal: Color(0xFF4FB3C9),
    butterLight: Color(0xFFF7E9A6),
    heroBlack: Color(0xFF0F0C09),
    softMint: Color(0xFF2C4630),
    softButter: Color(0xFF493B1D),
    sheetCanvas: Color(0xFF2A2119),
    progressTrack: Color(0xFF4A392A),
    progressOver: Color(0xFFC65A52),
  );

  /// 硬阴影（0 模糊）。
  List<BoxShadow> get hardSm => [
    BoxShadow(
      color: shadowColor,
      offset: const Offset(1.5, 2.5),
      blurRadius: 0,
    ),
  ];

  List<BoxShadow> get hardMd => [
    BoxShadow(
      color: shadowColor,
      offset: const Offset(2.0, 3.0),
      blurRadius: 0,
    ),
  ];

  List<BoxShadow> get hardLg => [
    BoxShadow(
      color: shadowColor,
      offset: const Offset(3.0, 4.0),
      blurRadius: 0,
    ),
  ];

  /// 在彩色高亮卡（奶油黄/薄荷绿/淡紫/珊瑚粉）上的墨色，确保深色下也高对比度。
  Color get onAccentInk => const Color(0xFF3A2416);

  /// 深色下状态胶囊使用半透明点缀色 + 暖奶油描边；浅色直接用点缀色。
  Color pillBackground(Color accent) {
    if (!isDark) return accent;
    return accent.withValues(alpha: 0.24);
  }

  Color pillForeground(Color accent) {
    if (!isDark) return onAccentInk;
    return ink;
  }

  // —— 字体回退栈（中文优先思源黑体/苹方，金额优先 Plus Jakarta Sans） ——
  // 金额样式指定打包字体 PlusJakartaSans（700/800，OFL-1.1），并用 fontFamilyFallback 声明
  // 后续回退族，中文与未预装字体设备回退到系统字体，避免回退到等宽块体（Ahem）。
  static const List<String> cjkFontFallback = [
    'Noto Sans SC',
    'PingFang SC',
    'sans-serif',
  ];
  static const List<String> amountFontFallback = [
    'Plus Jakarta Sans',
    'PingFang SC',
    'Noto Sans SC',
    'sans-serif',
  ];

  // —— 字阶 ——
  TextStyle get sectionTitle => TextStyle(
    fontSize: 17,
    height: 22 / 17,
    fontWeight: FontWeight.w700,
    fontFamilyFallback: cjkFontFallback,
    color: ink,
  );

  TextStyle get listTitle => TextStyle(
    fontSize: 15,
    height: 20 / 15,
    fontWeight: FontWeight.w700,
    fontFamilyFallback: cjkFontFallback,
    color: ink,
  );

  TextStyle get controlLabel => TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w700,
    fontFamilyFallback: cjkFontFallback,
    color: ink,
  );

  TextStyle get amountSub => TextStyle(
    fontSize: 19,
    height: 25 / 19,
    fontWeight: FontWeight.w800,
    fontFamily: 'PlusJakartaSans',
    fontFamilyFallback: amountFontFallback,
    color: ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get amountList => TextStyle(
    fontSize: 15,
    height: 21 / 15,
    fontWeight: FontWeight.w700,
    fontFamily: 'PlusJakartaSans',
    fontFamilyFallback: amountFontFallback,
    color: ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get displayLg => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 32,
    height: 40 / 32,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.6,
    color: ink,
  );

  TextStyle get headlineLg => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 24,
    height: 32 / 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.24,
    color: ink,
  );

  TextStyle get headlineMd => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 20,
    height: 28 / 20,
    fontWeight: FontWeight.w800,
    color: ink,
  );

  TextStyle get headlineSm => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w800,
    color: ink,
  );

  TextStyle get bodyLg => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 16,
    height: 24 / 16,
    fontWeight: FontWeight.w500,
    color: ink,
  );

  TextStyle get bodyMd => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w500,
    color: ink,
  );

  TextStyle get bodySm => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 12,
    height: 18 / 12,
    fontWeight: FontWeight.w500,
    color: inkSoft,
  );

  TextStyle get labelLg => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 14,
    height: 20 / 14,
    fontWeight: FontWeight.w800,
    color: ink,
  );

  TextStyle get labelMd => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w800,
    color: ink,
  );

  TextStyle get labelSm => TextStyle(
    fontFamilyFallback: cjkFontFallback,
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w800,
    color: inkSoft,
  );

  TextStyle get amountXl => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontFamilyFallback: amountFontFallback,
    fontSize: 34,
    height: 40 / 34,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.34,
    color: ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get amountLg => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontFamilyFallback: amountFontFallback,
    fontSize: 26,
    height: 32 / 26,
    fontWeight: FontWeight.w800,
    color: ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  TextStyle get amountMd => TextStyle(
    fontFamily: 'PlusJakartaSans',
    fontFamilyFallback: amountFontFallback,
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w800,
    color: ink,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  @override
  TreazureTheme copyWith({
    bool? isDark,
    Color? canvas,
    Color? surface,
    Color? surfaceSunken,
    Color? ink,
    Color? inkSoft,
    Color? inkFaint,
    Color? divider,
    Color? heroNight,
    Color? shadowColor,
    Color? mint,
    Color? mintDeep,
    Color? mintInk,
    Color? butter,
    Color? butterDeep,
    Color? lavender,
    Color? lavenderSoft,
    Color? coral,
    Color? coralSoft,
    Color? coralInk,
    Color? sky,
    Color? income,
    Color? readOnlySurface,
    Color? readOnlyInk,
    Color? starYellow,
    Color? teal,
    Color? butterLight,
    Color? heroBlack,
    Color? softMint,
    Color? softButter,
    Color? sheetCanvas,
    Color? progressTrack,
    Color? progressOver,
  }) {
    return TreazureTheme(
      isDark: isDark ?? this.isDark,
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      inkFaint: inkFaint ?? this.inkFaint,
      divider: divider ?? this.divider,
      heroNight: heroNight ?? this.heroNight,
      shadowColor: shadowColor ?? this.shadowColor,
      mint: mint ?? this.mint,
      mintDeep: mintDeep ?? this.mintDeep,
      mintInk: mintInk ?? this.mintInk,
      butter: butter ?? this.butter,
      butterDeep: butterDeep ?? this.butterDeep,
      lavender: lavender ?? this.lavender,
      lavenderSoft: lavenderSoft ?? this.lavenderSoft,
      coral: coral ?? this.coral,
      coralSoft: coralSoft ?? this.coralSoft,
      coralInk: coralInk ?? this.coralInk,
      sky: sky ?? this.sky,
      income: income ?? this.income,
      readOnlySurface: readOnlySurface ?? this.readOnlySurface,
      readOnlyInk: readOnlyInk ?? this.readOnlyInk,
      starYellow: starYellow ?? this.starYellow,
      teal: teal ?? this.teal,
      butterLight: butterLight ?? this.butterLight,
      heroBlack: heroBlack ?? this.heroBlack,
      softMint: softMint ?? this.softMint,
      softButter: softButter ?? this.softButter,
      sheetCanvas: sheetCanvas ?? this.sheetCanvas,
      progressTrack: progressTrack ?? this.progressTrack,
      progressOver: progressOver ?? this.progressOver,
    );
  }

  @override
  TreazureTheme lerp(ThemeExtension<TreazureTheme>? other, double t) {
    if (other is! TreazureTheme) return this;
    return TreazureTheme(
      isDark: t < 0.5 ? isDark : other.isDark,
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSunken: Color.lerp(surfaceSunken, other.surfaceSunken, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      inkFaint: Color.lerp(inkFaint, other.inkFaint, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      heroNight: Color.lerp(heroNight, other.heroNight, t)!,
      shadowColor: Color.lerp(shadowColor, other.shadowColor, t)!,
      mint: Color.lerp(mint, other.mint, t)!,
      mintDeep: Color.lerp(mintDeep, other.mintDeep, t)!,
      mintInk: Color.lerp(mintInk, other.mintInk, t)!,
      butter: Color.lerp(butter, other.butter, t)!,
      butterDeep: Color.lerp(butterDeep, other.butterDeep, t)!,
      lavender: Color.lerp(lavender, other.lavender, t)!,
      lavenderSoft: Color.lerp(lavenderSoft, other.lavenderSoft, t)!,
      coral: Color.lerp(coral, other.coral, t)!,
      coralSoft: Color.lerp(coralSoft, other.coralSoft, t)!,
      coralInk: Color.lerp(coralInk, other.coralInk, t)!,
      sky: Color.lerp(sky, other.sky, t)!,
      income: Color.lerp(income, other.income, t)!,
      readOnlySurface: Color.lerp(readOnlySurface, other.readOnlySurface, t)!,
      readOnlyInk: Color.lerp(readOnlyInk, other.readOnlyInk, t)!,
      starYellow: Color.lerp(starYellow, other.starYellow, t)!,
      teal: Color.lerp(teal, other.teal, t)!,
      butterLight: Color.lerp(butterLight, other.butterLight, t)!,
      heroBlack: Color.lerp(heroBlack, other.heroBlack, t)!,
      softMint: Color.lerp(softMint, other.softMint, t)!,
      softButter: Color.lerp(softButter, other.softButter, t)!,
      sheetCanvas: Color.lerp(sheetCanvas, other.sheetCanvas, t)!,
      progressTrack: Color.lerp(progressTrack, other.progressTrack, t)!,
      progressOver: Color.lerp(progressOver, other.progressOver, t)!,
    );
  }

  static TreazureTheme of(BuildContext context) {
    return Theme.of(context).extension<TreazureTheme>() ?? light;
  }
}

ThemeData buildTreazureMaterialTheme(TreazureTheme tokens) {
  final scheme = tokens.isDark
      ? ColorScheme.dark(
          primary: tokens.mint,
          onPrimary: tokens.onAccentInk,
          secondary: tokens.lavender,
          onSecondary: tokens.onAccentInk,
          surface: tokens.surface,
          onSurface: tokens.ink,
          error: tokens.coral,
          onError: tokens.onAccentInk,
        )
      : ColorScheme.light(
          primary: tokens.mint,
          onPrimary: tokens.onAccentInk,
          secondary: tokens.lavender,
          onSecondary: tokens.onAccentInk,
          surface: tokens.surface,
          onSurface: tokens.ink,
          error: tokens.coral,
          onError: tokens.onAccentInk,
        );

  return ThemeData(
    useMaterial3: true,
    brightness: tokens.isDark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: tokens.canvas,
    dividerColor: tokens.divider,
    fontFamilyFallback: const [
      'Plus Jakarta Sans',
      'PingFang SC',
      'Noto Sans SC',
      'sans-serif',
    ],
    appBarTheme: AppBarTheme(
      backgroundColor: tokens.canvas,
      foregroundColor: tokens.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: tokens.headlineSm,
    ),
    textTheme: TextTheme(
      displayLarge: tokens.displayLg,
      headlineLarge: tokens.headlineLg,
      headlineMedium: tokens.headlineMd,
      headlineSmall: tokens.headlineSm,
      bodyLarge: tokens.bodyLg,
      bodyMedium: tokens.bodyMd,
      bodySmall: tokens.bodySm,
      labelLarge: tokens.labelLg,
      labelMedium: tokens.labelMd,
      labelSmall: tokens.labelSm,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tokens.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        borderSide: BorderSide(
          color: tokens.ink,
          width: TreazureTheme.strokeRegular,
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        borderSide: BorderSide(
          color: tokens.ink,
          width: TreazureTheme.strokeBold,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        borderSide: BorderSide(
          color: tokens.coralInk,
          width: TreazureTheme.strokeRegular,
        ),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusMd),
        borderSide: BorderSide(
          color: tokens.coralInk,
          width: TreazureTheme.strokeBold,
        ),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(tokens.surface),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return tokens.mint;
        return tokens.surfaceSunken;
      }),
      trackOutlineColor: WidgetStatePropertyAll(tokens.ink),
      trackOutlineWidth: const WidgetStatePropertyAll(
        TreazureTheme.strokeRegular,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return tokens.mint;
        return tokens.surface;
      }),
      checkColor: WidgetStatePropertyAll(tokens.onAccentInk),
      side: BorderSide(color: tokens.ink, width: TreazureTheme.strokeRegular),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: tokens.surface,
      selectedColor: tokens.butter,
      secondarySelectedColor: tokens.mint,
      side: BorderSide(color: tokens.ink, width: TreazureTheme.strokeHairline),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
      ),
      labelStyle: tokens.labelMd,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: tokens.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
        side: BorderSide(color: tokens.ink, width: TreazureTheme.strokeRegular),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TreazureTheme.radiusXl),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: TreazurePageTransitionsBuilder(),
        TargetPlatform.iOS: TreazurePageTransitionsBuilder(),
        TargetPlatform.macOS: TreazurePageTransitionsBuilder(),
        TargetPlatform.linux: TreazurePageTransitionsBuilder(),
        TargetPlatform.windows: TreazurePageTransitionsBuilder(),
      },
    ),
    extensions: [tokens],
  );
}

/// 全局禁用 Android 12+ 默认的拉伸越界动画（StretchingOverscrollIndicator）与光晕，
/// 确保滚动及下拉刷新时卡片、SVG 插画与数字排版始终保持 1:1 比例不拉伸变形。
class TreazureScrollBehavior extends MaterialScrollBehavior {
  const TreazureScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}
