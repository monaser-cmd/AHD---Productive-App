import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:no_mercy_personal/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('starts without fabricated goals or daily tasks', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AhdApp());
    await tester.pumpAndSettle();

    expect(find.text('هذا الشهر يبدأ من هنا'), findsOneWidget);
    expect(find.text('قائمتك اليومية فارغة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('renders on a narrow phone without layout exceptions', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const AhdApp());
    await tester.pumpAndSettle();

    expect(find.text('عَهْد'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
