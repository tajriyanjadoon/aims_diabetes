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

/// Historical meal logs for prior days (`day -1` through `day -6`, anchored to
/// `2026-11-27` inside `MockMealService`).
///
/// Kept separate from [dummyMealsJson] so today's 3 Figma meals (`910 kcal`,
/// `111 g` carbs) remain untouched while Track's week strip can inspect past
/// days.
const List<Map<String, dynamic>> dummyMealsHistoryJson = [
  // Day -1 (3 meals)
  {
    'id': 4,
    'user_id': 'mock_user_1',
    'meal_type': 'Breakfast',
    'food_name': 'Greek yogurt parfait & chia',
    'carbs_g': 32,
    'calories': 290,
    'protein_g': 18,
    'fat_g': 10,
    'logged_at': '2026-11-26T08:30:00Z',
    'notes': null,
  },
  {
    'id': 5,
    'user_id': 'mock_user_1',
    'meal_type': 'Lunch',
    'food_name': 'Turkey avocado whole-grain wrap',
    'carbs_g': 40,
    'calories': 430,
    'protein_g': 34,
    'fat_g': 16,
    'logged_at': '2026-11-26T12:45:00Z',
    'notes': null,
  },
  {
    'id': 6,
    'user_id': 'mock_user_1',
    'meal_type': 'Dinner',
    'food_name': 'Baked salmon & steamed broccoli',
    'carbs_g': 18,
    'calories': 460,
    'protein_g': 44,
    'fat_g': 22,
    'logged_at': '2026-11-26T19:00:00Z',
    'notes': null,
  },
  // Day -2 (3 meals)
  {
    'id': 7,
    'user_id': 'mock_user_1',
    'meal_type': 'Breakfast',
    'food_name': 'Spinach & feta egg omelet',
    'carbs_g': 12,
    'calories': 310,
    'protein_g': 24,
    'fat_g': 18,
    'logged_at': '2026-11-25T08:15:00Z',
    'notes': null,
  },
  {
    'id': 8,
    'user_id': 'mock_user_1',
    'meal_type': 'Lunch',
    'food_name': 'Lentil soup & side salad',
    'carbs_g': 44,
    'calories': 360,
    'protein_g': 20,
    'fat_g': 10,
    'logged_at': '2026-11-25T13:15:00Z',
    'notes': null,
  },
  {
    'id': 9,
    'user_id': 'mock_user_1',
    'meal_type': 'Dinner',
    'food_name': 'Grilled chicken & quinoa bowl',
    'carbs_g': 42,
    'calories': 480,
    'protein_g': 40,
    'fat_g': 15,
    'logged_at': '2026-11-25T18:45:00Z',
    'notes': null,
  },
  // Day -3 (2 meals)
  {
    'id': 10,
    'user_id': 'mock_user_1',
    'meal_type': 'Breakfast',
    'food_name': 'Steel-cut oats & walnuts',
    'carbs_g': 40,
    'calories': 330,
    'protein_g': 12,
    'fat_g': 14,
    'logged_at': '2026-11-24T09:00:00Z',
    'notes': null,
  },
  {
    'id': 11,
    'user_id': 'mock_user_1',
    'meal_type': 'Dinner',
    'food_name': 'Tofu & mixed veggie stir-fry',
    'carbs_g': 34,
    'calories': 410,
    'protein_g': 26,
    'fat_g': 18,
    'logged_at': '2026-11-24T19:15:00Z',
    'notes': null,
  },
  // Day -4 (3 meals)
  {
    'id': 12,
    'user_id': 'mock_user_1',
    'meal_type': 'Breakfast',
    'food_name': 'Avocado toast & poached egg',
    'carbs_g': 28,
    'calories': 340,
    'protein_g': 15,
    'fat_g': 19,
    'logged_at': '2026-11-23T08:20:00Z',
    'notes': null,
  },
  {
    'id': 13,
    'user_id': 'mock_user_1',
    'meal_type': 'Lunch',
    'food_name': 'Mediterranean chickpea salad',
    'carbs_g': 38,
    'calories': 390,
    'protein_g': 16,
    'fat_g': 18,
    'logged_at': '2026-11-23T13:00:00Z',
    'notes': null,
  },
  {
    'id': 14,
    'user_id': 'mock_user_1',
    'meal_type': 'Snack',
    'food_name': 'Almonds & celery with hummus',
    'carbs_g': 14,
    'calories': 210,
    'protein_g': 8,
    'fat_g': 14,
    'logged_at': '2026-11-23T16:15:00Z',
    'notes': null,
  },
  // Day -5 (2 meals)
  {
    'id': 15,
    'user_id': 'mock_user_1',
    'meal_type': 'Breakfast',
    'food_name': 'Cottage cheese & berries',
    'carbs_g': 22,
    'calories': 250,
    'protein_g': 22,
    'fat_g': 6,
    'logged_at': '2026-11-22T08:40:00Z',
    'notes': null,
  },
  {
    'id': 16,
    'user_id': 'mock_user_1',
    'meal_type': 'Dinner',
    'food_name': 'Herb-roasted cod & zucchini',
    'carbs_g': 16,
    'calories': 390,
    'protein_g': 38,
    'fat_g': 16,
    'logged_at': '2026-11-22T18:30:00Z',
    'notes': null,
  },
  // Day -6 (2 meals)
  {
    'id': 17,
    'user_id': 'mock_user_1',
    'meal_type': 'Lunch',
    'food_name': 'Grilled shrimp & greens salad',
    'carbs_g': 20,
    'calories': 350,
    'protein_g': 34,
    'fat_g': 14,
    'logged_at': '2026-11-21T12:30:00Z',
    'notes': null,
  },
  {
    'id': 18,
    'user_id': 'mock_user_1',
    'meal_type': 'Dinner',
    'food_name': 'Roasted chicken & cauliflower mash',
    'carbs_g': 24,
    'calories': 440,
    'protein_g': 42,
    'fat_g': 18,
    'logged_at': '2026-11-21T19:10:00Z',
    'notes': null,
  },
];
