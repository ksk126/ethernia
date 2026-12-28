import 'package:ethernia/app/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('TitleScreen displays Ethernia branding and navigates to creation', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const EtherniaApp());
    await tester.pumpAndSettle();

    expect(find.text('ETHERNIA'), findsOneWidget);
    expect(find.text('CHRONICLES'), findsOneWidget);
    expect(find.text('새 인생 시작'), findsOneWidget);
    expect(find.text('이어하기'), findsOneWidget);

    await tester.tap(find.text('새 인생 시작'));
    await tester.pumpAndSettle();

    expect(find.text('캐릭터 생성'), findsOneWidget);
    expect(find.text('당신의 이름은 무엇입니까?'), findsOneWidget);
  });
}
