class Visit {
  const Visit(
    this.id,
    this.shop,
    this.outcome,
    this.note,
    this.date, {
    this.synced = false,
  });
  final String id, shop, outcome, note;
  final DateTime date;
  final bool synced;

  Visit acknowledged() => Visit(id, shop, outcome, note, date, synced: true);

  Map<String, dynamic> toJson() => {
    'id': id,
    'shop': shop,
    'outcome': outcome,
    'note': note,
    'date': date.toUtc().toIso8601String(),
    'synced': synced,
  };

  factory Visit.fromJson(Map<String, dynamic> data) => Visit(
    data['id'],
    data['shop'],
    data['outcome'],
    data['note'],
    DateTime.parse(data['date']).toLocal(),
    synced: data['synced'],
  );
}

abstract interface class VisitStore {
  Future<List<Visit>> read();
  Future<void> write(Visit visit);
}
