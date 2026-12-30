import 'package:ethernia/app/app.dart';
import 'package:ethernia/app/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    rootBundle.clear();
  });

  testWidgets(
    'Creation screen omits back button and no-modifier race badge',
    (WidgetTester tester) async {
      await tester.pumpWidget(EtherniaApp(routerConfig: AppRouter.createRouter()));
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

      // 종족 → 직업 → 능력치 후보 단계 이동 후 1회 재추첨 확인
      await tester.tap(find.text('인간'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('전사'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();

      expect(find.text('능력치 후보 재추첨 (1회 남음)'), findsOneWidget);
      await tester.tap(find.text('능력치 후보 재추첨 (1회 남음)'));
      await tester.pumpAndSettle();
      expect(find.text('능력치 재추첨 완료 (0회 남음)'), findsOneWidget);
    },
  );

  testWidgets('TitleScreen opens Codex and Archive screens', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(EtherniaApp(routerConfig: AppRouter.createRouter()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('도감'));
    await tester.pumpAndSettle();
    expect(find.text('도감 (0 / 79)'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('보관함'));
    await tester.pumpAndSettle();
    expect(find.text('보관함 (0명)'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('환생 상점'));
    await tester.pumpAndSettle();
    expect(find.text('힘 기본 강화 [+0.5]'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('체력 효율 업그레이드 [+0.4]'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('체력 효율 업그레이드 [+0.4]'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('설정'));
    await tester.pumpAndSettle();
    expect(find.text('아카데미 프롤로그 기본 스킵'), findsOneWidget);
  });
}
