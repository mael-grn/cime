import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/services/snow_analysis_pdf_service.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_loader.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/snow_analysis_sections.dart';

/// Sous-page d'analyse détaillée de la qualité et de la hauteur de neige
/// sur un point inspecté, avec chargement centré et export PDF en haut à droite.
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
  bool _isExporting = false;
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

  Future<void> _exportPdf() async {
    final report = _report;
    if (report == null || _isExporting) return;

    CimeHaptics.medium();
    setState(() => _isExporting = true);
    try {
      final bytes = await compute(SnowAnalysisPdfService.buildPdf, report);
      final now = DateTime.now();
      final stamp =
          '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';

      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Enregistrer l\'analyse neige (PDF)',
        fileName: 'cime_analyse_neige_$stamp.pdf',
        bytes: bytes,
      );
      if (!mounted) return;
      if (savedPath != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Analyse enregistrée en PDF')),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d\'enregistrer le PDF')),
      );
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final report = _report;
    final error = _error;

    final trailingButton = _PdfHeaderButton(
      enabled: report != null && !_isExporting,
      isExporting: _isExporting,
      onTap: _exportPdf,
    );

    if (report == null && error == null) {
      return CimeSubPage(
        title: 'Analyse neige',
        trailing: trailingButton,
        body: Center(
          child: CimeLoader(
            size: 36,
            color: AppColors.primaryText(isDark),
          ),
        ),
      );
    }

    if (error != null) {
      return CimeSubPage(
        title: 'Analyse neige',
        trailing: trailingButton,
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
        trailing: trailingButton,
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
      trailing: trailingButton,
      children: SnowAnalysisSections.buildAll(context, report),
    );
  }
}

final class _PdfHeaderButton extends StatefulWidget {
  const _PdfHeaderButton({
    required this.enabled,
    required this.isExporting,
    required this.onTap,
  });

  final bool enabled;
  final bool isExporting;
  final VoidCallback onTap;

  @override
  State<_PdfHeaderButton> createState() => _PdfHeaderButtonState();
}

final class _PdfHeaderButtonState extends State<_PdfHeaderButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg = AppColors.primaryText(isDark);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: widget.enabled
          ? (_) {
              setState(() => _pressed = false);
              widget.onTap();
            }
          : null,
      child: AnimatedOpacity(
        opacity: widget.enabled || widget.isExporting ? 1.0 : 0.35,
        duration: const Duration(milliseconds: 200),
        child: AnimatedScale(
          scale: _pressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? <Color>[
                        AppColors.darkSurfaceElevatedTop,
                        AppColors.darkSurfaceElevatedBottom,
                      ]
                    : <Color>[
                        AppColors.closeButtonLightTop,
                        AppColors.closeButtonLightBottom,
                      ],
              ),
              border: Border.all(
                color: isDark
                    ? AppColors.pureWhite.withAlpha(0x28)
                    : AppColors.deepMidnightBlue.withAlpha(0x20),
                width: 0.9,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (widget.isExporting)
                  CimeLoader(size: 16, color: fg)
                else
                  Icon(Icons.download_rounded, size: 17, color: fg),
                const SizedBox(width: 6),
                Text(
                  'PDF',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: fg,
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
