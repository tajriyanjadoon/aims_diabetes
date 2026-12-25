/// Pre-populated dummy data for the Prediabetes Risk Assessment module.
///
/// Contains the 7-question CDC Prediabetes Risk Test definition, band-specific
/// non-diagnostic recommendations and summaries, and a now-relative factory for
/// the initial completed assessment seed.
library;

/// Canonical 7-question CDC Prediabetes Risk Test (max raw score = 11).
///
/// Uses snake_case JSON keys so `RiskQuestion.fromJson` parses the exact same
/// shape whether loaded offline or from a backend endpoint.
const List<Map<String, dynamic>> dummyRiskQuestions = [
  {
    'id': 'q1_age',
    'factor_key': 'age',
    'title': 'What is your age range?',
    'subtitle': 'The CDC test weights your result partly by age.',
    'options': [
      {'id': 'age_under_40', 'label': 'Under 40', 'points': 0},
      {'id': 'age_40_49', 'label': '40 – 49', 'points': 1},
      {'id': 'age_50_59', 'label': '50 – 59', 'points': 2},
      {'id': 'age_60_plus', 'label': '60 or older', 'points': 3},
    ],
  },
  {
    'id': 'q2_sex',
    'factor_key': 'sex',
    'title': 'What is your biological sex?',
    'subtitle': 'Baseline prediabetes risk differs slightly by biological sex.',
    'options': [
      {'id': 'sex_woman', 'label': 'Woman', 'points': 0},
      {'id': 'sex_man', 'label': 'Man', 'points': 1},
    ],
  },
  {
    'id': 'q3_gestational',
    'factor_key': 'gestational_diabetes',
    'title': 'Have you ever been diagnosed with gestational diabetes?',
    'subtitle': 'Refers to diabetes first identified during pregnancy.',
    'options': [
      {'id': 'gestational_no', 'label': 'No / Not applicable', 'points': 0},
      {'id': 'gestational_yes', 'label': 'Yes', 'points': 1},
    ],
  },
  {
    'id': 'q4_family_history',
    'factor_key': 'family_history',
    'title': 'Do you have a parent or sibling with diabetes?',
    'subtitle': 'Include your mother, father, sister, or brother.',
    'options': [
      {'id': 'family_no', 'label': 'No', 'points': 0},
      {'id': 'family_yes', 'label': 'Yes', 'points': 1},
    ],
  },
  {
    'id': 'q5_high_bp',
    'factor_key': 'high_blood_pressure',
    'title': 'Have you ever been diagnosed with high blood pressure?',
    'subtitle': 'Elevated blood pressure is commonly linked with insulin resistance.',
    'options': [
      {'id': 'bp_no', 'label': 'No', 'points': 0},
      {'id': 'bp_yes', 'label': 'Yes', 'points': 1},
    ],
  },
  {
    'id': 'q6_activity',
    'factor_key': 'physically_active',
    'title': 'Are you physically active?',
    'subtitle': 'Regular movement helps your body use insulin more effectively.',
    'options': [
      {'id': 'active_yes', 'label': 'Yes', 'points': 0},
      {'id': 'active_no', 'label': 'No', 'points': 1},
    ],
  },
  {
    'id': 'q7_bmi',
    'factor_key': 'bmi',
    'title': 'What is your weight category (BMI)?',
    'subtitle': 'Select the Body Mass Index range that best matches you.',
    'options': [
      {'id': 'bmi_healthy', 'label': 'Healthy (< 25)', 'points': 0},
      {'id': 'bmi_overweight', 'label': 'Overweight (25 – 29.9)', 'points': 1},
      {'id': 'bmi_obese', 'label': 'Obese (30 – 39.9)', 'points': 2},
      {'id': 'bmi_severely_obese', 'label': 'Severely obese (≥ 40)', 'points': 3},
    ],
  },
];

/// Non-diagnostic educational recommendations grouped by risk band key.
const Map<String, List<String>> dummyRiskRecommendations = {
  'low': [
    'Stay active at least 150 minutes per week',
    'Maintain a healthy weight and balanced diet',
    'Re-screen your risk every 12 months',
  ],
  'moderate': [
    'Share this screening result with your healthcare provider',
    'Aim for 150 minutes of moderate physical activity each week',
    'Focus on high-fiber meals, balanced portions, and regular glucose checks',
  ],
  'high': [
    'Schedule a routine blood glucose or HbA1c check with your doctor',
    'Discuss a structured lifestyle or diabetes-prevention plan with your care team',
    'Build consistent daily habits around activity, nutrition, and hydration',
  ],
};

/// Short non-diagnostic summary copy per risk band key.
const Map<String, String> dummyRiskSummaries = {
  'low':
      'Your responses suggest a lower likelihood of prediabetes right now. Keep up your healthy daily habits.',
  'moderate':
      'Your score meets the CDC screening threshold (5+) for increased prediabetes risk. Consider discussing a routine blood test with your doctor.',
  'high':
      'Multiple risk factors contributed to an elevated screening score. Consider scheduling a follow-up blood glucose check with a healthcare professional.',
};

/// Human-readable factor labels keyed by `factor_key` for score breakdown rows.
const Map<String, String> dummyRiskFactorLabels = {
  'age': 'Age',
  'sex': 'Biological sex',
  'gestational_diabetes': 'Gestational diabetes',
  'family_history': 'Family history',
  'high_blood_pressure': 'High blood pressure',
  'physically_active': 'Physically active',
  'bmi': 'Body mass index',
};

/// Builds a now-relative prior completed assessment JSON (`Low Risk`, `3/11`),
/// stamped 14 days before [now] (never a fixed calendar date).
Map<String, dynamic> dummyInitialRiskResultJson({DateTime? now}) {
  final referenceUtc = (now ?? DateTime.now()).toUtc();
  final assessedAtUtc = referenceUtc.subtract(const Duration(days: 14));

  return {
    'id': 1,
    'score': 3,
    'max_score': 11,
    'risk_level': 'low',
    'at_risk': false,
    'factors': const [
      {
        'factor_key': 'age',
        'label': 'Age',
        'selected_option_label': '50 – 59',
        'points': 2,
      },
      {
        'factor_key': 'sex',
        'label': 'Biological sex',
        'selected_option_label': 'Woman',
        'points': 0,
      },
      {
        'factor_key': 'gestational_diabetes',
        'label': 'Gestational diabetes',
        'selected_option_label': 'No / Not applicable',
        'points': 0,
      },
      {
        'factor_key': 'family_history',
        'label': 'Family history',
        'selected_option_label': 'No',
        'points': 0,
      },
      {
        'factor_key': 'high_blood_pressure',
        'label': 'High blood pressure',
        'selected_option_label': 'No',
        'points': 0,
      },
      {
        'factor_key': 'physically_active',
        'label': 'Physically active',
        'selected_option_label': 'Yes',
        'points': 0,
      },
      {
        'factor_key': 'bmi',
        'label': 'Body mass index',
        'selected_option_label': 'Overweight (25 – 29.9)',
        'points': 1,
      },
    ],
    'summary': dummyRiskSummaries['low']!,
    'recommendations': List<String>.of(dummyRiskRecommendations['low']!),
    'assessed_at': assessedAtUtc.toIso8601String(),
  };
}
