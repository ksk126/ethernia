import 'package:ethernia/app/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
    'Creation screen omits back button and no-modifier race badge',
    (WidgetTester tester) async {
      await tester.pumpWidget(const EtherniaApp());
      await tester.pumpAndSettle();

      expect(find.text('ETHERNIA'), findsOneWidget);
      expect(find.text('CHRONICLES'), findsOneWidget);
      expect(find.text('새 인생 시작'), findsOneWidget);
      expect(find.text('이어하기'), findsOneWidget);

      await tester.tap(find.text('새 인생 시작'));
      await tester.pumpAndSettle();

      expect(find.text('캐릭터 생성'), findsOneWidget);
      expect(find.text('이전'), findsNothing);
      expect(find.text('다음'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '에드릭');
      await tester.pumpAndSettle();
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();

      expect(find.text('종족을 선택하세요'), findsOneWidget);
      expect(find.text('인간'), findsOneWidget);
      expect(find.text('엘프'), findsOneWidget);
      expect(find.text('수인'), findsOneWidget);
      expect(find.text('능력치 보정 없음'), findsNothing);
      expect(find.text('이전'), findsNothing);
      expect(find.text('다음'), findsOneWidget);
    },
  );
}
