import 'package:material_ui/material_ui.dart';

enum BusStatus {
  waiting,
  arrived,
}

class BusInfo {
  const BusInfo({
    required this.number,
    this.bay,
    this.arrivedTimeAgo,
    this.bayColor,
  });

  final String number;
  BusStatus get status => bay == null ? BusStatus.waiting : BusStatus.arrived;

  final String? bay;

  final String? arrivedTimeAgo;

  final Color? bayColor;
}

List<double> calculatePosition(String bayNumber) {
  double xPercentage = 0.0;
  double yPercentage = 0.0;

  switch (bayNumber) {
    // T1, T2 and T3 are special cases
    case "T1":
      xPercentage = 0.86;
      yPercentage = 0.52;
      return [xPercentage, yPercentage];
    case "T2":
      xPercentage = 0.86;
      yPercentage = 0.37;
      return [xPercentage, yPercentage];
    case "T3":
      xPercentage = 0.86;
      yPercentage = 0.22;
      return [xPercentage, yPercentage];
  }
  final bayChar = bayNumber[0];
  final bayNum = int.parse(bayNumber.substring(1));
  xPercentage = 0.70 - (bayNum - 1) * 0.105;
  switch (bayChar) {
    case "A":
      yPercentage = 0.32;
      return [xPercentage, yPercentage];
    case "B":
      yPercentage = 0.42;
      return [xPercentage, yPercentage];
    case "C":
      yPercentage = 0.52;
      return [xPercentage, yPercentage];
  }
  return [xPercentage, yPercentage];
}
