/// Bidirectional display-label <-> FastAPI slug mappings for Profile enum fields
/// (`gender` and `diabetes_type`).
///
/// Centralizes all UI option labels and backend `Literal` slugs so pickers,
/// profile cards, and `PUT /api/v1/users/me` requests stay aligned with the
/// backend's case-sensitive enum contract.
abstract final class ProfileEnumMapper {
  static const Map<String, String> _genderLabelToSlug = <String, String>{
    'Male': 'male',
    'Female': 'female',
    'Other': 'other',
  };

  static const Map<String, String> _genderSlugToLabel = <String, String>{
    'male': 'Male',
    'female': 'Female',
    'other': 'Other',
  };

  static const Map<String, String> _diabetesTypeLabelToSlug = <String, String>{
    'Type 1': 'type1',
    'Type 2': 'type2',
    'Gestational': 'gestational',
    'Prediabetes': 'prediabetes',
    'None': 'none',
    'Other': 'other',
  };

  static const Map<String, String> _diabetesTypeSlugToLabel = <String, String>{
    'type1': 'Type 1',
    'type2': 'Type 2',
    'gestational': 'Gestational',
    'prediabetes': 'Prediabetes',
    'none': 'None',
    'other': 'Other',
  };

  /// Display options shown in the Edit Profile Gender picker.
  static const List<String> genderOptions = <String>[
    'Male',
    'Female',
    'Other',
  ];

  /// Display options shown in the Edit Profile Diabetes type picker.
  static const List<String> diabetesTypeOptions = <String>[
    'Type 1',
    'Type 2',
    'Gestational',
    'Prediabetes',
    'None',
    'Other',
  ];

  /// Maps a UI display label (or valid slug) to the backend `gender` slug.
  /// Returns `null` when [value] is null, blank, or unrecognized.
  static String? genderToApi(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final direct = _genderLabelToSlug[trimmed];
    if (direct != null) return direct;
    final lower = trimmed.toLowerCase();
    if (_genderSlugToLabel.containsKey(lower)) return lower;
    return null;
  }

  /// Maps a backend `gender` slug (or display label) to its UI display label.
  /// Returns `null` for null/blank input; preserves unknown values trimmed.
  static String? genderToDisplay(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return _genderSlugToLabel[trimmed.toLowerCase()] ?? trimmed;
  }

  /// Maps a UI display label (or valid slug) to the backend `diabetes_type` slug.
  /// Returns `null` when [value] is null, blank, or unrecognized.
  static String? diabetesTypeToApi(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final direct = _diabetesTypeLabelToSlug[trimmed];
    if (direct != null) return direct;
    final compact = trimmed.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    if (_diabetesTypeSlugToLabel.containsKey(compact)) return compact;
    return null;
  }

  /// Maps a backend `diabetes_type` slug (or display label) to its UI display label.
  /// Returns `null` for null/blank input; preserves unknown values trimmed.
  static String? diabetesTypeToDisplay(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final compact = trimmed.toLowerCase().replaceAll(RegExp(r'[\s_-]+'), '');
    return _diabetesTypeSlugToLabel[compact] ?? trimmed;
  }
}
