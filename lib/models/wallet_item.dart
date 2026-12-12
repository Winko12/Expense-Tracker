import 'package:hive/hive.dart';

import '../data/stored_object.dart';

part 'wallet_item.g.dart';

@HiveType(typeId: 3) // Transaction=0, Category=1, Debt=2, Wallet=3
class WalletItem extends StoredObject {
  @HiveField(0)
  String id;

  @HiveField(1)
  String name;

  WalletItem({required this.id, required this.name});

  WalletItem copy() => WalletItem(id: id, name: name);
}
