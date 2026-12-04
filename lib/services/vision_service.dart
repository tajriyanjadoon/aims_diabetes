import '../models/vision_model.dart';

/// Abstract service contract for Vision AI meal photo analysis.
///
/// Providers depend on this interface so the app runs offline with
/// `MockVisionService` today and can swap to `POST /api/v1/vision/meal-analysis`
/// later without changing providers or screens.
abstract class VisionService {
  /// Runs meal photo analysis and returns the estimated [VisionScanResult].
  Future<VisionScanResult> analyzeMeal();
}
