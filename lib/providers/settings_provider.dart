import 'package:flutter/foundation.dart';

/// In-memory user preferences and notification settings for AIMS-Diabetes.
///
/// Managed via Provider + [ChangeNotifier]. Reset to defaults on logout via
/// [clear].
class SettingsProvider extends ChangeNotifier {
  static const String defaultGlucoseUnit = 'mg/dL';
  static const String defaultLanguage = 'English';
  static const bool defaultMedicationReminders = true;
  static const bool defaultGlucoseAlerts = true;
  static const bool defaultWaterReminders = false;

  String _glucoseUnit = defaultGlucoseUnit;
  String _language = defaultLanguage;
  bool _medicationReminders = defaultMedicationReminders;
  bool _glucoseAlerts = defaultGlucoseAlerts;
  bool _waterReminders = defaultWaterReminders;

  String get glucoseUnit => _glucoseUnit;
  String get language => _language;
  bool get medicationReminders => _medicationReminders;
  bool get glucoseAlerts => _glucoseAlerts;
  bool get waterReminders => _waterReminders;

  void setGlucoseUnit(String unit) {
    if (_glucoseUnit == unit) return;
    _glucoseUnit = unit;
    notifyListeners();
  }

  void setLanguage(String language) {
    if (_language == language) return;
    _language = language;
    notifyListeners();
  }

  void setMedicationReminders(bool enabled) {
    if (_medicationReminders == enabled) return;
    _medicationReminders = enabled;
    notifyListeners();
  }

  void setGlucoseAlerts(bool enabled) {
    if (_glucoseAlerts == enabled) return;
    _glucoseAlerts = enabled;
    notifyListeners();
  }

  void setWaterReminders(bool enabled) {
    if (_waterReminders == enabled) return;
    _waterReminders = enabled;
    notifyListeners();
  }

  /// Resets all preferences and notification toggles back to their defaults.
  void clear() {
    _glucoseUnit = defaultGlucoseUnit;
    _language = defaultLanguage;
    _medicationReminders = defaultMedicationReminders;
    _glucoseAlerts = defaultGlucoseAlerts;
    _waterReminders = defaultWaterReminders;
    notifyListeners();
  }
}
