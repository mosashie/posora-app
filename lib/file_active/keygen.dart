// tool/keygen.dart
//
// Generate a subscription key from the terminal (run from the project root):
//
//   dart run tool/keygen.dart 3m
//   dart run tool/keygen.dart 6m "ZK Fabrices"
//   dart run tool/keygen.dart 1y "ZK Fabrices"
//
// Plans:  3m = 3 months (90 days)   6m = 6 months (180 days)   1y = 1 year (365 days)
// The optional shop name is only printed so you can copy it into your
// records — it is NOT part of the key.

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
  if (plan == null) {
    stdout.writeln('Usage: dart run tool/keygen.dart <3m|6m|1y> ["Shop Name"]');
    exit(1);
  }
  final shop = args.length > 1 ? args[1] : null;

  final serial = Random.secure().nextInt(10000).toString().padLeft(4, '0');
  final key = LicenseKeyAlgo.generate(plan: plan, serial: serial);

  stdout.writeln('');
  if (shop != null) stdout.writeln('  Shop:    $shop');
  stdout.writeln('  Plan:    ${plan.label}  (${plan.days} days)');
  stdout.writeln(
      '  Issued:  ${DateTime.now().toIso8601String().substring(0, 10)}');
  stdout.writeln('');
  stdout.writeln('  KEY:  $key');
  stdout.writeln('');
  stdout.writeln('  Send exactly as shown. Works once per install.');
  stdout.writeln('');
}
