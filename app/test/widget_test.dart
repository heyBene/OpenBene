import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openbene_app/app/openbene_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('renders 4-tab shell with persistent E-STOP button', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const OpenBeneApp(autoInitialize: false));

    expect(find.text('驾驶'), findsOneWidget);
    expect(find.text('跟随'), findsOneWidget);
    expect(find.text('导航'), findsOneWidget);
    expect(find.text('设备与传输'), findsOneWidget);
    expect(find.text('急停'), findsOneWidget);

    await tester.tap(find.text('设备与传输'));
    await tester.pumpAndSettle();
    expect(find.text('OpenBot 底盘与校准'), findsOneWidget);
    expect(find.text('Zenoh PC 传输与录制'), findsOneWidget);
  });

  testWidgets('follow target picker searches and selects sports ball', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await tester.pumpWidget(const OpenBeneApp(autoInitialize: false));

    await tester.tap(find.text('跟随'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('follow_target_search_button')));
    await tester.pumpAndSettle();

    expect(find.text('选择跟随目标（COCO 80 类）'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('follow_target_search_field')),
      '球',
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('follow_target_option_sports ball')),
    );
    await tester.pumpAndSettle();
    await tester.pump();

    expect(find.text('选择跟随目标（COCO 80 类）'), findsNothing);
    expect(find.textContaining('目标：运动球'), findsOneWidget);

    await tester.tap(find.byKey(const Key('follow_target_search_button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('follow_target_search_field')),
      '水杯',
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const ValueKey<String>('follow_target_option_cup')),
    );
    await tester.pumpAndSettle();
    await tester.pump();

    expect(find.text('选择跟随目标（COCO 80 类）'), findsNothing);
    expect(find.textContaining('目标：杯子'), findsOneWidget);
  });
}
