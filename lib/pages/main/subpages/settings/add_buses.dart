import 'package:material_ui/material_ui.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_subscriptions.dart';
import 'package:runshaw/utils/theme/appbar.dart';

class ExtraBusPage extends StatelessWidget {
  const ExtraBusPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const RunshawAppBar(title: "My Buses"),
      body: SingleChildScrollView(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Container(
              constraints: const BoxConstraints(
                minWidth: 150,
                maxWidth: 700,
              ),
              child: Column(
                children: [
                  const SizedBox(height: 18),
                  Text(
                    "Use this page to add or remove extra buses you want push notifications for! These will show up in the 'Buses' page on the sidebar.",
                    style: TextStyle(
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const BusSubscriptions(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
