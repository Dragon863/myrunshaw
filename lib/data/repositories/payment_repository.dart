import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:runshaw/utils/models/exceptions.dart';
import 'package:runshaw/utils/models/transaction.dart';
import 'package:runshaw/utils/widgets/runshaw_pay_widget_sync.dart';
import 'package:runshaw/core/network/api_client.dart';

class PaymentRepository {
  PaymentRepository(this._client);
  final ApiClient _client;

  // Retry only transient failures on read-only payment endpoints.
  Future<http.Response> _apiGetWithRetry(String endpoint) async {
    try {
      final response = await _client.get(endpoint);
      if (response.statusCode < 500 && response.statusCode != 408) {
        return response;
      }
    } on http.ClientException {
      // One more attempt for a failed connection.
    }
    return _client.get(endpoint);
  }

  Future<String?> getRunshawPayBalance() async {
    try {
      final response = await _apiGetWithRetry('/api/payments/balance');

      if (response.statusCode != 200) {
        await RunshawPayWidgetSync.saveWidgetPayload(
            balance: null, status: 'error');
        return null;
      } else {
        final decoded = jsonDecode(utf8.decode(response.bodyBytes));
        if (decoded is! Map || decoded['balance'] == null) {
          throw const FormatException('Balance response is malformed');
        }
        final String balance = decoded['balance'].toString();
        await RunshawPayWidgetSync.saveWidgetPayload(
          balance: balance,
          status: 'ok',
        );
        return balance;
      }
    } catch (e) {
      await RunshawPayWidgetSync.saveWidgetPayload(
          balance: null, status: 'error');
      return null;
    }
  }

  Future<List<Transaction>> getRunshawPayTransactions() async {
    final response = await _apiGetWithRetry('/api/payments/transactions');

    if (response.statusCode != 200) {
      throw RunshawPayException(humanResponse(response.body));
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) return const [];

    final toReturn = <Transaction>[];
    for (final transaction in decoded.whereType<Map>()) {
      final typed =
          Transaction.fromJson(Map<String, dynamic>.from(transaction));
      if (typed.amount == "Err" || typed.balance == "Err") {
        // API response for failure parsing - just skip it
        continue;
      }
      toReturn.add(typed);
    }

    return toReturn;
  }

  Future<String> getRunshawPayTopupUrl() async {
    final response = await _client.get('/api/payments/deeplink');

    if (response.statusCode != 200) {
      throw RunshawPayException(humanResponse(response.body));
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is Map && decoded['deeplink'] != null) {
      return decoded['deeplink'].toString();
    }
    throw RunshawPayException('The payment link response was malformed.');
  }
}
