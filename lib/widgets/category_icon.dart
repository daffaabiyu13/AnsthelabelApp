import 'package:flutter/material.dart';

/// Picks an icon for a category name coming from the API.
/// Unknown names fall back to a generic clothing icon.
IconData categoryIcon(String name) {
  final n = name.toLowerCase();
  bool has(List<String> words) => words.any(n.contains);

  if (has(['dress', 'gamis', 'gaun', 'abaya'])) return Icons.woman_outlined;
  if (has(['outer', 'jaket', 'jacket', 'cardigan', 'blazer', 'coat'])) {
    return Icons.dry_cleaning_outlined;
  }
  if (has(['tas', 'bag', 'aksesoris', 'accessor'])) {
    return Icons.shopping_bag_outlined;
  }
  if (has(['hijab', 'kerudung', 'scarf', 'pashmina', 'jilbab', 'bergo',
      'khimar', 'instan'])) {
    return Icons.face_retouching_natural_outlined;
  }
  if (has(['set', 'setelan', 'one set'])) return Icons.style_outlined;
  return Icons.checkroom_outlined;
}
