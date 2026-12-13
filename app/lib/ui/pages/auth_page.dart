/// 注册与登录页（v1-05）：仅账号 + 密码，无邮箱/手机号/第三方登录。
/// 支持登录/注册时认领离线游客账本。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/registry_database.dart';
import '../../domain/sync/app_terminology.dart';
import '../../domain/sync/sync_api.dart';
import '../theme/treazure_theme.dart';
import '../widgets/tactile_components.dart';
import '../widgets/yaya_illustrations.dart';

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

  bool _isRegister = false;
  bool _claimGuest = true;
  List<BookEntry> _guestBooks = const [];
  String? _errorText;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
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
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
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
      appBar: AppBar(
        title: Text(_isRegister ? '创建云端账号' : '登录云端同步'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(TreazureTheme.spaceMd),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.isReauth)
                  StickyBanner(
                    title: '登录已过期，请重新登录',
                    subtitle: '全部账本已暂停自动同步，本地未同步账单已安全保留。重新登录后会自动继续上传。',
                    accentColor: t.butter,
                    icon: Icons.lock_clock_outlined,
                  ),
                TactileCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isRegister ? '注册 Treazure 账号' : '欢迎回来',
                                  style: t.headlineMd,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '账号和密码仅用于个人云端同步与多人共享账本',
                                  style: t.bodySm,
                                ),
                              ],
                            ),
                          ),
                          const YayaGuardIllustration(
                            scene: YayaScene.calmEmpty,
                            width: 68,
                            height: 52,
                          ),
                        ],
                      ),
                      const SizedBox(height: TreazureTheme.spaceMd),
                      TextFormField(
                        key: const Key('auth_username_field'),
                        controller: _usernameCtrl,
                        decoration: const InputDecoration(
                          labelText: '账号（3–32 位字母、数字或 ._-）',
                          hintText: '例如 xiaolin_home',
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
                      if (_isRegister) ...[
                        TextFormField(
                          key: const Key('auth_display_name_field'),
                          controller: _displayNameCtrl,
                          decoration: const InputDecoration(
                            labelText: '账本昵称（成员列表可见）',
                            hintText: '例如 小林',
                          ),
                          validator: (v) {
                            final text = (v ?? '').trim();
                            if (text.isEmpty || text.runes.length > 64) {
                              return '请输入 1–64 个字的昵称';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: TreazureTheme.spaceSm),
                      ],
                      TextFormField(
                        key: const Key('auth_password_field'),
                        controller: _passwordCtrl,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: '密码（至少 8 位）',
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
                      if (_errorText != null) ...[
                        const SizedBox(height: TreazureTheme.spaceSm),
                        Container(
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
                      ],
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
              ],
            ),
          ),
        ),
      ),
    );
  }
}
