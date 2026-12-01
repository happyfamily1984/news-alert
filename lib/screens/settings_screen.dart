import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/battery_service.dart';
import '../services/notification_service.dart';
import '../services/rss_service.dart';
import '../services/settings_controller.dart';
import '../services/storage_service.dart';
import '../theme.dart';
import '../utils/date_format.dart';
import '../widgets/app_background.dart';

/// 화면 ⑤ 설정. v3 시안:
/// 그라데이션 배경, 파란 막대 섹션 제목, 아이콘 칩이 있는 설정 행,
/// 그림자 있는 흰 카드.
class SettingsScreen extends StatefulWidget {
  final SettingsController settings;

  const SettingsScreen({super.key, required this.settings});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with WidgetsBindingObserver {
  bool _testing = false;
  bool _batteryOk = true;
  DateTime? _bgRunAt;
  String? _bgResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadBackgroundStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// 시스템 배터리 창에서 돌아오거나 앱으로 돌아오면 상태를 다시 읽는다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _loadBackgroundStatus();
  }

  Future<void> _loadBackgroundStatus() async {
    final batteryOk = await BatteryService.instance.isIgnoringOptimizations();
    final (runAt, result) = await StorageService.instance.getBackgroundRun();
    if (!mounted) return;
    setState(() {
      _batteryOk = batteryOk;
      _bgRunAt = runAt;
      _bgResult = result;
    });
  }

  Future<void> _requestBattery() async {
    if (_batteryOk) return;
    final opened = await BatteryService.instance.requestIgnoreOptimizations();
    if (opened || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('폰 설정 > 앱 > 뉴스 알리미 > 배터리에서 \'제한 없음\'으로 바꿔주세요.'),
      ),
    );
  }

  Future<void> _openUrl(String url) async {
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('브라우저를 열 수 없어요: $url')));
    }
  }

  /// 메일 앱을 연다. 메일 앱이 없으면 주소를 복사해 둔다.
  Future<void> _openEmail() async {
    final uri = Uri(
      scheme: 'mailto',
      path: kContactEmail,
      query: 'subject=${Uri.encodeComponent('[뉴스 알리미] 문의')}',
    );
    var ok = false;
    try {
      ok = await launchUrl(uri);
    } catch (_) {}
    if (ok || !mounted) return;
    await Clipboard.setData(const ClipboardData(text: kContactEmail));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('메일 앱이 없어 이메일 주소를 복사했어요.')));
  }

  String get _bgStatusText {
    final at = _bgRunAt;
    if (at == null) return '아직 자동 확인 기록이 없습니다';
    return '${formatArticleTime(at)} · ${_bgResult ?? ''}';
  }

  Future<void> _testNotification() async {
    if (_testing) return;
    setState(() => _testing = true);
    try {
      // 알림 권한이 꺼져 있으면 보내도 안 뜨니 먼저 확인하고, 꺼져 있으면
      // 권한 요청을 한 번 더 띄운다.
      var enabled = await NotificationService.instance
          .areNotificationsEnabled();
      if (!enabled) {
        await NotificationService.instance.requestPermission();
        enabled = await NotificationService.instance.areNotificationsEnabled();
      }
      if (!enabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('알림 권한이 꺼져 있어요. 폰 설정 > 앱 > 뉴스 알리미 > 알림에서 켜주세요.'),
          ),
        );
        return;
      }
      // 보내기가 끝나지 않고 멈추는 경우에도 빙글빙글만 돌지 않게 시간 제한을 둔다.
      await NotificationService.instance.showTestNotification().timeout(
        const Duration(seconds: 10),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('테스트 알림을 보냈습니다.')));
    } catch (e) {
      // 보내기가 실패해도 원인을 보여주고 멈춘다. 예전 코드는 여기서
      // 예외가 나면 로딩 상태가 그대로 남아 빙글빙글만 돌았다.
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('알림을 보내지 못했어요: $e')));
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final settings = widget.settings;
    return Stack(
      children: [
        const AppBackground(),
        Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            title: Row(
              children: [
                Icon(
                  Icons.settings,
                  color: AppColors.primary(brightness),
                  size: 28,
                ),
                const SizedBox(width: 10),
                Text('설정', style: AppTextStyles.screenTitle(brightness)),
              ],
            ),
          ),
          body: AnimatedBuilder(
            animation: settings,
            builder: (context, _) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pagePadding,
                  AppSizes.pagePadding,
                  AppSizes.pagePadding,
                  AppSizes.tabListBottomPadding,
                ),
                children: [
                  _SectionTitle(title: '알림 설정', brightness: brightness),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    brightness: brightness,
                    children: [
                      _SwitchRow(
                        icon: Icons.notifications_outlined,
                        title: '전체 알림',
                        subtitle: '키워드 뉴스가 올라오면 알림을 받습니다',
                        value: settings.notificationsEnabled,
                        onChanged: settings.setNotificationsEnabled,
                      ),
                      const _Divider(),
                      _DropdownRow<int>(
                        icon: Icons.rss_feed,
                        title: '알림 확인 주기',
                        subtitle: '백그라운드에서 RSS를 확인하는 간격',
                        value: settings.checkIntervalMinutes,
                        options: const [(15, '15분'), (30, '30분'), (60, '60분')],
                        onChanged: (value) {
                          if (value != null) {
                            settings.setCheckIntervalMinutes(value);
                          }
                        },
                      ),
                      const _Divider(),
                      _SwitchRow(
                        icon: Icons.notifications_off_outlined,
                        title: '새 뉴스만 알림',
                        subtitle: '이미 본 뉴스는 다시 알리지 않습니다',
                        value: settings.notifyNewOnly,
                        onChanged: settings.setNotifyNewOnly,
                      ),
                      const _Divider(),
                      _SwitchRow(
                        icon: Icons.layers_outlined,
                        title: '같은 소식은 한 번만 알림',
                        subtitle: '여러 언론사의 같은 소식은 처음 하나만 알려요',
                        value: settings.notifyDedupe,
                        onChanged: settings.setNotifyDedupe,
                      ),
                      const _Divider(),
                      _ActionRow(
                        icon: Icons.receipt_long,
                        title: '알림 테스트',
                        subtitle: '테스트 알림을 바로 보내봅니다',
                        trailing: _testing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: _testNotification,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _SectionTitle(title: '자동 확인', brightness: brightness),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    brightness: brightness,
                    children: [
                      _ActionRow(
                        icon: Icons.battery_charging_full,
                        title: '배터리 최적화 제외',
                        subtitle: _batteryOk
                            ? '제외됨 · 자동 확인 정상'
                            : '적용 중 · 알림이 늦을 수 있어요',
                        trailing: _batteryOk
                            ? Icon(
                                Icons.check_circle,
                                color: AppColors.primary(brightness),
                              )
                            : const Icon(Icons.chevron_right),
                        onTap: _requestBattery,
                      ),
                      const _Divider(),
                      _ActionRow(
                        icon: Icons.history,
                        title: '마지막 자동 확인',
                        subtitle: _bgStatusText,
                        trailing: const Icon(Icons.refresh),
                        onTap: _loadBackgroundStatus,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _SectionTitle(title: '뉴스 출처', brightness: brightness),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    brightness: brightness,
                    children: [
                      for (final (i, (name, desc))
                          in RssService.sources.indexed) ...[
                        if (i > 0) const _Divider(),
                        _SwitchRow(
                          icon: const {'YTN', 'MBC', 'KBS'}.contains(name)
                              ? Icons.tv
                              : Icons.newspaper_outlined,
                          title: name,
                          subtitle: desc,
                          value: settings.enabledSources.contains(name),
                          onChanged: _canTurnOff(settings, name)
                              ? (v) => settings.setSourceEnabled(name, v)
                              : null,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 28),
                  _SectionTitle(title: '앱 설정', brightness: brightness),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    brightness: brightness,
                    children: [
                      _DropdownRow<ThemeMode>(
                        icon: Icons.palette_outlined,
                        title: '테마',
                        subtitle: '시스템 설정에 따라 라이트/다크 전환',
                        value: settings.themeMode,
                        options: const [
                          (ThemeMode.system, '시스템'),
                          (ThemeMode.light, '라이트'),
                          (ThemeMode.dark, '다크'),
                        ],
                        onChanged: (value) {
                          if (value != null) settings.setThemeMode(value);
                        },
                      ),
                      const _Divider(),
                      _ActionRow(
                        icon: Icons.privacy_tip_outlined,
                        title: '개인정보처리방침',
                        subtitle: '수집하는 개인정보가 없습니다',
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => launchUrl(
                          Uri.parse(kPrivacyPolicyUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                      const _Divider(),
                      const _InfoRow(
                        icon: Icons.info_outlined,
                        title: '앱 버전',
                        value: kAppVersion,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  // 개발자 연락처 (플레이 뉴스 앱 정책 요건: 앱 안에서 바로 확인 가능해야 함).
                  _SectionTitle(title: '문의', brightness: brightness),
                  const SizedBox(height: 16),
                  _SettingsCard(
                    brightness: brightness,
                    children: [
                      _ActionRow(
                        icon: Icons.mail_outline,
                        title: '이메일 문의',
                        subtitle: kContactEmail,
                        fullSubtitle: true,
                        trailing: const Icon(Icons.open_in_new),
                        onTap: _openEmail,
                      ),
                      const _Divider(),
                      _ActionRow(
                        icon: Icons.language,
                        title: '웹사이트',
                        subtitle: kContactWebsite.replaceFirst('https://', ''),
                        fullSubtitle: true,
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => _openUrl(kContactWebsite),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '뉴스 알리미는 각 언론사가 공개한 RSS로 기사 제목·요약·발행 일시를 '
                    '보여주며, 기사의 저작권은 각 언론사에 있습니다. '
                    '언론사와 제휴 관계가 없습니다.',
                    style: AppTextStyles.caption(brightness),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 플레이스토어 등록정보에도 같은 주소를 쓴다 (docs/privacy-policy.md).
const String kAppVersion = '1.3.0';
const String kContactEmail = 'happyfamily1984.3@gmail.com';
const String kContactWebsite =
    'https://happyfamily1984.github.io/jihan-distribution/';

const String kPrivacyPolicyUrl =
    'https://github.com/happyfamily1984/news-alert/blob/main/docs/privacy-policy.md';

/// 켜진 출처가 이 하나뿐이면 끌 수 없게 (전부 끄면 뉴스를 못 가져온다).
/// 꺼진 출처는 언제든 다시 켤 수 있다.
bool _canTurnOff(SettingsController settings, String source) {
  if (!settings.enabledSources.contains(source)) return true;
  return settings.enabledSources.length > 1;
}

/// 파란 세로 막대 + 굵은 제목.
class _SectionTitle extends StatelessWidget {
  final String title;
  final Brightness brightness;

  const _SectionTitle({required this.title, required this.brightness});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.primary(brightness),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(title, style: AppTextStyles.groupTitle(brightness)),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final Brightness brightness;
  final List<Widget> children;

  const _SettingsCard({required this.brightness, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface(brightness),
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1B3A6B).withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      height: 1,
      margin: const EdgeInsets.only(left: 80, right: 20),
      color: AppColors.border(brightness),
    );
  }
}

/// 행 앞의 원형 아이콘 칩 (연한 파란 배경 + 파란 아이콘).
class _IconChip extends StatelessWidget {
  final IconData icon;
  final Brightness brightness;

  const _IconChip({required this.icon, required this.brightness});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: AppSizes.settingsIconChip,
      height: AppSizes.settingsIconChip,
      decoration: BoxDecoration(
        color: AppColors.iconChip(brightness),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: AppColors.primary(brightness), size: 22),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _SwitchRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return SizedBox(
      height: AppSizes.settingsRowHeight,
      child: Row(
        children: [
          const SizedBox(width: 20),
          _IconChip(icon: icon, brightness: brightness),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.settingsName(brightness)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.settingsDesc(brightness),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: AppColors.primary(brightness),
          ),
          const SizedBox(width: 20),
        ],
      ),
    );
  }
}

class _DropdownRow<T> extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final T value;
  final List<(T, String)> options;
  final ValueChanged<T?> onChanged;

  const _DropdownRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return SizedBox(
      height: AppSizes.settingsRowHeight,
      child: Row(
        children: [
          const SizedBox(width: 20),
          _IconChip(icon: icon, brightness: brightness),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.settingsName(brightness)),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.settingsDesc(brightness),
                ),
              ],
            ),
          ),
          DropdownButton<T>(
            value: value,
            underline: const SizedBox.shrink(),
            icon: Icon(
              Icons.keyboard_arrow_down,
              color: AppColors.textSecondary(brightness),
            ),
            style: AppTextStyles.body(brightness),
            items: options
                .map(
                  (option) => DropdownMenuItem<T>(
                    value: option.$1,
                    child: Text(option.$2),
                  ),
                )
                .toList(),
            onChanged: onChanged,
          ),
          const SizedBox(width: 20),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  /// true면 설명을 자르지 않고 줄을 바꿔 전부 보여준다 (연락처 주소 등).
  final bool fullSubtitle;

  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
    this.fullSubtitle = false,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: AppSizes.settingsRowHeight,
        maxHeight: fullSubtitle ? double.infinity : AppSizes.settingsRowHeight,
      ),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            const SizedBox(width: 20),
            _IconChip(icon: icon, brightness: brightness),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (fullSubtitle) const SizedBox(height: 14),
                  Text(title, style: AppTextStyles.settingsName(brightness)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: fullSubtitle ? null : 1,
                    overflow: fullSubtitle ? null : TextOverflow.ellipsis,
                    style: AppTextStyles.settingsDesc(brightness),
                  ),
                  if (fullSubtitle) const SizedBox(height: 14),
                ],
              ),
            ),
            // 주소 전체를 보여주는 행은 폭을 넓히려고 오른쪽 아이콘을 뺀다
            // (행 전체를 누르면 열린다).
            if (!fullSubtitle) trailing,
            const SizedBox(width: 20),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;

  const _InfoRow({
    required this.icon,
    required this.title,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return SizedBox(
      height: AppSizes.settingsRowHeight,
      child: Row(
        children: [
          const SizedBox(width: 20),
          _IconChip(icon: icon, brightness: brightness),
          const SizedBox(width: 12),
          Expanded(
            child: Text(title, style: AppTextStyles.settingsName(brightness)),
          ),
          Text(
            value,
            style: AppTextStyles.body(
              brightness,
            ).copyWith(color: AppColors.textSecondary(brightness)),
          ),
          const SizedBox(width: 20),
        ],
      ),
    );
  }
}
