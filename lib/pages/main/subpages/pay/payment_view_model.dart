import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:runshaw/data/repositories/payment_repository.dart';
import 'package:runshaw/utils/models/exceptions.dart';
import 'package:runshaw/utils/models/transaction.dart';

class PaymentViewModel extends ChangeNotifier {
  PaymentViewModel(this._payments);
  final PaymentRepository _payments;
  bool _disposed = false;
  bool _busy = false;
  bool loadingBalance = true;
  bool loadingTransactions = true;
  String? balance;
  String? transactionError;
  List<Transaction> transactions = const [];

  Future<void> refresh() async {
    if (_busy || _disposed) return;
    _busy = true;
    loadingBalance = loadingTransactions = true;
    notifyListeners();
    await Future.wait([_balance(), _transactions()]);
    _busy = false;
  }

  Future<void> _balance() async {
    try {
      balance = (await _payments.getRunshawPayBalance())?.replaceAll('£', '');
    } catch (_) {
      balance = null;
    } finally {
      loadingBalance = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> _transactions() async {
    transactionError = null;
    try {
      final rows = (await _payments.getRunshawPayTransactions()).toList();
      final format = DateFormat('dd/MM/yyyy');
      rows.removeWhere((row) => format.tryParse(row.date) == null);
      rows.sort((a, b) => format.parse(b.date).compareTo(format.parse(a.date)));
      transactions = List.unmodifiable(rows);
    } catch (e) {
      transactionError =
          e is RunshawPayException ? e.cause : 'Could not load transactions.';
    } finally {
      loadingTransactions = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
