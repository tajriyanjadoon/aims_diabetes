import 'dart:async';

import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/models/vision_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/vision_provider.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_vision_service.dart';
import 'package:aims_diabetes/services/vision_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _GatedVisionService implements VisionService {
  _GatedVisionService(this._delegate);

  final MockVisionService _delegate;
  Completer<void>? gate;
  int analyzeCalls = 0;

  @override
  Future<VisionScanResult> analyzeMeal() async {
    analyzeCalls++;
    if (gate != null) await gate!.future;
    return _delegate.analyzeMeal();
  }
}

void main() {
  final clockNow = DateTime.now().subtract(const Duration(minutes: 5));

  MockVisionService createService({
    bool simulateError = false,
    String simulatedErrorMessage = 'Mock vision error',
  }) {
    return MockVisionService(
      simulatedDelay: Duration.zero,
      simulateError: simulateError,
      simulatedErrorMessage: simulatedErrorMessage,
      clock: () => clockNow,
    );
  }

  group('VisionProvider', () {
    test('scan() transitions idle -> scanning -> result with populated VisionScanResult',
        () async {
      final spy = _GatedVisionService(createService());
      spy.gate = Completer<void>();

      final provider = VisionProvider(spy);
      final statuses = <VisionScanStatus>[];
      provider.addListener(() => statuses.add(provider.status));

      expect(provider.status, VisionScanStatus.idle);
      expect(provider.isScanning, isFalse);
      expect(provider.result, isNull);
      expect(provider.errorMessage, isNull);

      final scanFuture = provider.scan();
      expect(provider.status, VisionScanStatus.scanning);
      expect(provider.isScanning, isTrue);

      spy.gate!.complete();
      final ok = await scanFuture;

      expect(ok, isTrue);
      expect(provider.status, VisionScanStatus.result);
      expect(provider.isScanning, isFalse);
      expect(provider.errorMessage, isNull);
      expect(statuses, [VisionScanStatus.scanning, VisionScanStatus.result]);
      expect(provider.result, isNotNull);
      expect(provider.result!.foodName, 'Grilled chicken salad');
      expect(provider.result!.calories, 410);
      expect(provider.result!.confidencePercent, 94);
    });

    test('duplicate scan() while already scanning is ignored', () async {
      final spy = _GatedVisionService(createService());
      spy.gate = Completer<void>();

      final provider = VisionProvider(spy);

      final first = provider.scan();
      final second = provider.scan();

      expect(provider.isScanning, isTrue);
      expect(spy.analyzeCalls, 1);

      spy.gate!.complete();
      final results = await Future.wait([first, second]);

      expect(results[0], isTrue);
      expect(results[1], isFalse);
      expect(spy.analyzeCalls, 1);
      expect(provider.status, VisionScanStatus.result);
    });

    test('error path transitions to error status and sets errorMessage',
        () async {
      const customError = 'Vision AI service unavailable';
      final provider = VisionProvider(
        createService(
          simulateError: true,
          simulatedErrorMessage: customError,
        ),
      );

      final ok = await provider.scan();

      expect(ok, isFalse);
      expect(provider.status, VisionScanStatus.error);
      expect(provider.isScanning, isFalse);
      expect(provider.errorMessage, customError);
    });

    test('reset() returns to idle and clears result and errorMessage',
        () async {
      final provider = VisionProvider(createService());
      await provider.scan();
      expect(provider.status, VisionScanStatus.result);
      expect(provider.result, isNotNull);

      provider.reset();

      expect(provider.status, VisionScanStatus.idle);
      expect(provider.isScanning, isFalse);
      expect(provider.result, isNull);
      expect(provider.errorMessage, isNull);
    });

    test('clear() resets all state', () async {
      final provider = VisionProvider(createService());
      await provider.scan();
      expect(provider.result, isNotNull);

      provider.clear();

      expect(provider.status, VisionScanStatus.idle);
      expect(provider.isScanning, isFalse);
      expect(provider.result, isNull);
      expect(provider.errorMessage, isNull);
    });
  });

  group('performLogout integration', () {
    testWidgets('clears VisionProvider alongside AuthProvider.logout()',
        (tester) async {
      final authProvider = AuthProvider(MockAuthService());
      await authProvider.initialize();
      final visionProvider = VisionProvider(createService());
      await visionProvider.scan();
      expect(visionProvider.status, VisionScanStatus.result);
      expect(visionProvider.result, isNotNull);

      late BuildContext capturedContext;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<VisionProvider>.value(value: visionProvider),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      await performLogout(capturedContext);

      expect(visionProvider.status, VisionScanStatus.idle);
      expect(visionProvider.result, isNull);
      expect(visionProvider.errorMessage, isNull);
      expect(authProvider.isAuthenticated, isFalse);
    });
  });
}
