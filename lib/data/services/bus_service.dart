import 'dart:convert';
import 'package:runshaw/core/network/api_client.dart';
import 'package:runshaw/utils/models/api_responses.dart';

class BusService {
  BusService(this._client);
  final ApiClient _client;
  Future<List<BusArrival>> getBusArrivals() async {
    // returns all data, including updated at times
    final response = await _client.get('/api/bus');

    if (response.statusCode != 200) {
      throw "Failed to fetch bus arrivals";
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! List) throw const FormatException('Invalid arrivals');
    return decoded
        .whereType<Map>()
        .map((bus) => BusArrival.fromJson(Map<String, dynamic>.from(bus)))
        .toList(growable: false);
  }

  Future<String?> getBusFor(String userId) async {
    final response = await _client
        .get('/api/bus/for?user_id=${Uri.encodeQueryComponent(userId)}');

    if (response.statusCode != 200) return null;

    final body = jsonDecode(response.body);
    return body?.toString();
  }

  Future<List<String>> getAllSubscribedBuses() async {
    final response = await _client.get('/api/extra_buses/get');

    if (response.statusCode != 200) {
      throw "Failed to fetch buses";
    }

    final body = jsonDecode(response.body);
    List<String> buses = [];

    for (var bus in body) {
      buses.add(
        BusSubscriptionData.fromJson(Map<String, dynamic>.from(bus as Map))
            .busId,
      );
    }
    return buses;
  }

  Future<void> addBus(String busId) async {
    final response = await _client.post(
      '/api/extra_buses/add',
      body: {'bus_number': busId},
    );

    if (response.statusCode != 200) {
      throw humanResponse(response.body);
    }
  }

  Future<void> removeBus(String busId) async {
    final response = await _client.post(
      '/api/extra_buses/remove',
      body: {'bus_number': busId},
    );

    if (response.statusCode != 200) {
      throw humanResponse(response.body);
    }
  }

  Future<BusRoute> getStopsForBus(String busId) async {
    final response = await _client
        .get('/api/bus/stops?bus_id=${Uri.encodeQueryComponent(busId)}');

    if (response.statusCode != 200) {
      throw "Failed to fetch bus stops";
    }
    final body = jsonDecode(response.body);
    if (body is! Map) return const BusRoute(stops: [], description: '');
    return BusRoute.fromJson(Map<String, dynamic>.from(body));
  }
}
