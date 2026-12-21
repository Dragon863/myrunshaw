import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_list/individual_bus.dart';
import 'package:runshaw/pages/main/subpages/buses/buses_view_model.dart';
import 'package:runshaw/utils/theme/appbar.dart';
import 'package:runshaw/utils/widgets/loading_refresh_indicator.dart';

class BusListPage extends StatefulWidget {
  const BusListPage({super.key});

  @override
  State<BusListPage> createState() => _BusListPageState();
}

class _BusListPageState extends State<BusListPage> {
  String searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BusesViewModel>();
    final filteredBuses = vm.arrivals
        .where((bus) => bus.id.toLowerCase().contains(searchQuery))
        .toList();
    return Scaffold(
      appBar: const RunshawAppBar(
        title: "All Buses",
        automaticallyImplyLeading: true,
      ),
      body: Center(
        child: Container(
          constraints: const BoxConstraints(
            minWidth: 150,
            maxWidth: 750,
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: SearchBar(
                  onChanged: (query) =>
                      setState(() => searchQuery = query.toLowerCase()),
                  hintText: "Search for a bus",
                  leading: const Icon(Icons.search),
                  elevation: WidgetStateProperty.all(1.0),
                ),
              ),
              if (vm.failed)
                const Text('Refresh failed. Showing previous arrivals.'),
              Expanded(
                child: LoadingRefreshIndicator(
                  onRefresh: vm.refresh,
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: filteredBuses.length,
                    itemBuilder: (context, index) {
                      final bus = filteredBuses[index];
                      return ListTile(
                        title: Text(bus.id,
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(bus.bay ?? 'Not yet arrived'),
                        trailing: const Icon(Icons.keyboard_arrow_right),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => IndividualBusPage(
                                bay: bus.bay,
                                busNumber: bus.id,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
