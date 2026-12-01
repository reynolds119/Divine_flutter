import 'package:flutter_test/flutter_test.dart';

import 'package:divine_passport/core/session.dart';
import 'package:divine_passport/main.dart';

void main() {
  testWidgets('app builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(DivinePassportApp(session: Session()));
    expect(find.byType(DivinePassportApp), findsOneWidget);
  });
}
