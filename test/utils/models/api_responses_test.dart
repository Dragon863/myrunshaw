import 'package:flutter_test/flutter_test.dart';
import 'package:runshaw/utils/models/api_responses.dart';

void main() {
  test('bus arrivals read the fields returned by /api/bus', () {
    final bus = BusArrival.fromJson({
      'bus_id': '42',
      'bus_bay': 'A1',
      'arrival_time': '2026-12-17T15:45:00.0000000Z',
      'route_map': 'https://example.org/42',
    });
    expect(bus.arrivalTime, DateTime.utc(2026, 12, 17, 15, 45));
    expect(bus.routeMap, 'https://example.org/42');
  });

  test('bus arrivals ignore camelCase aliases', () {
    final bus = BusArrival.fromJson({
      'bus_id': '42',
      'bus_bay': '0',
      'arrivalTime': '2026-12-17T15:45:00Z',
      'routeMap': 'https://example.org/42',
    });
    expect(bus.arrivalTime, isNull);
    expect(bus.routeMap, isNull);
  });

  test('notices use the field names and boolean flags from /api/notices', () {
    final notice = InAppNoticeData.fromJson({
      'noticeId': 'review-01',
      'title': 'Review',
      'description': 'Leave a review',
      'android': false,
      'ios': true,
      'expires': '2026-12-24T00:00:00Z',
      'imageUrl': 'https://example.org/review.png',
      'linkText': 'Review now',
      'minVersion': '1.2.0',
      'maxversion': '1.3.0',
    });
    expect(notice.id, 'review-01');
    expect(notice.android, isFalse);
    expect(notice.ios, isTrue);
    expect(notice.imageUrl, 'https://example.org/review.png');
    expect(notice.linkText, 'Review now');
    expect(notice.minVersion, '1.2.0');
    expect(notice.maxVersion, isNull);
  });
}
