import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/vision_model.dart';
import '../services/mock_vision_service.dart';
import '../services/vision_service.dart';

/// Lifecycle states for a Vision AI meal scan.
enum VisionScanStatus {
  idle,
  scanning,
  result,
  error,
}

/// State management provider for the Vision AI ("Scan Meal") module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages the `idle → scanning → result / error` state machine and defaults
/// to [MockVisionService] unless a custom [VisionService] is injected.
class VisionProvider extends ChangeNotifier {
  VisionProvider([VisionService? service])
      : _service = service ?? MockVisionService();

  final VisionService _service;

  VisionScanStatus _status = VisionScanStatus.idle;
  VisionScanResult? _result;
  String? _errorMessage;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// Current scan lifecycle status (defaults to [VisionScanStatus.idle]).
  VisionScanStatus get status => _status;

  /// Latest analyzed [VisionScanResult], or `null` when idle/cleared.
  VisionScanResult? get result => _result;

  /// Latest user-facing error message from a failed scan, or `null`.
  String? get errorMessage => _errorMessage;

  /// True while [scan] is actively running.
  bool get isScanning => _status == VisionScanStatus.scanning;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Runs a meal analysis via [VisionService.analyzeMeal].
  ///
  /// Guards against duplicate concurrent calls while [isScanning] is `true`.
  /// Returns `true` on success or `false` on failure / duplicate call.
  Future<bool> scan() async {
    if (isScanning) return false;

    _status = VisionScanStatus.scanning;
    _errorMessage = null;
    notifyListeners();

    try {
      _result = await _service.analyzeMeal();
      _status = VisionScanStatus.result;
      notifyListeners();
      return true;
    } catch (e) {
      _status = VisionScanStatus.error;
      _errorMessage = e is ApiException ? e.message : e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Returns to [VisionScanStatus.idle] and clears [result] and [errorMessage].
  void reset() {
    _status = VisionScanStatus.idle;
    _result = null;
    _errorMessage = null;
    notifyListeners();
  }

  /// Resets all cached vision state (called on logout for shared-device privacy).
  void clear() {
    _status = VisionScanStatus.idle;
    _result = null;
    _errorMessage = null;
    notifyListeners();
  }
}
