import 'dart:convert';
import 'dart:io';
import 'package:sqflite/sqflite.dart';
import 'visit.dart';

class SqliteStore implements VisitStore {
  SqliteStore._(this._db);
  final Database _db;

  static Future<SqliteStore> open(Directory root) async {
    final db = await openDatabase(
      '${root.path}/field_log.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''CREATE TABLE visits (
          id TEXT PRIMARY KEY NOT NULL,
          shop TEXT NOT NULL,
          outcome TEXT NOT NULL,
          note TEXT NOT NULL,
          visited_us INTEGER NOT NULL,
          synced INTEGER NOT NULL CHECK(synced IN (0,1))
        )''');
        await db.execute('CREATE INDEX visits_date ON visits(visited_us DESC)');
        // sqflite wraps onCreate in a transaction. If any import fails,
        // opening fails and the original files are left intact for retry.
        final legacy = Directory('${root.path}/visits');
        if (!await legacy.exists()) return;
        await for (final file in legacy.list(followLinks: false)) {
          if (file is! File || !file.path.endsWith('.json')) continue;
          final visit = Visit.fromJson(jsonDecode(await file.readAsString()));
          if (file.path != '${legacy.path}/${visit.id}.json') {
            throw const FormatException('Unexpected visit ID');
          }
          await db.insert('visits', _values(visit));
        }
      },
    );
    return SqliteStore._(db);
  }

  static Map<String, Object> _values(Visit v) => {
    'id': v.id,
    'shop': v.shop,
    'outcome': v.outcome,
    'note': v.note,
    'visited_us': v.date.microsecondsSinceEpoch,
    'synced': v.synced ? 1 : 0,
  };

  @override
  Future<List<Visit>> read() async {
    final rows = await _db.query('visits', orderBy: 'visited_us DESC');
    return [
      for (final row in rows)
        Visit(
          row['id'] as String,
          row['shop'] as String,
          row['outcome'] as String,
          row['note'] as String,
          DateTime.fromMicrosecondsSinceEpoch(row['visited_us'] as int),
          synced: row['synced'] == 1,
        ),
    ];
  }

  @override
  Future<void> write(Visit visit) async {
    if (!visit.synced) {
      await _db.insert('visits', _values(visit));
      return;
    }
    final count = await _db.update(
      'visits',
      {'synced': 1},
      where: 'id = ?',
      whereArgs: [visit.id],
    );
    if (count != 1) throw Exception('Missing visit during sync');
  }

  Future<void> close() => _db.close();
}
