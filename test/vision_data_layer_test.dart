import 'package:aims_diabetes/core/dummy_data/dummy_vision.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/vision_model.dart';
import 'package:aims_diabetes/services/mock_vision_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final clockNow = DateTime.now().subtract(const Duration(minutes: 5));

  group('Vision models — JSON round-trip, copyWith, and GlycemicLoadLevel', () {
    test('GlycemicLoadLevel exposes labels, descriptions, keys, and parsing', () {
      expect(GlycemicLoadLevel.low.label, 'Low glycemic load');
      expect(GlycemicLoadLevel.moderate.label, 'Moderate glycemic load');
      expect(GlycemicLoadLevel.high.label, 'High glycemic load');

      expect(GlycemicLoadLevel.fromJson('low'), GlycemicLoadLevel.low);
      expect(GlycemicLoadLevel.fromJson('Moderate'), GlycemicLoadLevel.moderate);
      expect(GlycemicLoadLevel.fromJson('medium'), GlycemicLoadLevel.moderate);
      expect(GlycemicLoadLevel.fromJson('HIGH'), GlycemicLoadLevel.high);

      for (final level in GlycemicLoadLevel.values) {
        expect(GlycemicLoadLevel.fromJson(level.key), level);
        expect(level.description, isNotEmpty);
      }
    });

    test('VisionScanResult round-trips JSON, normalizes UTC without Z, and supports copyWith',
        () {
      final first = VisionScanResult.fromJson(
        dummyVisionDetectionsJson(now: clockNow).first,
      );

      final roundTripped = VisionScanResult.fromJson(first.toJson());
      expect(roundTripped.id, first.id);
      expect(roundTripped.foodName, 'Grilled chicken salad');
      expect(roundTripped.confidencePercent, 94);
      expect(roundTripped.calories, 410);
      expect(roundTripped.carbsG, 32);
      expect(roundTripped.proteinG, 38);
      expect(roundTripped.fatG, 14);
      expect(roundTripped.glycemicLoad, GlycemicLoadLevel.low);
      expect(
        roundTripped.glycemicNote,
        'Unlikely to spike your glucose sharply',
      );
      expect(
        roundTripped.scannedAt.toUtc().difference(first.scannedAt.toUtc()).abs(),
        lessThan(const Duration(seconds: 1)),
      );

      // UTC string without trailing Z parses cleanly.
      final noZUtc =
          clockNow.toUtc().toIso8601String().replaceAll('Z', '');
      final parsedNoZ = VisionScanResult.fromJson({
        ...first.toJson(),
        'scanned_at': noZUtc,
      });
      expect(
        parsedNoZ.scannedAt.toUtc().difference(clockNow.toUtc()).abs(),
        lessThan(const Duration(seconds: 1)),
      );

      final copied = first.copyWith(calories: 450, confidencePercent: 98);
      expect(copied.foodName, first.foodName);
      expect(copied.calories, 450);
      expect(copied.confidencePercent, 98);
    });
  });

  group('MockVisionService', () {
    test('analyzeMeal cycles deterministically through all 4 detections and wraps',
        () async {
      final service = MockVisionService(
        simulatedDelay: Duration.zero,
        clock: () => clockNow,
      );

      final r1 = await service.analyzeMeal();
      final r2 = await service.analyzeMeal();
      final r3 = await service.analyzeMeal();
      final r4 = await service.analyzeMeal();
      final r5 = await service.analyzeMeal(); // wraps back to index 0

      expect(r1.foodName, 'Grilled chicken salad');
      expect(r1.confidencePercent, 94);
      expect(r1.calories, 410);
      expect(r1.carbsG, 32);
      expect(r1.proteinG, 38);
      expect(r1.fatG, 14);
      expect(r1.glycemicLoad, GlycemicLoadLevel.low);

      expect(r2.foodName, 'Oatmeal with berries & almonds');
      expect(r2.glycemicLoad, GlycemicLoadLevel.moderate);

      expect(r3.foodName, 'Lentil curry with brown rice');
      expect(r3.glycemicLoad, GlycemicLoadLevel.moderate);

      expect(r4.foodName, 'Grilled salmon & quinoa bowl');
      expect(r4.glycemicLoad, GlycemicLoadLevel.low);

      expect(r5.foodName, r1.foodName);
      expect(r5.calories, r1.calories);
    });

    test('scannedAt is stamped relative to injectable clock (never future or fixed)',
        () async {
      final clockA = DateTime.now().subtract(const Duration(hours: 1));
      final clockB = DateTime.now().subtract(const Duration(days: 5));

      final serviceA = MockVisionService(
        simulatedDelay: Duration.zero,
        clock: () => clockA,
      );
      final serviceB = MockVisionService(
        simulatedDelay: Duration.zero,
        clock: () => clockB,
      );

      final resultA = await serviceA.analyzeMeal();
      final resultB = await serviceB.analyzeMeal();

      expect(resultA.scannedAt.isAfter(clockA), isFalse);
      expect(resultB.scannedAt.isAfter(clockB), isFalse);
      expect(resultA.scannedAt, equals(clockA.toLocal()));
      expect(resultB.scannedAt, equals(clockB.toLocal()));
      expect(resultA.scannedAt, isNot(equals(resultB.scannedAt)));
    });

    test('simulateError throws ApiException with custom message', () async {
      const customMessage = 'Vision AI temporarily unavailable';
      final service = MockVisionService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: customMessage,
        clock: () => clockNow,
      );

      await expectLater(
        service.analyzeMeal(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', customMessage)
              .having((e) => e.statusCode, 'statusCode', 503),
        ),
      );
    });
  });
}
