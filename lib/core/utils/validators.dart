/// Shared form-field validators for AIMS-Diabetes authentication flows.
///
/// Each method returns `null` when the value is valid, or a user-friendly
/// error message otherwise (the contract expected by `FormField.validator`).
///
/// Password policy (applied only where a password is *created*: registration
/// and password reset): at least [minPasswordLength] characters with at least
/// one lowercase letter, one uppercase letter, one digit and one special
/// character. Login only requires a non-empty password, so an existing
/// account's password is never re-validated against the policy.
abstract final class AppValidators {
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 128;
  static const int otpLength = 6;
  static const double minGlucoseMgDl = 20.0;
  static const double maxGlucoseMgDl = 600.0;
  static const int minWaterMl = 1;
  static const int maxWaterMl = 3000;
  static const Duration maxWaterPastAge = Duration(hours: 24);
  static const String waterFutureTimeError =
      "Water can't be logged for a future time.";
  static const String waterTooOldTimeError =
      "Water entries older than 24 hours can't be added.";
  static const int minWorkoutDurationMin = 1;
  static const int maxWorkoutDurationMin = 600;
  static const int minWorkoutCalories = 0;
  static const int maxWorkoutCalories = 5000;
  static const Duration maxExercisePastAge = Duration(days: 7);
  static const String exerciseFutureTimeError =
      "Workouts can't be logged for a future time.";
  static const String exerciseTooOldTimeError =
      "Workouts older than 7 days can't be added.";
  static const int maxMedicationNameLength = 80;
  static const int maxMedicationDosageLength = 40;
  static const int maxFoodNameLength = 100;
  static const int minMealCarbsG = 0;
  static const int maxMealCarbsG = 500;
  static const int minMealCalories = 1;
  static const int maxMealCalories = 5000;
  static const String mealFutureTimeError =
      "Meals can't be logged for a future time.";
  static const int minProfileAge = 1;
  static const int maxProfileAge = 120;
  static const double minProfileHeightCm = 50.0;
  static const double maxProfileHeightCm = 250.0;
  static const double minProfileWeightKg = 10.0;
  static const double maxProfileWeightKg = 400.0;

  /// Full password requirements, shown below password-creation fields.
  static const String passwordRequirementsText =
      'Password must contain at least 8 characters, including one uppercase '
      'letter, one lowercase letter, one number, and one special character.';

  static const String passwordTooShort =
      'Password must be at least 8 characters';
  static const String passwordTooLong =
      'Password must be at most 128 characters';
  static const String passwordNeedsLowercase =
      'Password must include a lowercase letter (a-z)';
  static const String passwordNeedsUppercase =
      'Password must include an uppercase letter (A-Z)';
  static const String passwordNeedsDigit =
      'Password must include a number (0-9)';
  static const String passwordNeedsSpecial =
      r'Password must include a special character (e.g. @#$!)';

  static final RegExp _emailRegex = RegExp(r'^[\w\.\-]+@[\w\-]+(\.[\w\-]+)+$');
  static final RegExp _lowercase = RegExp(r'[a-z]');
  static final RegExp _uppercase = RegExp(r'[A-Z]');
  static final RegExp _digit = RegExp(r'[0-9]');

  /// Any character that is not a letter, digit or whitespace counts as special.
  static final RegExp _special = RegExp(r'[^A-Za-z0-9\s]');
  static final RegExp _otpRegex = RegExp(r'^[0-9]{6}$');

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Please enter your email';
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? fullName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Please enter your full name';
    if (trimmed.length < 2) return 'Name must be at least 2 characters';
    return null;
  }

  /// Login password: required only. The creation policy is not enforced.
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please enter your password';
    return null;
  }

  /// Password creation policy (registration and password reset).
  /// Reports the first unmet requirement.
  static String? newPassword(String? value) {
    if (value == null || value.isEmpty) return 'Please create a password';
    if (value.length < minPasswordLength) return passwordTooShort;
    if (value.length > maxPasswordLength) return passwordTooLong;
    if (!_lowercase.hasMatch(value)) return passwordNeedsLowercase;
    if (!_uppercase.hasMatch(value)) return passwordNeedsUppercase;
    if (!_digit.hasMatch(value)) return passwordNeedsDigit;
    if (!_special.hasMatch(value)) return passwordNeedsSpecial;
    return null;
  }

  /// True when [value] satisfies the password creation policy.
  static bool isStrongPassword(String value) => newPassword(value) == null;

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }

  static String? otp(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Please enter the 6-digit code';
    if (!_otpRegex.hasMatch(trimmed)) {
      return 'Code must be exactly $otpLength digits';
    }
    return null;
  }

  /// Validates a blood glucose reading input (format and plausible meter range
  /// `20–600 mg/dL` only; performs no medical or diagnostic evaluation).
  static String? glucoseValue(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a glucose value';
    final parsed = double.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid number';
    if (parsed < minGlucoseMgDl || parsed > maxGlucoseMgDl) {
      return 'Value must be between ${minGlucoseMgDl.toInt()} and ${maxGlucoseMgDl.toInt()} mg/dL';
    }
    return null;
  }

  /// Validates a single water intake amount in milliliters (format and
  /// plausible per-log range `1–3000 mL` only).
  static String? waterAmountMl(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a water amount';
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid whole number';
    if (parsed < minWaterMl || parsed > maxWaterMl) {
      return 'Amount must be between $minWaterMl and $maxWaterMl mL';
    }
    return null;
  }

  /// Validates that a water log timestamp is not in the future (`<= now`) and
  /// not older than 24 hours (`>= now - 24h`).
  static String? waterRecordedAt(DateTime recordedAt, {DateTime? now}) {
    final ref = (now ?? DateTime.now()).toUtc();
    final target = recordedAt.toUtc();
    if (target.isAfter(ref)) {
      return waterFutureTimeError;
    }
    if (target.isBefore(ref.subtract(maxWaterPastAge))) {
      return waterTooOldTimeError;
    }
    return null;
  }

  /// Validates a workout duration in minutes (format and plausible per-session
  /// range `1–600 min` only).
  static String? workoutDurationMin(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a duration';
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid whole number';
    if (parsed < minWorkoutDurationMin || parsed > maxWorkoutDurationMin) {
      return 'Duration must be between $minWorkoutDurationMin and $maxWorkoutDurationMin min';
    }
    return null;
  }

  /// Validates an optional workout calories value in kcal (`null`/empty is
  /// valid; otherwise format and plausible range `0–5000 kcal` only).
  static String? workoutCalories(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid whole number';
    if (parsed < minWorkoutCalories || parsed > maxWorkoutCalories) {
      return 'Calories must be between $minWorkoutCalories and $maxWorkoutCalories kcal';
    }
    return null;
  }

  /// Validates that a workout timestamp is not in the future (`<= now`) and
  /// not older than 7 days (`>= now - 7 days`).
  static String? exercisePerformedAt(DateTime performedAt, {DateTime? now}) {
    final ref = (now ?? DateTime.now()).toUtc();
    final target = performedAt.toUtc();
    if (target.isAfter(ref)) {
      return exerciseFutureTimeError;
    }
    if (target.isBefore(ref.subtract(maxExercisePastAge))) {
      return exerciseTooOldTimeError;
    }
    return null;
  }

  /// Validates a medication name (required, non-empty, reasonable length;
  /// format only, no medical logic).
  static String? medicationName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a medication name';
    if (trimmed.length < 2) return 'Name must be at least 2 characters';
    if (trimmed.length > maxMedicationNameLength) {
      return 'Name must be at most $maxMedicationNameLength characters';
    }
    return null;
  }

  /// Validates a medication dose label (required, non-empty, e.g. `500 mg`;
  /// format only, no medical logic).
  static String? medicationDose(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a dose';
    if (trimmed.length > maxMedicationDosageLength) {
      return 'Dose must be at most $maxMedicationDosageLength characters';
    }
    return null;
  }

  /// Validates a meal / food name (required, non-empty, reasonable length;
  /// format only, no nutrition advice).
  static String? foodName(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter a food name';
    if (trimmed.length < 2) return 'Food name must be at least 2 characters';
    if (trimmed.length > maxFoodNameLength) {
      return 'Food name must be at most $maxFoodNameLength characters';
    }
    return null;
  }

  /// Validates meal carbohydrates in grams (required whole number, `0–500 g`
  /// format/range only).
  static String? mealCarbsG(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter carbs';
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid whole number';
    if (parsed < minMealCarbsG || parsed > maxMealCarbsG) {
      return 'Carbs must be between $minMealCarbsG and $maxMealCarbsG g';
    }
    return null;
  }

  /// Validates meal calories in kcal (required whole number, `1–5000 kcal`
  /// format/range only).
  static String? mealCalories(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Enter calories';
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid whole number';
    if (parsed < minMealCalories || parsed > maxMealCalories) {
      return 'Calories must be between $minMealCalories and $maxMealCalories kcal';
    }
    return null;
  }

  /// Validates that a meal timestamp is not in the future (`<= now`).
  static String? mealLoggedAt(DateTime loggedAt, {DateTime? now}) {
    final ref = (now ?? DateTime.now()).toUtc();
    final target = loggedAt.toUtc();
    if (target.isAfter(ref)) {
      return mealFutureTimeError;
    }
    return null;
  }

  /// Validates an optional profile age in years (`1–120` whole number when provided).
  static String? profileAge(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid age';
    if (parsed < minProfileAge || parsed > maxProfileAge) {
      return 'Age must be between $minProfileAge and $maxProfileAge';
    }
    return null;
  }

  /// Validates an optional profile height in cm (`50–250 cm` when provided).
  static String? profileHeightCm(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid height';
    if (parsed < minProfileHeightCm || parsed > maxProfileHeightCm) {
      return 'Height must be between ${minProfileHeightCm.toInt()} and ${maxProfileHeightCm.toInt()} cm';
    }
    return null;
  }

  /// Validates an optional profile weight in kg (`10–400 kg` when provided).
  static String? profileWeightKg(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    final parsed = double.tryParse(trimmed);
    if (parsed == null) return 'Enter a valid weight';
    if (parsed < minProfileWeightKg || parsed > maxProfileWeightKg) {
      return 'Weight must be between ${minProfileWeightKg.toInt()} and ${maxProfileWeightKg.toInt()} kg';
    }
    return null;
  }
}
