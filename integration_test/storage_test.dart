import 'dart:convert';
import 'dart:io';
import 'package:field_log/sqlite_store.dart';
import 'package:field_log/visit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('imports JSON once and preserves sync state after reopening', (
    _,
  ) async {
    final root = await Directory.systemTemp.createTemp('fieldlog');
    addTearDown(() => root.delete(recursive: true));
    final folder = await Directory('${root.path}/visits').create();
    final old = Visit(
      'old',
      'Market',
      'Follow up',
      'Call back',
      DateTime(2020),
    );
    await File('${folder.path}/old.json').writeAsString(jsonEncode(old));
    final db = await SqliteStore.open(root);
    final imported = (await db.read()).single;
    expect(imported.toJson(), old.toJson());
    await db.write(imported.acknowledged());
    final latest = Visit('new', 'Bakery', 'Shop closed', '', DateTime.now());
    await db.write(latest);
    await db.close();
    final reopened = await SqliteStore.open(root);
    addTearDown(reopened.close);
    expect((await reopened.read()).map((v) => v.toJson()).toList(), [
      latest.toJson(),
      old.acknowledged().toJson(),
    ]);
  });
}
