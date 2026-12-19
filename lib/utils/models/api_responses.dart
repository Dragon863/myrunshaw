class BusArrival {
  const BusArrival({
    required this.id,
    required this.bay,
    required this.arrivalTime,
    this.routeMap,
  });

  final String id;

  /// null is the sole representation of a waiting bus in the app.
  final String? bay;

  static String? parseBay(Object? value) {
    if (value is! String || value.isEmpty) {
      throw const FormatException('Missing bus bay');
    }
    return value == '0' ? null : value;
  }

  final DateTime? arrivalTime;
  final String? routeMap;

  factory BusArrival.fromJson(Map<String, dynamic> json) => BusArrival(
        id: json['bus_id'] as String,
        bay: parseBay(json['bus_bay']),
        arrivalTime: DateTime.tryParse(json['arrival_time'] as String? ?? ''),
        routeMap: json['route_map'] as String?,
      );
}

class BusSubscriptionData {
  const BusSubscriptionData(this.busId);

  final String busId;

  factory BusSubscriptionData.fromJson(Map<String, dynamic> json) =>
      BusSubscriptionData(json['bus']?.toString() ?? '');
}

class BusStop {
  const BusStop({
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  final String name;
  final double latitude;
  final double longitude;

  factory BusStop.fromJson(Map<String, dynamic> json) => BusStop(
        name: json['name']?.toString() ?? '',
        latitude: _readDouble(json['latitude']),
        longitude: _readDouble(json['longitude']),
      );
}

class BusRoute {
  const BusRoute({required this.stops, required this.description});

  final List<BusStop> stops;
  final String description;

  factory BusRoute.fromJson(Map<String, dynamic> json) {
    final rawStops = json['stops'];
    return BusRoute(
      stops: rawStops is List
          ? rawStops
              .whereType<Map>()
              .map((stop) => BusStop.fromJson(_asJsonMap(stop)))
              .toList(growable: false)
          : const [],
      description: json['description']?.toString() ?? '',
    );
  }
}

class InAppNoticeData {
  const InAppNoticeData({
    required this.id,
    required this.title,
    required this.description,
    required this.android,
    required this.ios,
    this.expires,
    this.imageUrl,
    this.link,
    this.linkText,
    this.minVersion,
    this.maxVersion,
  });

  final String id;
  final String title;
  final String description;
  final bool android;
  final bool ios;
  final DateTime? expires;
  final String? imageUrl;
  final String? link;
  final String? linkText;
  final String? minVersion;
  final String? maxVersion;

  factory InAppNoticeData.fromJson(Map<String, dynamic> json) =>
      InAppNoticeData(
        id: json['noticeId'] as String,
        title: json['title'] as String,
        description: json['description'] as String,
        android: json['android'] as bool,
        ios: json['ios'] as bool,
        expires: DateTime.tryParse(json['expires'] as String? ?? ''),
        imageUrl: json['imageUrl'] as String?,
        link: json['link'] as String?,
        linkText: json['linkText'] as String?,
        minVersion: json['minVersion'] as String?,
        maxVersion: json['maxVersion'] as String?,
      );
}

double _readDouble(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

Map<String, dynamic> _asJsonMap(Map value) =>
    value.map((key, value) => MapEntry('$key', value));
