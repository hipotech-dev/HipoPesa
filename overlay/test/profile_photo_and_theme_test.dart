import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/core/theme/app_colors.dart';
import 'package:hipopesa/core/theme/app_theme.dart';
import 'package:hipopesa/shared/widgets/user_avatar.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  testApp('settings offers a profile photo upload', (tester) async {
    await pumpApp(tester);
    await tapAndSettle(tester, find.text('Profile').last);
    await tapAndSettle(tester, find.text('Settings'));
    expect(find.text('Profile photo'), findsOneWidget);
    expect(find.text('Upload photo'), findsOneWidget);
    // No photo yet, so there is nothing to remove.
    expect(find.text('Remove'), findsNothing);
  });

  testApp('avatar shows the initial when there is no photo', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: UserAvatar(name: 'amina'))));
    expect(find.text('A'), findsOneWidget);
  });

  test('auth and in-app screens share the same violet brand colour', () {
    for (final brightness in Brightness.values) {
      final theme = brightness == Brightness.light ? AppTheme.light() : AppTheme.dark();
      expect(theme.colorScheme.primary, AppColors.accent(brightness));
    }
  });
}
