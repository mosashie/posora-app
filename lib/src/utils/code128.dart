// lib/src/utils/code128.dart
//
// Code 128 encoder for printed labels.
//
// Why our own: the barcode on a small 50 x 30 mm label must be as SHORT as
// possible, so each bar can be as THICK as possible (a scanner reads thick
// bars far better). This encoder switches to the double-density "Set C" for
// runs of digits, e.g. "411085-GY-17" needs 145 modules instead of 167.
//
// The result is a string of 0 and 1: one character per module, 1 = black bar.
// A decoder reads the same text back, so the number the scanner types into
// the POS is exactly the same as before.

class Code128 {
  Code128._();

  // Bar patterns of symbol values 0..105 (11 modules each).
  static const List<String> _patterns = [
    '11011001100', '11001101100', '11001100110', '10010011000',
    '10010001100', '10001001100', '10011001000', '10011000100',
    '10001100100', '11001001000', '11001000100', '11000100100',
    '10110011100', '10011011100', '10011001110', '10111001100',
    '10011101100', '10011100110', '11001110010', '11001011100',
    '11001001110', '11011100100', '11001110100', '11101101110',
    '11101001100', '11100101100', '11100100110', '11101100100',
    '11100110100', '11100110010', '11011011000', '11011000110',
    '11000110110', '10100011000', '10001011000', '10001000110',
    '10110001000', '10001101000', '10001100010', '11010001000',
    '11000101000', '11000100010', '10110111000', '10110001110',
    '10001101110', '10111011000', '10111000110', '10001110110',
    '11101110110', '11010001110', '11000101110', '11011101000',
    '11011100010', '11011101110', '11101011000', '11101000110',
    '11100010110', '11101101000', '11101100010', '11100011010',
    '11101111010', '11001000010', '11110001010', '10100110000',
    '10100001100', '10010110000', '10010000110', '10000101100',
    '10000100110', '10110010000', '10110000100', '10011010000',
    '10011000010', '10000110100', '10000110010', '11000010010',
    '11001010000', '11110111010', '11000010100', '10001111010',
    '10100111100', '10010111100', '10010011110', '10111100100',
    '10011110100', '10011110010', '11110100100', '11110010100',
    '11110010010', '11011011110', '11011110110', '11110110110',
    '10101111000', '10100011110', '10001011110', '10111101000',
    '10111100010', '11110101000', '11110100010', '10111011110',
    '10111101110', '11101011110', '11110101110', '11010000100',
    '11010010000', '11010011100',
  ];

  // Stop symbol (11 modules) + the final 2-module bar.
  static const String _stop = '1100011101011';

  /// True when [data] can be written in Code 128 (printable ASCII only).
  static bool canEncode(String data) {
    if (data.isEmpty) return false;
    for (final u in data.codeUnits) {
      if (u < 32 || u > 126) return false;
    }
    return true;
  }

  static bool _digit(String s, int i) =>
      i >= 0 && i < s.length && s.codeUnitAt(i) >= 48 && s.codeUnitAt(i) <= 57;

  // Fewest symbols for s[i..] when we are already in set B (mode 0) or C (1).
  static List<int> _tail(String s, int i, int mode, Map<int, List<int>> memo) {
    if (i >= s.length) return const <int>[];
    final key = i * 2 + mode;
    final hit = memo[key];
    if (hit != null) return hit;
    List<int>? best;
    void consider(List<int> c) {
      if (best == null || c.length < best!.length) best = c;
    }

    if (mode == 0) {
      consider([s.codeUnitAt(i) - 32, ..._tail(s, i + 1, 0, memo)]);
      if (_digit(s, i) && _digit(s, i + 1)) {
        consider([99, ..._tail(s, i, 1, memo)]); // switch to set C
      }
    } else {
      if (_digit(s, i) && _digit(s, i + 1)) {
        consider([
          int.parse(s.substring(i, i + 2)),
          ..._tail(s, i + 2, 1, memo)
        ]);
      } else {
        consider([100, ..._tail(s, i, 0, memo)]); // back to set B
      }
    }
    memo[key] = best!;
    return best!;
  }

  /// The symbol values: start, data..., checksum.
  static List<int> symbols(String data) {
    final memo = <int, List<int>>{};
    var pick = <int>[104, ..._tail(data, 0, 0, memo)];
    if (_digit(data, 0) && _digit(data, 1)) {
      final c = <int>[105, ..._tail(data, 0, 1, memo)];
      if (c.length < pick.length) pick = c;
    }
    var sum = pick[0];
    for (var i = 1; i < pick.length; i++) {
      sum += i * pick[i];
    }
    return [...pick, sum % 103];
  }

  /// One character per module ('1' = bar), without the quiet zones.
  static String modules(String data) {
    final b = StringBuffer();
    for (final v in symbols(data)) {
      b.write(_patterns[v]);
    }
    b.write(_stop);
    return b.toString();
  }
}
