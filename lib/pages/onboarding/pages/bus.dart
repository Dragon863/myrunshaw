import 'package:material_ui/material_ui.dart';
import 'package:runshaw/pages/main/subpages/buses/bus_subscriptions.dart';

class OnBoardingBusStage extends StatelessWidget {
  const OnBoardingBusStage({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Center(
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: 150,
                  maxWidth: 250,
                ),
                child: Image.asset('assets/img/onboarding/bus-graphic.png'),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "Bus Tracking",
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "If you use the college bus services, you can subscribe to push notifications for when they arrive. Please add any you wish to subscribe to.",
              style: TextStyle(
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            const BusSubscriptions(centered: true),
          ],
        ),
      ),
    );
  }
}
