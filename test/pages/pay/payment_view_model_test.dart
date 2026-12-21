import 'package:flutter_test/flutter_test.dart';
import 'package:runshaw/data/repositories/payment_repository.dart';
import 'package:runshaw/pages/main/subpages/pay/payment_view_model.dart';
import 'package:runshaw/utils/models/transaction.dart';

class _Payments extends Fake implements PaymentRepository {
  @override
  Future<String?> getRunshawPayBalance() async => '£4.20';
  @override
  Future<List<Transaction>> getRunshawPayTransactions() async =>
      throw Exception();
}

void main() {
  test('transaction failure does not overwrite a successful balance', () async {
    final vm = PaymentViewModel(_Payments());
    addTearDown(vm.dispose);
    await vm.refresh();
    expect(vm.balance, '4.20');
    expect(vm.loadingBalance, isFalse);
    expect(vm.loadingTransactions, isFalse);
    expect(vm.transactionError, isNotNull);
  });
}
