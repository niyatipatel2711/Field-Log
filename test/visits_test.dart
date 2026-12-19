import 'dart:async';
import 'dart:io';
import 'package:field_log/main.dart';
import 'package:field_log/visit.dart';
import 'package:field_log/visits_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStore implements VisitStore {
  final data = <String, Visit>{};
  bool fail = false;
  @override
  Future<List<Visit>> read() async => data.values.toList();
  @override
  Future<void> write(Visit visit) async {
    if (fail) throw const FileSystemException();
    data[visit.id] = visit;
  }
}

void main() {
  final old = Visit(
    'old',
    'Corner',
    'Shop closed',
    'Return tomorrow',
    DateTime(2020),
  );
  test(
    'failed upload survives Cubit recreation and retries yesterday’s row once',
    () async {
      final store = MemoryStore();
      await store.write(old);
      final ids = <String>[];
      final first = VisitsCubit(store, (v) async {
        ids.add(v.id);
        throw TimeoutException('offline');
      }, await store.read());
      await first.sync();
      expect(first.state.failed, isTrue);
      await first.close();
      final reopened = store;
      final second = VisitsCubit(reopened, (v) async {
        ids.add(v.id);
      }, await reopened.read());
      expect(second.state.pending, 1);
      expect(second.state.today(DateTime.now()), isEmpty);
      await second.sync();
      await second.sync();
      expect(ids, ['old', 'old']);
      final saved = (await reopened.read()).single;
      expect(saved.synced, isTrue);
      expect(saved.note, old.note);
      await second.close();
    },
  );

  test(
    'overlapping retry keeps a concurrent save and sends each ID once',
    () async {
      final store = MemoryStore();
      final gate = Completer<void>();
      final ids = <String>[];
      final cubit = VisitsCubit(store, (v) async {
        ids.add(v.id);
        await gate.future;
      }, [old]);
      final syncing = cubit.sync();
      await cubit.add('Market', 'Follow up', '');
      await cubit.sync();
      gate.complete();
      await syncing;
      expect(cubit.state.pending, 1);
      await cubit.sync();
      expect(ids, ['old', cubit.state.rows.first.id]);
      expect(cubit.state.pending, 0);
      await cubit.close();
    },
  );

  testWidgets('validate, recover from disk error, save offline and reconnect', (
    tester,
  ) async {
    final store = MemoryStore();
    await tester.pumpWidget(FieldLog(store, []));
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('Simulate offline');
    await tap('Log visit');
    await tap('Save visit');
    expect(find.text('Enter a shop name'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'Green Mart');
    await tap('Order placed');
    store.fail = true;
    await tap('Save visit');
    expect(find.textContaining('Could not save'), findsOneWidget);
    store.fail = false;
    await tap('Save visit');
    expect(find.text('Green Mart'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    await tap('Simulate offline');
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Synced'), findsOneWidget);
    expect(store.data.values.single.synced, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('foreground timer retries an uncommitted acknowledgement', (
    tester,
  ) async {
    final store = MemoryStore()..fail = true;
    store.data[old.id] = old;
    await tester.pumpWidget(FieldLog(store, [old]));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.textContaining('Retrying automatically'), findsOneWidget);
    expect(store.data[old.id]!.synced, isFalse);
    store.fail = false;
    await tester.pump(const Duration(seconds: 9));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(store.data[old.id]!.synced, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
