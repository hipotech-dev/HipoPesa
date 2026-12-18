import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

/// Round avatar: the user's photo when there is one, otherwise their initial
/// on the brand gradient.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.name, this.photo, this.size = 44});

  /// Display name (or email); only the first letter is used.
  final String name;
  final Uint8List? photo;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? null : trimmed.substring(0, 1).toUpperCase();
    final fallback = initial == null
        ? Icon(Icons.person_outline, size: size * 0.5, color: AppColors.white)
        : Text(
            initial,
            style: TextStyle(color: AppColors.white, fontWeight: FontWeight.w700, fontSize: size * 0.4),
          );

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.violet, AppColors.violetDeep],
        ),
      ),
      child: photo == null
          ? fallback
          : Image.memory(
              photo!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (context, error, stack) => fallback,
            ),
    );
  }
}
