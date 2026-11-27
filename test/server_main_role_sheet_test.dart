import 'package:disalive/domain/models/role_member.dart';
import 'package:disalive/presentation/features/server/widgets/server_main_role_sheet.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('main role selection marks align with the right edge', (
    tester,
  ) async {
    const role = RoleMember(id: 7, name: 'A very long main role name');

    Future<void> check(int? selectedRoleId, String key) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: CupertinoPageScaffold(
            child: ServerMainRoleSheet(
              roles: const [role],
              selectedRoleId: selectedRoleId,
            ),
          ),
        ),
      );
      final tile = find.byKey(ValueKey(key));
      final mark = find.descendant(
        of: tile,
        matching: find.byIcon(CupertinoIcons.check_mark_circled_solid),
      );
      expect(mark, findsOneWidget);
      expect(
        tester.getTopRight(tile).dx - tester.getTopRight(mark).dx,
        lessThan(30),
      );
    }

    await check(null, 'main_role_none');
    await check(7, 'main_role_7');
  });
}
