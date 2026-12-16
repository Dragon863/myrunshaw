import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:runshaw/data/repositories/timetable_repository.dart';

Future<void> syncFromUrl(String icalUrl, BuildContext context) async {
  final TimetableRepository api = context.read<TimetableRepository>();
  await api.associateTimetableUrl(icalUrl);
}
