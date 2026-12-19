import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'visits_cubit.dart';

class LogVisit extends StatefulWidget {
  const LogVisit({super.key});
  @override
  State<LogVisit> createState() => _LogVisitState();
}

class _LogVisitState extends State<LogVisit> {
  final form = GlobalKey<FormState>();
  String shop = '', note = '';
  String? outcome, error;
  bool saving = false;

  Future<void> save() async {
    if (saving || !form.currentState!.validate()) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read<VisitsCubit>().add(shop, outcome!, note);
      if (mounted) Navigator.pop(context);
    } on Exception {
      if (mounted) {
        setState(() {
          saving = false;
          error = 'Could not save. Check available storage and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: Scaffold(
      appBar: AppBar(title: const Text('Log visit')),
      body: SafeArea(
        child: AbsorbPointer(
          absorbing: saving,
          child: Form(
            key: form,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Shop name',
                    prefixIcon: Icon(Icons.storefront),
                  ),
                  textCapitalization: TextCapitalization.words,
                  onChanged: (v) => shop = v,
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter a shop name'
                      : null,
                ),
                const SizedBox(height: 24),
                FormField<String>(
                  validator: (v) => v == null ? 'Select an outcome' : null,
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Outcome',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final label in [
                            'Order placed',
                            'Follow up',
                            'Shop closed',
                            'No interest',
                          ])
                            ChoiceChip(
                              label: Text(label),
                              selected: outcome == label,
                              onSelected: (_) {
                                outcome = label;
                                field.didChange(label);
                              },
                            ),
                        ],
                      ),
                      if (field.hasError)
                        Text(
                          field.errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                    alignLabelWithHint: true,
                  ),
                  minLines: 3,
                  maxLines: 6,
                  onChanged: (v) => note = v,
                ),
                const SizedBox(height: 24),
                if (error != null) Text(error!),
                FilledButton.icon(
                  onPressed: saving ? null : save,
                  icon: const Icon(Icons.check),
                  label: Text(saving ? 'Saving…' : 'Save visit'),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Visits are saved on this phone before sync.',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
