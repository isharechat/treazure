/// P0-4 登录与注册页（v1-05）：罗小黑三人组插画 + 账号/密码/昵称 + 游客认领 + 可折叠服务器地址配置。
///
/// 账号体制严格遵循：仅账号 + 密码（注册时增加账本昵称），无邮箱/手机号/第三方登录；
/// 支持登录/注册时认领本机离线游客账本，并提供可折叠服务器地址修改与连通性测试。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/registry_database.dart';
import '../../data/remote/dio_auth_book_api.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.controller,
    this.isReauth = false,
  });

  final TreazureController controller;
  final bool isReauth;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _usernameCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _displayNameCtrl = TextEditingController();
  late final TextEditingController _serverUrlCtrl;

  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _claimGuest = true;
  bool _serverExpanded = false;
  bool _testingServer = false;
  bool? _serverReachable;
  String? _serverStatusText;
  List<BookEntry> _guestBooks = const [];
  String? _errorText;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _serverUrlCtrl = TextEditingController(text: widget.controller.apiBaseUrl);
    _loadGuestBooks();
  }

  Future<void> _loadGuestBooks() async {
    final list = await widget.controller.listGuestBooks();
    if (mounted) {
      setState(() => _guestBooks = list);
    }
  }

  @override
  void dispose() {
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _displayNameCtrl.dispose();
    _serverUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _applyServerUrl() async {
    final next = _serverUrlCtrl.text.trim();
    if (next.isEmpty) {
      setState(() {
        _serverReachable = false;
        _serverStatusText = '请输入有效的 http:// 或 https:// 地址';
      });
      return;
    }
    await widget.controller.setApiBaseUrl(next);
    if (mounted) {
      setState(() {
        _serverStatusText = '已保存地址：${widget.controller.apiBaseUrl}';
      });
      showTreazureToast(context, '已保存服务器地址');
    }
  }

  Future<void> _testConnection() async {
    setState(() {
      _testingServer = true;
      _serverStatusText = '正在检测连接…';
      _serverReachable = null;
    });
    final candidate = _serverUrlCtrl.text.trim().isEmpty
        ? widget.controller.apiBaseUrl
        : _serverUrlCtrl.text.trim();
    await widget.controller.setApiBaseUrl(candidate);
    final ok = await widget.controller.testServerConnection(candidate);
    if (mounted) {
      setState(() {
        _testingServer = false;
        _serverReachable = ok;
        _serverStatusText = ok
            ? '服务在线 · 已就绪 ($candidate)'
            : '无法连接到 $candidate，请检查网络或 Docker 端口';
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final candidate = _serverUrlCtrl.text.trim();
    if (candidate.isNotEmpty && candidate != widget.controller.apiBaseUrl) {
      await widget.controller.setApiBaseUrl(candidate);
    }
    setState(() {
      _submitting = true;
      _errorText = null;
    });
    try {
      if (_isRegister) {
        await widget.controller.registerAccount(
          username: _usernameCtrl.text,
          password: _passwordCtrl.text,
          displayName: _displayNameCtrl.text,
          claimGuestBooks: _claimGuest && _guestBooks.isNotEmpty,
        );
      } else {
        await widget.controller.loginAccount(
          username: _usernameCtrl.text,
          password: _passwordCtrl.text,
          claimGuestBooks: _claimGuest && _guestBooks.isNotEmpty,
        );
      }
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on SyncApiException catch (e) {
      if (mounted) {
        setState(() => _errorText = humanizeApiError(e.code, e.message));
      }
    } on Object catch (e) {
      if (mounted) {
        setState(() => _errorText = humanizeApiError('', e.toString()));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Scaffold(
      backgroundColor: t.canvas,
      appBar: AppBar(
        title: Text(_isRegister ? '注册云端账号' : '登录空间账本'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(TreazureTheme.spaceMd),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.isReauth) ...[
                  StickyBanner(
                    title: '登录已过期，请重新登录',
                    subtitle: '全部账本已暂停自动同步，本地未同步账单已安全保留。重新登录后会自动继续上传。',
                    accentColor: t.butter,
                    icon: Icons.lock_clock_outlined,
                  ),
                  const SizedBox(height: TreazureTheme.spaceSm),
                ],

                // 1. P0-4 罗小黑三人组顶部主视觉与空间账本抬头
                Column(
                  children: [
                    const LuoIllustration(
                      asset: LuoAsset.loginHeroTrio,
                      width: 240,
                      height: 120,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Treazure · 空间账本',
                      style: t.headlineLg.copyWith(fontWeight: FontWeight.w800),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isRegister
                          ? '创建一个纯账号+密码身份，开启加密云备份与多人协作'
                          : '欢迎回来！离线期间记下的流水将在登录后自动同步对齐',
                      style: t.bodySm,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
                const SizedBox(height: TreazureTheme.spaceMd),

                // 2. 登录 / 注册表单主卡片
                TactileCard(
                  radius: TreazureTheme.radiusXl,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 模式滑动分段切换胶囊
                      TreazureSlidingSegment<bool>(
                        value: _isRegister,
                        enabled: !_submitting,
                        onChanged: (next) => setState(() {
                          _isRegister = next;
                          _errorText = null;
                        }),
                        backgroundColor: t.surfaceSunken,
                        borderColor: t.ink,
                        itemPadding: const EdgeInsets.symmetric(vertical: 9),
                        textStyle: t.labelLg,
                        options: [
                          TreazureSlidingSegmentOption<bool>(
                            value: false,
                            label: '账号登录',
                            activeColor: t.mint,
                            activeTextColor: const Color(0xFF3A2416),
                            inactiveTextColor: t.inkSoft,
                          ),
                          TreazureSlidingSegmentOption<bool>(
                            value: true,
                            label: '注册新账号',
                            activeColor: t.butter,
                            activeTextColor: const Color(0xFF3A2416),
                            inactiveTextColor: t.inkSoft,
                          ),
                        ],
                      ),
                      const SizedBox(height: TreazureTheme.spaceMd),

                      TextFormField(
                        key: const Key('auth_username_field'),
                        controller: _usernameCtrl,
                        decoration: const InputDecoration(
                          labelText: '账号',
                          hintText: '3–32 位字母/数字/点/下划线',
                          prefixIcon: Icon(Icons.person_outline_rounded),
                        ),
                        validator: (v) {
                          final text = (v ?? '').trim();
                          if (!RegExp(r'^[A-Za-z0-9._-]{3,32}$').hasMatch(text)) {
                            return '请输入 3–32 位字母、数字、点、下划线或连字符';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: TreazureTheme.spaceSm),

                      TreazureAnimatedCollapse(
                        expanded: _isRegister,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            bottom: TreazureTheme.spaceSm,
                          ),
                          child: TextFormField(
                            key: const Key('auth_display_name_field'),
                            controller: _displayNameCtrl,
                            decoration: const InputDecoration(
                              labelText: '账本昵称（成员列表可见）',
                              hintText: '例如 小林',
                              prefixIcon: Icon(Icons.badge_outlined),
                            ),
                            validator: (v) {
                              final text = (v ?? '').trim();
                              if (text.isEmpty || text.runes.length > 64) {
                                return '请输入 1–64 个字的昵称';
                              }
                              return null;
                            },
                          ),
                        ),
                      ),

                      TextFormField(
                        key: const Key('auth_password_field'),
                        controller: _passwordCtrl,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: '密码（至少 8 位）',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscurePassword = !_obscurePassword,
                            ),
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                          ),
                        ),
                        validator: (v) {
                          if ((v ?? '').length < 8) {
                            return '密码至少需要 8 位字符';
                          }
                          return null;
                        },
                      ),

                      if (_guestBooks.isNotEmpty) ...[
                        const SizedBox(height: TreazureTheme.spaceMd),
                        TactileCard(
                          sunken: true,
                          padding: const EdgeInsets.all(TreazureTheme.spaceSm),
                          child: CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            value: _claimGuest,
                            onChanged: (v) =>
                                setState(() => _claimGuest = v ?? true),
                            title: Text(
                              '认领本机离线账本（${_guestBooks.length} 本）',
                              style: t.labelLg,
                            ),
                            subtitle: Text(
                              '把离线记下的「${_guestBooks.map((b) => b.displayName).join('、')}」归入当前账号并上传到云端',
                              style: t.bodySm,
                            ),
                          ),
                        ),
                      ],

                      TreazureAnimatedCollapse(
                        expanded: _errorText != null,
                        child: _errorText == null
                            ? const SizedBox.shrink()
                            : Padding(
                                padding: const EdgeInsets.only(
                                  top: TreazureTheme.spaceSm,
                                ),
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: t.coralSoft,
                                    borderRadius: BorderRadius.circular(
                                      TreazureTheme.radiusSm,
                                    ),
                                    border: Border.all(
                                      color: t.coralInk,
                                      width: TreazureTheme.strokeHairline,
                                    ),
                                  ),
                                  child: Text(
                                    _errorText!,
                                    style: t.bodySm.copyWith(color: t.coralInk),
                                  ),
                                ),
                              ),
                      ),
                      const SizedBox(height: TreazureTheme.spaceMd),

                      TactileButton(
                        key: const Key('auth_submit_button'),
                        label: _submitting
                            ? '处理中…'
                            : (_isRegister ? '注册并开启同步' : '登录并同步'),
                        expanded: true,
                        onPressed: _submitting ? null : _submit,
                      ),
                      const SizedBox(height: TreazureTheme.spaceXs),
                      TactileButton(
                        key: const Key('auth_toggle_mode_button'),
                        label: _isRegister ? '已有账号？去登录' : '还没有账号？立即注册',
                        variant: TactileButtonVariant.ghost,
                        expanded: true,
                        onPressed: _submitting
                            ? null
                            : () => setState(() {
                                _isRegister = !_isRegister;
                                _errorText = null;
                              }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TreazureTheme.spaceMd),

                // 3. 可折叠「服务器地址」配置（Android 默认 10.0.2.2:18080）
                TactileCard(
                  padding: const EdgeInsets.all(TreazureTheme.spaceMd),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      InkWell(
                        onTap: () => setState(
                          () => _serverExpanded = !_serverExpanded,
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.dns_outlined, size: 20, color: t.ink),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('服务器地址与连通性', style: t.labelLg),
                                  Text(
                                    widget.controller.apiBaseUrl,
                                    style: t.bodySm,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                            AnimatedRotation(
                              turns: _serverExpanded ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 180),
                              curve: Curves.easeOutCubic,
                              child: Icon(
                                Icons.expand_more_rounded,
                                color: t.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                      TreazureAnimatedCollapse(
                        expanded: _serverExpanded,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 12),
                            TextField(
                              controller: _serverUrlCtrl,
                              keyboardType: TextInputType.url,
                              decoration: InputDecoration(
                                labelText: '同步服务地址',
                                hintText: defaultPlatformApiBaseUrl(),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: TactileButton(
                                    label: '保存地址',
                                    variant: TactileButtonVariant.secondary,
                                    compact: true,
                                    onPressed: _testingServer
                                        ? null
                                        : _applyServerUrl,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TactileButton(
                                    label: _testingServer ? '测试中…' : '测试连接',
                                    variant: TactileButtonVariant.butter,
                                    compact: true,
                                    onPressed: _testingServer
                                        ? null
                                        : _testConnection,
                                  ),
                                ),
                              ],
                            ),
                            if (_serverStatusText != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: _serverReachable == true
                                      ? t.mint
                                      : (_serverReachable == false
                                            ? t.coralSoft
                                            : t.surfaceSunken),
                                  borderRadius: BorderRadius.circular(
                                    TreazureTheme.radiusSm,
                                  ),
                                  border: Border.all(
                                    color: t.ink,
                                    width: TreazureTheme.strokeHairline,
                                  ),
                                ),
                                child: Text(
                                  _serverStatusText!,
                                  style: t.bodySm.copyWith(
                                    color: _serverReachable == false
                                        ? t.coralInk
                                        : const Color(0xFF3A2416),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: TreazureTheme.spaceSm),

                // 4. 奶油黄账号物理隔离说明
                TactileCard(
                  backgroundColor: t.butter,
                  showShadow: false,
                  child: Row(
                    children: [
                      const LuoIllustration(
                        asset: LuoAsset.syncShieldBadge,
                        width: 34,
                        height: 34,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '本地账本按账号与账本编号分库隔离存储，退出或切换账号绝不会混用或覆盖原账本数据。',
                          style: t.bodySm.copyWith(
                            color: const Color(0xFF3A2416),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
