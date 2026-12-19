import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'subscriptions_view_model.dart';

class BusSubscriptions extends StatelessWidget {
  const BusSubscriptions({super.key, this.centered = false});
  final bool centered;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) =>
            SubscriptionsViewModel(context.read<BusRepository>())..load(),
        child: _SubscriptionList(centered: centered),
      );
}

class _SubscriptionList extends StatelessWidget {
  const _SubscriptionList({required this.centered});
  final bool centered;

  Future<String?> _pickBus(BuildContext context, List<String> available) {
    final formKey = GlobalKey<FormState>();
    String? busNumber;
    return showDialog<String>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text("Add a Bus"),
            content: Form(
              key: formKey,
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: FormField<String>(
                  initialValue: busNumber,
                  validator: (value) =>
                      value == null ? 'Please select bus.' : null,
                  builder: (field) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownMenu<String>(
                        initialSelection: field.value,
                        expandedInsets: EdgeInsets.zero,
                        hintText: 'Select Your Bus',
                        inputDecorationTheme: InputDecorationTheme(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        dropdownMenuEntries: available
                            .map((item) => DropdownMenuEntry<String>(
                                  value: item,
                                  label: item,
                                ))
                            .toList(),
                        onSelected: (value) {
                          field.didChange(value);
                          busNumber = value;
                        },
                      ),
                      if (field.errorText != null)
                        Padding(
                          padding: const EdgeInsets.only(left: 12, top: 8),
                          child: Text(
                            field.errorText!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(context, busNumber);
                  }
                },
                child: const Text('Add'),
              ),
            ],
          );
        });
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SubscriptionsViewModel>();
    return Column(children: [
      for (final id in vm.subscribed)
        ListTile(
          title: Text(id),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Remove bus $id',
            onPressed: vm.busy ? null : () => vm.remove(id),
          ),
        ),
      if (vm.error != null) Text(vm.error!),
      if (vm.busy)
        const SizedBox.square(dimension: 52, child: LoadingIndicator())
      else if (vm.available.isEmpty)
        TextButton(onPressed: vm.load, child: const Text('Reload buses'))
      else
        Align(
          alignment: centered ? Alignment.center : Alignment.centerRight,
          child: ElevatedButton(
            onPressed: () async {
              final id = await _pickBus(context, vm.available);
              if (id != null && context.mounted) await vm.add(id);
            },
            child: Text(centered ? 'Add a Bus' : 'Add Bus'),
          ),
        ),
    ]);
  }
}
