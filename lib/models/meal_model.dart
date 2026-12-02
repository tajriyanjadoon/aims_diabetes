/// Immutable data models for the AIMS-Diabetes Meal Tracking module.
///
/// Aligned with Figma `07 · Meal Tracking` (node `51:248`) and
/// `18 · Add Meal` (node `59:305`).
///
/// Meal tracking records logged meals and sums daily calories/macros against
/// fixed targets — no medical or nutrition advice logic.
library;

/// Parses a server ISO-8601 timestamp string as UTC and converts to local time.
DateTime _parseServerTime(dynamic value) {
  if (value == null) return DateTime.now();
  final raw = value.toString().trim();
  if (raw.isEmpty) return DateTime.now();

  final hasTimezone = raw.endsWith('Z') ||
      raw.endsWith('z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
  final normalized = hasTimezone ? raw : '${raw}Z';
  return (DateTime.tryParse(normalized) ?? DateTime.now()).toLocal();
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `int`.
int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// A single logged meal entry (e.g. Breakfast: Oatmeal, berries & nuts).
class MealLog {
  const MealLog({
    required this.id,
    required this.userId,
    required this.mealType,
    required this.foodName,
    required this.carbsG,
    required this.calories,
    this.proteinG,
    this.fatG,
    required this.loggedAt,
    this.notes,
  });

  /// Unique meal log identifier.
  final int id;

  /// Owner identifier (set by server from JWT or mock user).
  final String userId;

  /// Meal category (`Breakfast`, `Lunch`, `Dinner`, or `Snack`).
  final String mealType;

  /// Food or meal description (e.g. `Oatmeal, berries & nuts`).
  final String foodName;

  /// Carbohydrates in grams.
  final int carbsG;

  /// Energy in kilocalories (kcal).
  final int calories;

  /// Optional protein in grams (user-added meals from Add Meal may omit this).
  final int? proteinG;

  /// Optional fat in grams (user-added meals from Add Meal may omit this).
  final int? fatG;

  /// Local timestamp when the meal was eaten/logged.
  final DateTime loggedAt;

  /// Optional plain note.
  final String? notes;

  MealLog copyWith({
    int? id,
    String? userId,
    String? mealType,
    String? foodName,
    int? carbsG,
    int? calories,
    int? proteinG,
    bool clearProteinG = false,
    int? fatG,
    bool clearFatG = false,
    DateTime? loggedAt,
    String? notes,
    bool clearNotes = false,
  }) {
    return MealLog(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      mealType: mealType ?? this.mealType,
      foodName: foodName ?? this.foodName,
      carbsG: carbsG ?? this.carbsG,
      calories: calories ?? this.calories,
      proteinG: clearProteinG ? null : (proteinG ?? this.proteinG),
      fatG: clearFatG ? null : (fatG ?? this.fatG),
      loggedAt: loggedAt ?? this.loggedAt,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }

  factory MealLog.fromJson(Map<String, dynamic> json) {
    return MealLog(
      id: _asInt(json['id']) ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      mealType: (json['meal_type'] as String?) ?? 'Breakfast',
      foodName: (json['food_name'] as String?) ?? '',
      carbsG: _asInt(json['carbs_g']) ?? 0,
      calories: _asInt(json['calories']) ?? 0,
      proteinG: _asInt(json['protein_g']),
      fatG: _asInt(json['fat_g']),
      loggedAt: _parseServerTime(json['logged_at']),
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'meal_type': mealType,
        'food_name': foodName,
        'carbs_g': carbsG,
        'calories': calories,
        if (proteinG != null) 'protein_g': proteinG,
        if (fatG != null) 'fat_g': fatG,
        'logged_at': loggedAt.toUtc().toIso8601String(),
        if (notes != null) 'notes': notes,
      };
}

/// Aggregated daily nutrition summary computed from today's [MealLog] entries.
class MealDailySummary {
  const MealDailySummary({
    required this.totalCalories,
    required this.totalCarbsG,
    required this.totalProteinG,
    required this.totalFatG,
    this.carbsGoalG = defaultCarbsGoalG,
    this.proteinGoalG = defaultProteinGoalG,
    this.fatGoalG = defaultFatGoalG,
    required this.mealsCount,
  });

  /// Zeroed summary returned when no meals have been logged today.
  const MealDailySummary.empty({
    this.carbsGoalG = defaultCarbsGoalG,
    this.proteinGoalG = defaultProteinGoalG,
    this.fatGoalG = defaultFatGoalG,
  })  : totalCalories = 0,
        totalCarbsG = 0,
        totalProteinG = 0,
        totalFatG = 0,
        mealsCount = 0;

  /// Default daily macro targets matching Figma `07 · Meal Tracking`.
  static const int defaultCarbsGoalG = 180;
  static const int defaultProteinGoalG = 90;
  static const int defaultFatGoalG = 60;

  final int totalCalories;
  final int totalCarbsG;
  final int totalProteinG;
  final int totalFatG;
  final int carbsGoalG;
  final int proteinGoalG;
  final int fatGoalG;
  final int mealsCount;

  /// Normalized progress toward [carbsGoalG], clamped to `[0.0, 1.0]`.
  double get carbsProgress =>
      carbsGoalG > 0 ? (totalCarbsG / carbsGoalG).clamp(0.0, 1.0) : 0.0;

  /// Normalized progress toward [proteinGoalG], clamped to `[0.0, 1.0]`.
  double get proteinProgress =>
      proteinGoalG > 0 ? (totalProteinG / proteinGoalG).clamp(0.0, 1.0) : 0.0;

  /// Normalized progress toward [fatGoalG], clamped to `[0.0, 1.0]`.
  double get fatProgress =>
      fatGoalG > 0 ? (totalFatG / fatGoalG).clamp(0.0, 1.0) : 0.0;

  factory MealDailySummary.fromJson(Map<String, dynamic> json) {
    return MealDailySummary(
      totalCalories: _asInt(json['total_calories']) ?? 0,
      totalCarbsG: _asInt(json['total_carbs_g']) ?? 0,
      totalProteinG: _asInt(json['total_protein_g']) ?? 0,
      totalFatG: _asInt(json['total_fat_g']) ?? 0,
      carbsGoalG: _asInt(json['carbs_goal_g']) ?? defaultCarbsGoalG,
      proteinGoalG: _asInt(json['protein_goal_g']) ?? defaultProteinGoalG,
      fatGoalG: _asInt(json['fat_goal_g']) ?? defaultFatGoalG,
      mealsCount: _asInt(json['meals_count']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'total_calories': totalCalories,
        'total_carbs_g': totalCarbsG,
        'total_protein_g': totalProteinG,
        'total_fat_g': totalFatG,
        'carbs_goal_g': carbsGoalG,
        'protein_goal_g': proteinGoalG,
        'fat_goal_g': fatGoalG,
        'meals_count': mealsCount,
      };
}
