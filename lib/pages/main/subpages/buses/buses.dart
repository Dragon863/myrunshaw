import 'buses_view_model.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_list/bus_list.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_list/individual_bus.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_widgets.dart';
import 'package:runshaw/pages/main/subpages/buses/helpers.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/utils/config.dart';
import 'package:runshaw/utils/theme/theme_provider.dart';
import 'package:timeago/timeago.dart' as timeago;

class BusesPage extends StatelessWidget {
  const BusesPage({super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (context) =>
            BusesViewModel(context.read<BusRepository>())..start(),
        child: const _BusMap(),
      );
}

class _BusMap extends StatelessWidget {
  const _BusMap();

  Widget _pin(String bay, Color busColor) {
    final position = calculatePosition(bay);
    final xPercentage = position[0];
    final yPercentage = position[1];

    return Positioned.fill(
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Padding(
            padding: EdgeInsets.only(
              top: constraints.biggest.height * yPercentage,
              bottom: constraints.biggest.height * (1 - yPercentage),
              left:
                  xPercentage > 0 ? constraints.biggest.width * xPercentage : 0,
              right: xPercentage < 0
                  ? constraints.biggest.width * -xPercentage
                  : 0,
            ),
            child: Icon(
              Icons.location_pin,
              size: constraints.biggest.height * 0.15,
              color: busColor,
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<BusesViewModel>();
    final colors = MyRunshawConfig.busBayColors;
    final arrivalText = '${vm.arrivedCount}/${vm.arrivals.length} arrived';
    return Scaffold(
      body: SingleChildScrollView(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(
              minWidth: 150,
              maxWidth: 1000,
            ),
            child: Column(
              children: [
                Stack(
                  children: [
                    context.read<ThemeProvider>().isLightMode
                        ? Image.asset(
                            "assets/img/busesmap.png",
                            width: double.infinity,
                            fit: BoxFit.cover,
                          )
                        : Image.asset(
                            "assets/img/busesmap-dark.png",
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                    for (final (i, bus) in vm.subscribed.indexed)
                      if (bus.bay case final String bay)
                        if (RegExp(r'^(?:[ABC][0-9]+|T[123])$').hasMatch(bay))
                          _pin(bay, colors[i % colors.length]),
                  ],
                ),
                const SizedBox(height: 12),
                if (vm.loading)
                  const Padding(
                      padding: EdgeInsets.all(8), child: LoadingIndicator()),
                if (vm.failed)
                  Text(vm.arrivals.isEmpty
                      ? 'Could not load bus arrivals. Tap refresh to retry.'
                      : 'Refresh failed. Showing previous arrivals.'),
                if (!vm.loading && !vm.failed && vm.subscribed.isEmpty)
                  const Text(
                    'Use the settings to add a bus!',
                    style: TextStyle(fontSize: 24, fontStyle: FontStyle.italic),
                  ),
                for (final (i, bus) in vm.subscribed.indexed)
                  BusCard(
                    bus: BusInfo(
                      number: bus.id,
                      bay: bus.bay,
                      bayColor: colors[i % colors.length],
                      arrivedTimeAgo: bus.arrivalTime == null
                          ? null
                          : timeago.format(bus.arrivalTime!),
                    ),
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => IndividualBusPage(
                              busNumber: bus.id,
                              bay: bus.bay,
                              color: colors[i % colors.length]),
                        )),
                  ),
                const SizedBox(height: 6),
                if (vm.arrivals.isNotEmpty)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Text(
                          "$arrivalText  •",
                          style: TextStyle(
                            fontSize: 14,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  ChangeNotifierProvider.value(
                                      value: vm, child: const BusListPage()),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(
                              top: 8.0, bottom: 8.0, right: 8.0),
                          child: Text(
                            'View All',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFD94040),
                              decoration: TextDecoration.underline,
                              decorationColor: const Color(0xFFD94040),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: vm.refresh,
        child: const Icon(Icons.refresh),
      ),
    );
  }
}
