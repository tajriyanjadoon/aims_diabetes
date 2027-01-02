import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';

/// Contract for the multi-step "forgot password" flow
/// (request code -> verify code -> set new password).
///
/// Implemented by [ApiPasswordResetService] for live FastAPI communication and
/// [MockPasswordResetService] for offline development and widget testing.
abstract class PasswordResetService {
  /// Non-null only for development implementations: the fixed OTP that the UI
  /// should advertise as "development only". Real services return null.
  String? get developmentOtpHint => null;

  /// Requests a verification code for [email].
  Future<void> requestOtp(String email);

  /// Verifies the 6-digit [otp] for [email]; returns a short-lived reset token.
  Future<String> verifyOtp({required String email, required String otp});

  /// Sets [newPassword] for [email] using the [resetToken] from [verifyOtp].
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String newPassword,
  });
}

/// Live FastAPI implementation of [PasswordResetService].
///
/// Communicates via [ApiClient] against `/api/v1/auth/*` endpoints:
/// - `POST /auth/forgot-password`
/// - `POST /auth/verify-reset-code`
/// - `POST /auth/reset-password`
///
/// Never logs sensitive values (emails, OTP codes, reset tokens, or passwords)
/// and never writes the temporary opaque reset token into `TokenStorage`.
class ApiPasswordResetService implements PasswordResetService {
  ApiPasswordResetService(this._apiClient);

  final ApiClient _apiClient;

  @override
  String? get developmentOtpHint => null;

  @override
  Future<void> requestOtp(String email) async {
    try {
      await _apiClient.post(
        '/auth/forgot-password',
        data: {'email': email.trim()},
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<String> verifyOtp({
    required String email,
    required String otp,
  }) async {
    try {
      final response = await _apiClient.post(
        '/auth/verify-reset-code',
        data: {
          'email': email.trim(),
          'code': otp.trim(),
        },
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from password reset verification.',
        );
      }

      final resetToken = response['reset_token'];
      if (resetToken is! String || resetToken.trim().isEmpty) {
        throw ApiException(
          'Password reset response missing reset_token.',
        );
      }

      return resetToken;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> resetPassword({
    required String email,
    required String resetToken,
    required String newPassword,
  }) async {
    try {
      await _apiClient.post(
        '/auth/reset-password',
        data: {
          'reset_token': resetToken,
          'new_password': newPassword,
        },
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}
