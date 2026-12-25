import '../core/dummy_data/dummy_vision.dart';
import '../core/network/api_exception.dart';
import '../models/vision_model.dart';
import 'vision_service.dart';

/// Offline in-memory implementation of [VisionService] for local development
/// and testing.
///
/// - Makes zero HTTP calls, uses no camera or ML packages, and never imports
///   `ApiClient` or `dio`.
/// - Cycles deterministically through [dummyVisionDetectionsJson] (`0, 1, 2, 3,
///   0, ...`), stamping [VisionScanResult.scannedAt] from [clock] (default
///   `DateTime.now`).
/// - Supports configurable [simulatedDelay] (`600ms` default) and
///   [simulateError] flags for exercising analyzing and error states.
class MockVisionService implements VisionService {
  MockVisionService({
    List<VisionScanResult>? catalog,
    this.simulatedDelay = const Duration(milliseconds: 600),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to analyze meal right now. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock,
        _catalog = catalog != null && catalog.isNotEmpty
            ? List<VisionScanResult>.unmodifiable(catalog)
            : List<VisionScanResult>.unmodifiable(
                dummyVisionDetectionsJson(now: (clock ?? DateTime.now)().toLocal())
                    .map(VisionScanResult.fromJson),
              );

  /// Artificial latency to simulate AI meal analysis (`600ms` default).
  final Duration simulatedDelay;

  /// When `true`, [analyzeMeal] throws an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;
  final List<VisionScanResult> _catalog;
  int _cursor = 0;

  DateTime _now() => (_clock ?? DateTime.now)().toLocal();

  @override
  Future<VisionScanResult> analyzeMeal() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 503);
    }

    final template = _catalog[_cursor % _catalog.length];
    _cursor = (_cursor + 1) % _catalog.length;
    return template.copyWith(scannedAt: _now());
  }
}
