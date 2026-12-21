import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/widgets/cime_loader.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/snow_analysis_sections.dart';

/// Sous-page d'analyse détaillée de la qualité et de la hauteur de neige
/// sur un point inspecté.
final class SnowAnalysisPage extends StatefulWidget {
  const SnowAnalysisPage({super.key, required this.estimate});

  final SnowPointEstimate estimate;

  static Future<void> push(
    BuildContext context, {
    required SnowPointEstimate estimate,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => SnowAnalysisPage(estimate: estimate),
    );
  }

  @override
  State<SnowAnalysisPage> createState() => _SnowAnalysisPageState();
}

final class _SnowAnalysisPageState extends State<SnowAnalysisPage> {
  SnowAnalysisReport? _report;
  String? _error;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _loadAnalysis();
    }
  }

  Future<void> _loadAnalysis() async {
    final snowController = AppScope.of(context).snowController;
    try {
      final report = await snowController.analyzePointDetailed(widget.estimate);
      if (!mounted) return;
      setState(() {
        _report = report;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de calculer l\'analyse détaillée.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final report = _report;
    final error = _error;

    if (error != null) {
      return CimeSubPage(
        title: 'Analyse neige',
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              error,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                color: AppColors.secondaryText(isDark),
              ),
            ),
          ),
        ),
      );
    }

    if (report == null) {
      return CimeSubPage(
        title: 'Analyse neige',
        body: Center(
          child: CimeLoader(
            size: 36,
            color: AppColors.primaryText(isDark),
          ),
        ),
      );
    }

    return CimeSubPage(
      title: 'Analyse neige',
      children: SnowAnalysisSections.buildAll(context, report),
    );
  }
}
