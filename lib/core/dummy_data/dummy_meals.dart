/// Pre-populated dummy JSON for the Meal Tracking module (Option A).
///
/// Mirrors the exact 3 meals shown in Figma `07 · Meal Tracking` (node `51:248`)
/// in chronological order (`Breakfast` -> `Lunch` -> `Snack`):
/// - Breakfast `8:45 AM`: `Oatmeal, berries & nuts` — 45 g carbs, 320 kcal, 14 g protein, 12 g fat
/// - Lunch     `1:00 PM`: `Grilled chicken salad`   — 38 g carbs, 410 kcal, 42 g protein, 24 g fat
/// - Snack     `4:00 PM`: `Greek yogurt & apple`    — 28 g carbs, 180 kcal, 12 g protein,  6 g fat
///
/// Computed totals from these 3 meals:
/// - `totalCalories` = `910 kcal`
/// - `totalCarbsG`   = `111 g` (`/ 180 g`)
/// - `totalProteinG` = `68 g`  (`/ 90 g`)
/// - `totalFatG`     = `42 g`  (`/ 60 g`)
/// - `mealsCount`    = `3`
///
/// `MockMealService` parses these via [MealLog.fromJson] and anchors their
/// dates to the active local day (`clock`, default `DateTime.now`) so today's
/// meals remain valid on any calendar date.
const List<Map<String, dynamic>> dummyMealsJson = [
  {
    'id': 1,
    'user_id': 'mock_user_1',
    'meal_type': 'Breakfast',
    'food_name': 'Oatmeal, berries & nuts',
    'carbs_g': 45,
    'calories': 320,
    'protein_g': 14,
    'fat_g': 12,
    'logged_at': '2026-11-27T08:45:00Z',
    'notes': null,
  },
  {
    'id': 2,
    'user_id': 'mock_user_1',
    'meal_type': 'Lunch',
    'food_name': 'Grilled chicken salad',
    'carbs_g': 38,
    'calories': 410,
    'protein_g': 42,
    'fat_g': 24,
    'logged_at': '2026-11-27T13:00:00Z',
    'notes': null,
  },
  {
    'id': 3,
    'user_id': 'mock_user_1',
    'meal_type': 'Snack',
    'food_name': 'Greek yogurt & apple',
    'carbs_g': 28,
    'calories': 180,
    'protein_g': 12,
    'fat_g': 6,
    'logged_at': '2026-11-27T16:00:00Z',
    'notes': null,
  },
];
