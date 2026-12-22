import 'package:flutter/painting.dart';

/// Reads a catalogue colour code such as `#BDB76B`; null when it isn't one.
Color? parseHexColor(String? hex) {
  var digits = (hex ?? '').replaceAll('#', '').trim();
  if (digits.length == 6) digits = 'FF$digits';
  if (digits.length != 8) return null;
  final value = int.tryParse(digits, radix: 16);
  return value == null ? null : Color(value);
}
