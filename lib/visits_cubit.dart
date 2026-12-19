import 'dart:async';
import 'dart:io';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import 'visit.dart';

class DemoEndpoint {
  final received = <String, Visit>{};
  Future<void> send(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 650));
    received[visit.id] = visit;
  }
}

class VisitsState {
  const VisitsState(
    this.rows, {
    this.busy = false,
    this.offline = false,
    this.failed = false,
  });
  final List<Visit> rows;
  final bool busy, offline, failed;
  int get pending => rows.where((v) => !v.synced).length;
  List<Visit> today(DateTime now) => rows
      .where(
        (v) =>
            v.date.year == now.year &&
            v.date.month == now.month &&
            v.date.day == now.day,
      )
      .toList();
  VisitsState copy({
    List<Visit>? rows,
    bool? busy,
    bool? offline,
    bool? failed,
  }) => VisitsState(
    rows ?? this.rows,
    busy: busy ?? this.busy,
    offline: offline ?? this.offline,
    failed: failed ?? this.failed,
  );
}

class VisitsCubit extends Cubit<VisitsState> {
  VisitsCubit(this.store, this.send, List<Visit> rows)
    : super(VisitsState(rows));
  final VisitStore store;
  final Future<void> Function(Visit) send;

  Future<void> add(String shop, String outcome, String note) async {
    final visit = Visit(
      const Uuid().v4(),
      shop.trim(),
      outcome,
      note.trim(),
      DateTime.now(),
    );
    await store.write(visit);
    if (isClosed) return;
    emit(state.copy(rows: [visit, ...state.rows]));
    unawaited(sync());
  }

  void simulateOffline(bool value) {
    emit(state.copy(offline: value));
    if (!value) unawaited(sync());
  }

  Future<void> sync() async {
    if (isClosed || state.busy || state.pending == 0) return;
    emit(state.copy(busy: true));
    var failed = false;
    try {
      for (final visit in state.rows.where((v) => !v.synced)) {
        if (isClosed) return;
        try {
          if (state.offline) throw const SocketException('Simulated outage');
          await send(visit).timeout(const Duration(seconds: 8));
          if (state.offline) throw const SocketException('Connection lost');
          final saved = visit.acknowledged();
          await store.write(saved);
          if (isClosed) return;
          // A new visit may have been saved while this request was in flight.
          emit(
            state.copy(
              rows: [
                for (final row in state.rows) row.id == saved.id ? saved : row,
              ],
            ),
          );
        } on Exception {
          failed = true;
          if (state.offline) break;
        }
      }
    } finally {
      if (!isClosed) emit(state.copy(busy: false, failed: failed));
    }
  }
}
