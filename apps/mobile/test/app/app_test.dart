import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/app/app.dart';

void main() {
  testWidgets('app boots with Vietnamese locale', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: HouseKeeperApp()));
    await tester.pumpAndSettle();
    expect(find.text('HouseKeeper'), findsOneWidget);
  });
}
