import 'dart:async';
import 'package:flutter/foundation.dart';

import 'sqlite_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path_provider/path_provider.dart';
import 'log_visit.dart';
import 'visit.dart';
import 'visits_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final root = await getApplicationSupportDirectory();
    final store = await SqliteStore.open(root);
    runApp(FieldLog(store, await store.read()));
  } catch (_) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Could not open saved visits.'),
                TextButton(onPressed: main, child: const Text('Try again')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

const ink = Color(0xff093e3a);

class FieldLog extends StatelessWidget {
  const FieldLog(this.store, this.rows, {super.key});
  final VisitStore store;
  final List<Visit> rows;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) => VisitsCubit(store, DemoEndpoint().send, rows),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FieldLog',
      theme: ThemeData(
        colorSchemeSeed: const Color(0xff00695c),
        scaffoldBackgroundColor: const Color(0xfff3f6f4),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 54),
            backgroundColor: ink,
          ),
        ),
      ),
      home: const Today(),
    ),
  );
}

class Today extends StatefulWidget {
  const Today({super.key});
  @override
  State<Today> createState() => _TodayState();
}

class _TodayState extends State<Today> {
  late final AppLifecycleListener listener;
  Timer? timer;
  void start() {
    timer?.cancel();
    final cubit = context.read<VisitsCubit>();
    unawaited(cubit.sync());
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      setState(() {}); // Refresh the day boundary even when the queue is empty.
      unawaited(cubit.sync());
    });
  }

  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(
      onPause: () => timer?.cancel(),
      onResume: () {
        setState(() {});
        start();
      },
    );
    start();
  }

  @override
  void dispose() {
    timer?.cancel();
    listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<VisitsCubit>();
    final state = cubit.state;
    final now = DateTime.now();
    final rows = state.today(now);
    final count = rows.where((v) => v.synced).length;
    return Scaffold(
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LogVisit()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Log visit'),
          ),
        ),
      ),
      body: SafeArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          itemCount: rows.isEmpty ? 2 : rows.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    MaterialLocalizations.of(context).formatFullDate(now),
                    style: const TextStyle(color: ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Today’s visits',
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: ink,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    decoration: BoxDecoration(
                      color: ink,
                      borderRadius: BorderRadius.circular(22),
                    ),
                    padding: const EdgeInsets.all(20),
                    child: DefaultTextStyle(
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$count of ${rows.length} synced today',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          LinearProgressIndicator(
                            value: rows.isEmpty ? 0 : count / rows.length,
                            color: const Color(0xffa7efbc),
                            backgroundColor: Colors.white24,
                          ),
                          if (state.pending > 0)
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    state.busy
                                        ? 'Syncing…'
                                        : '${state.pending} pending across all days',
                                  ),
                                ),
                                TextButton(
                                  onPressed: state.busy ? null : cubit.sync,
                                  child: const Text(
                                    'Retry',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          if (state.failed && state.pending > 0)
                            const Text(
                              'Saved locally. Retrying automatically.',
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (kDebugMode)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Simulate offline'),
                      value: state.offline,
                      onChanged: cubit.simulateOffline,
                    ),
                  const SizedBox(height: 6),
                ],
              );
            }
            if (rows.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Column(
                  children: [
                    Icon(Icons.storefront_outlined, size: 54, color: ink),
                    SizedBox(height: 12),
                    Text(
                      'No visits yet',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text('Log your first visit, even without signal.'),
                  ],
                ),
              );
            }
            final v = rows[index - 1];
            final color = v.synced ? ink : const Color(0xff945000);
            return Card(
              color: Colors.white,
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            v.shop,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                            ),
                          ),
                        ),
                        Text(TimeOfDay.fromDateTime(v.date).format(context)),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(v.outcome),
                    if (v.note.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          v.note,
                          style: const TextStyle(color: Colors.black54),
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          v.synced ? Icons.cloud_done_outlined : Icons.schedule,
                          color: color,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          v.synced ? 'Synced' : 'Pending',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
