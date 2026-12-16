import 'package:runshaw/data/services/bus_service.dart';
import 'package:runshaw/data/repositories/bus_repository.dart';
import 'package:runshaw/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:runshaw/core/auth/token_storage.dart';
import 'package:runshaw/pages/main/subpages/buses/buses_view_model.dart';
import 'package:runshaw/pages/main/subpages/buses/subscriptions_view_model.dart';
import 'package:runshaw/utils/models/api_responses.dart';

class _Storage extends TokenStorage {
  @override
  Future<Tokens?> restore() async => (jwt: 'demo', refresh: null);
}

void main() {
  test('waiting is normalized at the boundary and missing bays are invalid',
      () {
    expect(BusArrival.parseBay('0'), isNull);
    expect(BusArrival.parseBay('T2'), 'T2');
    expect(() => BusArrival.parseBay(null), throwsFormatException);
  });

  test(
      'sync seeds subscriptions, polls share arrivals and retain previous data on failure',
      () async {
    var arrivals = 0;
    var subscriptions = 0;
    var fail = false;
    final client = ApiClient(
        storage: _Storage(),
        transport: MockClient((r) async {
          switch (r.url.path) {
            case '/api/bus':
              arrivals++;
              if (fail) return http.Response('', 503);
              return http.Response(
                  '[{"bus_id":"10","bus_bay":"0"},{"bus_id":"11","bus_bay":"A1"}]',
                  200);
            case '/api/extra_buses/get':
              subscriptions++;
              return http.Response('[{"bus":"11"}]', 200);
            case '/api/extra_buses/add':
              return http.Response('{}', 200);
            default:
              throw StateError('Unexpected request');
          }
        }));
    addTearDown(client.dispose);
    final buses = BusRepository(BusService(client));
    await client.session.restore();
    buses.seed({'10': null});
    final vm = BusesViewModel(buses);
    addTearDown(vm.dispose);
    final refresh = vm.refresh(fetchSubscriptions: false);
    await buses.getBusArrivals();
    await refresh;
    expect(subscriptions, 0);
    expect(arrivals, 1);
    expect(vm.subscribed.single.id, '10');
    expect(vm.arrivedCount, 1);
    fail = true;
    await vm.refresh(fetchSubscriptions: false);
    expect(vm.failed, isTrue);
    expect(vm.arrivals.length, 2);
    expect(vm.loading, isFalse);
    fail = false;
    await buses.addBus('11');
    await vm.refresh(fetchSubscriptions: false);
    expect(vm.failed, isFalse);
    expect(subscriptions, 1);
    expect(vm.subscribed.single.bay, 'A1');
  });

  test('subscription changes are reflected only after the backend accepts them',
      () async {
    var reject = true;
    final client = ApiClient(
        storage: _Storage(),
        transport: MockClient((request) async {
          switch (request.url.path) {
            case '/api/bus':
              return http.Response('[{"bus_id":"42","bus_bay":"T2"}]', 200);
            case '/api/extra_buses/get':
              return http.Response('[]', 200);
            case '/api/extra_buses/add':
              expect(request.body, '{"bus_number":"42"}');
              if (reject) return http.Response('{"detail":"Try again"}', 400);
              return http.Response('{}', 200);
            case '/api/extra_buses/remove':
              expect(request.body, '{"bus_number":"42"}');
              return http.Response('{}', 200);
            default:
              throw StateError('Unexpected request');
          }
        }));
    addTearDown(client.dispose);
    await client.session.restore();
    final vm = SubscriptionsViewModel(BusRepository(BusService(client)));
    addTearDown(vm.dispose);
    await vm.load();
    expect(vm.available, ['42']);
    await vm.add('42');
    expect(vm.error, 'Try again');
    expect(vm.subscribed, isEmpty);
    reject = false;
    await vm.add('42');
    expect(vm.error, isNull);
    expect(vm.subscribed, ['42']);
    await vm.remove('42');
    expect(vm.subscribed, isEmpty);
  });

  testWidgets('polls arrivals every ten seconds until disposal',
      (tester) async {
    final buses = _PollingRepository();
    final vm = BusesViewModel(buses)..start();
    await tester.pump();
    expect(buses.requests, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(buses.requests, 2);
    vm.dispose();
    await tester.pump(const Duration(seconds: 10));
    expect(buses.requests, 2);
  });
}

class _PollingRepository extends Fake implements BusRepository {
  int requests = 0;

  @override
  Future<List<String>> getAllSubscribedBuses({bool refresh = false}) async =>
      ['42'];

  @override
  Future<List<BusArrival>> getBusArrivals() async {
    requests++;
    return [];
  }
}
