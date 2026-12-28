import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/widgets/specific/snow/puff_snow_wave_backdrop.dart';

void main() {
  testWidgets('PuffSnowWaveBackdrop renders across directional & size states',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PuffSnowWaveBackdrop(
            quality: SnowQuality.powder,
            hasChange: true,
            isLoading: false,
            zoneSize: 0.75,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PuffSnowWaveBackdrop), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: PuffSnowWaveBackdrop(
            quality: SnowQuality.springCorn,
            hasChange: false,
            isLoading: false,
            zoneSize: 0.35,
            guideRelativeAngleRad: 1.2,
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PuffSnowWaveBackdrop), findsOneWidget);
  });
}
