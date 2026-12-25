import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/services/avalanche_alert_service.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';

/// Sous-page « Tests » : vérification manuelle de l'alerte avalanche plein écran
/// (immédiate ou différée de 5 s pour tester le réveil écran éteint).
final class TestsSettingsPage extends StatefulWidget {
  const TestsSettingsPage({super.key});

  @override
  State<TestsSettingsPage> createState() => _TestsSettingsPageState();
}

final class _TestsSettingsPageState extends State<TestsSettingsPage>
    with WidgetsBindingObserver {
  static const AvalancheAlertService _alertService = AvalancheAlertService();

  Timer? _countdownTimer;
  int _remainingSeconds = 0;
  bool _canUseFullScreen = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshFullScreenPermission());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshFullScreenPermission());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshFullScreenPermission() async {
    final allowed = await _alertService.canUseFullScreenIntent();
    if (mounted && allowed != _canUseFullScreen) {
      setState(() => _canUseFullScreen = allowed);
    }
  }

  void _triggerDelayedTest() {
    _countdownTimer?.cancel();
    setState(() => _remainingSeconds = 5);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingSeconds = 0);
        AppScope.of(context).trackController.triggerTestAvalancheAlert();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final trackController = AppScope.of(context).trackController;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return CimeSubPage(
      title: 'Tests',
      children: <Widget>[
        CimeGroupedColumn(
          children: <Widget>[
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Alerte zone avalanche (risque 4+)',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w500,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 14),
                CimePillButton(
                  height: 50,
                  onPressed: trackController.triggerTestAvalancheAlert,
                  child: const Text('TESTER'),
                ),
                const SizedBox(height: 10),
                CimePillButton(
                  variant: CimeButtonVariant.secondary,
                  height: 50,
                  onPressed: _remainingSeconds > 0 ? null : _triggerDelayedTest,
                  child: Text(
                    _remainingSeconds > 0
                        ? 'ALERTE DANS $_remainingSeconds S'
                        : 'TESTER DANS 5 S',
                  ),
                ),
              ],
            ),
            if (!_canUseFullScreen)
              CimeGroupedTapTile(
                onTap: () => _alertService.openFullScreenIntentSettings(),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Autoriser le plein écran (écran éteint)',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                          color: primaryText,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: secondaryText,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
