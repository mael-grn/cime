import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Arrière-plan signature "Frosted Mesh Gradient" (DESIGN.md).
final class FrostedMeshBackground extends StatelessWidget {
  const FrostedMeshBackground({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppColors.frostedMeshGradient,
      ),
      child: child,
    );
  }
}
