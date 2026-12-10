/// Pre-populated canned meal detection catalog for the Vision AI module
/// (Figma `11 · Vision AI`, node `52:323`).
///
/// Offline demo catalog only (no real camera or ML inference). All timestamps
/// are generated relative to `now` (never fixed calendar dates).
library;

/// Returns the 4-item rotating canned meal detection catalog relative to [now]
/// (defaults to `DateTime.now()`).
///
/// Index 0 matches Figma `11 · Vision AI` (`Grilled chicken salad`, `94%`,
/// `410 kcal`, `32 g` carbs, `38 g` protein, `14 g` fat, Low glycemic load).
List<Map<String, dynamic>> dummyVisionDetectionsJson({DateTime? now}) {
  final scannedAtIso = (now ?? DateTime.now()).toUtc().toIso8601String();

  return [
    {
      'id': 1,
      'food_name': 'Grilled chicken salad',
      'confidence_percent': 94,
      'calories': 410,
      'carbs_g': 32,
      'protein_g': 38,
      'fat_g': 14,
      'glycemic_load': 'low',
      'glycemic_note': 'Unlikely to spike your glucose sharply',
      'scanned_at': scannedAtIso,
    },
    {
      'id': 2,
      'food_name': 'Oatmeal with berries & almonds',
      'confidence_percent': 91,
      'calories': 340,
      'carbs_g': 48,
      'protein_g': 11,
      'fat_g': 11,
      'glycemic_load': 'moderate',
      'glycemic_note': 'Moderate carbohydrate load — consider portion size',
      'scanned_at': scannedAtIso,
    },
    {
      'id': 3,
      'food_name': 'Lentil curry with brown rice',
      'confidence_percent': 89,
      'calories': 460,
      'carbs_g': 58,
      'protein_g': 18,
      'fat_g': 12,
      'glycemic_load': 'moderate',
      'glycemic_note': 'Fiber-rich carbs — monitor your post-meal glucose',
      'scanned_at': scannedAtIso,
    },
    {
      'id': 4,
      'food_name': 'Grilled salmon & quinoa bowl',
      'confidence_percent': 93,
      'calories': 490,
      'carbs_g': 34,
      'protein_g': 40,
      'fat_g': 20,
      'glycemic_load': 'low',
      'glycemic_note': 'Balanced protein and healthy fats — gentle glucose curve',
      'scanned_at': scannedAtIso,
    },
  ];
}
