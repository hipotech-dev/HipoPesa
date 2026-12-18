import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/shared/layout/fit_visible_width.dart';
import 'package:material_ui/material_ui.dart';

import 'support/test_app.dart';

void main() {
  testApp('narrows the app when the canvas is wider than the screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(428, 874);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => FitVisibleWidth(measure: (width, height) => 402, child: child!),
      home: const SizedBox.expand(key: Key('page')),
    ));

    expect(tester.getSize(find.byKey(const Key('page'))).width, 402);
    expect(MediaQuery.sizeOf(tester.element(find.byKey(const Key('page')))).width, 402);
  });
}
