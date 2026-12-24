import 'dart:async';
import 'dart:typed_data';

import 'package:osm_pod/data/cloud_sync.dart';
import 'package:osm_pod/state/purchases.dart';

/// iCloud のキー値の代わり（同じ値を2台で共有するときは同じものを渡す）。
class FakeCloudStore implements CloudKeyValueStore {
  bool available = true;
  Uint8List? data;
  double timestamp = 0;
  var writes = 0;
  final _changes = StreamController<void>.broadcast();

  void announceChange() => _changes.add(null);

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<({Uint8List? data, double timestamp})> read() async =>
      (data: data, timestamp: timestamp);

  @override
  Future<double> readTimestamp() async => timestamp;

  @override
  Future<void> write(Uint8List data, double timestamp) async {
    this.data = data;
    this.timestamp = timestamp;
    writes++;
  }

  @override
  Future<void> remove() async {
    data = null;
    timestamp = 0;
  }

  @override
  Stream<void> get externalChanges => _changes.stream;
}

/// StoreKit の代わり。
class FakeStore implements StoreGateway {
  /// App Store 側で買ってあるか。
  bool owned = false;
  PurchaseOutcome nextOutcome = PurchaseOutcome.purchased;
  var purchaseCalls = 0;
  var restoreCalls = 0;
  final _updates = StreamController<bool>.broadcast();

  void announce(bool entitled) => _updates.add(entitled);

  @override
  Future<bool> isEntitled() async => owned;

  @override
  Future<({PurchaseOutcome outcome, String detail})> purchase() async {
    purchaseCalls++;
    if (nextOutcome == PurchaseOutcome.purchased) owned = true;
    return (outcome: nextOutcome, detail: '');
  }

  @override
  Future<bool> restore() async {
    restoreCalls++;
    return owned;
  }

  @override
  Stream<bool> get updates => _updates.stream;
}
