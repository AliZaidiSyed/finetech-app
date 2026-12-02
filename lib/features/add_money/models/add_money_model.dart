import 'package:equatable/equatable.dart';

class AddMoneyModel extends Equatable {
  final int amount;

  static const int minAmount = 1;
  static const int maxAmount = 50000;

  const AddMoneyModel({this.amount = 0});

  String get currency => 'PKR';

  int get amountInMinorUnits => amount * 100;

  bool get isValidAmount => amount >= minAmount && amount <= maxAmount;

  AddMoneyModel copyWith({int? amount}) {
    return AddMoneyModel(amount: amount ?? this.amount);
  }

  @override
  List<Object?> get props => [amount];
}
