// tool/keygen.dart
//
// Generate a store-specific subscription key (run from the project root):
//
//   dart run tool/keygen.dart 3m K7M2P-9QX4D
//   dart run tool/keygen.dart 6m K7M2P-9QX4D "ZK Fabrices"
//   dart run tool/keygen.dart 1y K7M2P-9QX4D "ZK Fabrices"
//
// 3m = 3 months (90 days)  6m = 6 months (180 days)  1y = 1 year (365 days)
//
// The Store ID is what the shop owner reads from the key screen in the app
// (they can copy it and WhatsApp it to you). The key ONLY works for that
// Store ID. The optional shop name is printed for your own records.

import 'dart:io';
import 'dart:math';
import 'package:posora/file_active/license_key_algo.dart';

LicensePlan? _planFromArg(String a) {
  switch (a.toLowerCase()) {
    case '3m':
    case '3':
      return LicensePlan.threeMonths;
    case '6m':
    case '6':
      return LicensePlan.sixMonths;
    case '1y':
    case '12m':
    case '12':
      return LicensePlan.oneYear;
  }
  return null;
}

void main(List<String> args) {
  final plan = args.isEmpty ? null : _planFromArg(args[0]);
  final storeId =
      args.length > 1 ? LicenseKeyAlgo.formatStoreId(args[1]) : '';
  if (plan == null || LicenseKeyAlgo.normalizeStoreId(storeId).length != 10) {
    stdout.writeln(
        'Usage: dart run tool/keygen.dart <3m|6m|1y> <STORE-ID> ["Shop Name"]');
    stdout.writeln('  e.g. dart run tool/keygen.dart 3m K7M2P-9QX4D "ZK Fabrices"');
    stdout.writeln('  (the Store ID is shown on the app\'s key screen; 10 characters)');
    exit(1);
  }
  final shop = args.length > 2 ? args[2] : null;

  final serial = Random.secure().nextInt(10000).toString().padLeft(4, '0');
  final key =
      LicenseKeyAlgo.generate(plan: plan, serial: serial, storeId: storeId);

  stdout.writeln('');
  if (shop != null) stdout.writeln('  Shop:      $shop');
  stdout.writeln('  Store ID:  $storeId');
  stdout.writeln('  Plan:      ${plan.label}  (${plan.days} days)');
  stdout.writeln('  Issued:    ${DateTime.now().toIso8601String().substring(0, 10)}');
  stdout.writeln('');
  stdout.writeln('  KEY:  $key');
  stdout.writeln('');
  stdout.writeln('  Works ONLY for Store ID $storeId, once.');
  stdout.writeln('');
}
