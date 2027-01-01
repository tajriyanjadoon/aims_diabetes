import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../core/network/token_storage.dart';
import '../core/utils/profile_enum_mapper.dart';
import '../models/user_model.dart';
import 'profile_cache.dart';

/// Service responsible for authentication and identity against the FastAPI backend.
///
/// Communicates through [ApiClient] and stores tokens securely using [TokenStorage].
/// All network failures surface as [ApiException].
class AuthService {
  AuthService(
    this._apiClient,
    this._tokenStorage, {
    ProfileCache? profileCache,
  }) : _profileCache = profileCache ?? ProfileCache();

  final ApiClient _apiClient;
  final TokenStorage _tokenStorage;
  final ProfileCache _profileCache;

  /// Registers a new user with [name], [email], and [password].
  ///
  /// Upon successful registration (HTTP 201), saves the returned
  /// [access_token] and [refresh_token], and returns the parsed [UserModel].
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/auth/register',
      data: {
        'name': name,
        'email': email,
        'password': password,
      },
    );

    return _handleAuthResponse(response);
  }

  /// Logs in an existing user with [email] and [password].
  ///
  /// Upon successful login (HTTP 200), saves the returned
  /// [access_token] and [refresh_token], and returns the parsed [UserModel].
  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final response = await _apiClient.post(
      '/auth/login',
      data: {
        'email': email,
        'password': password,
      },
    );

    final user = await _handleAuthResponse(response);
    await _profileCache.write(user);
    return user;
  }

  /// Manually refreshes the JWT access token using the stored refresh token.
  Future<void> refreshToken() async {
    final refresh = await _tokenStorage.readRefresh();
    if (refresh == null || refresh.isEmpty) {
      await logout();
      throw ApiException('No refresh token available', statusCode: 401);
    }

    final response = await _apiClient.post(
      '/auth/refresh',
      data: {'refresh_token': refresh},
    );

    if (response is Map) {
      final access = response['access_token'] as String;
      final newRefresh = (response['refresh_token'] as String?) ?? refresh;
      await _tokenStorage.save(access: access, refresh: newRefresh);
    }
  }

  /// Submits a password reset request for [email].
  ///
  /// Note: The backend endpoint validates the email and logs the request.
  Future<void> forgotPassword(String email) async {
    await _apiClient.post(
      '/auth/forgot-password',
      data: {'email': email},
    );
  }

  /// Changes the user's password using [currentPassword] and [newPassword].
  ///
  /// This protected endpoint automatically includes the Bearer access token.
  /// When the backend returns a freshly issued token pair (Phase 2 session
  /// revocation), persists it so the current device stays logged in while other
  /// devices are invalidated.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final response = await _apiClient.post(
      '/auth/change-password',
      data: {
        'current_password': currentPassword,
        'new_password': newPassword,
      },
    );

    if (response is Map) {
      final accessToken = response['access_token'];
      final refreshToken = response['refresh_token'];
      if (accessToken is String && accessToken.isNotEmpty) {
        await _tokenStorage.save(
          access: accessToken,
          refresh: refreshToken is String && refreshToken.isNotEmpty
              ? refreshToken
              : null,
        );
      }
    }
  }

  /// Reads the last locally cached [UserModel] from secure storage, if any.
  Future<UserModel?> getCachedUser() => _profileCache.read();

  /// Fetches the signed-in user's profile from `GET /users/me`.
  Future<UserModel> getCurrentUser() async {
    try {
      final response = await _apiClient.get('/users/me');

      if (response is! Map<String, dynamic>) {
        debugPrint(
          '[PROFILE] AuthService.getCurrentUser: status=200 unexpected response type=${response.runtimeType}',
        );
        throw ApiException('Unexpected response format from profile endpoint');
      }

      final user = UserModel.fromJson(response);
      await _profileCache.write(user);
      debugPrint(
        '[PROFILE] AuthService.getCurrentUser: status=200 id=${user.id} name="${user.name}"',
      );
      return user;
    } on ApiException catch (e) {
      debugPrint(
        '[PROFILE] AuthService.getCurrentUser: status=${e.statusCode} error="${e.message}"',
      );
      rethrow;
    } catch (e) {
      debugPrint(
        '[PROFILE] AuthService.getCurrentUser: non-ApiException error="$e"',
      );
      rethrow;
    }
  }

  /// Updates the signed-in user's profile fields and returns the updated [UserModel].
  Future<UserModel> updateProfile({
    String? name,
    String? email,
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? diabetesType,
  }) async {
    final apiGender = ProfileEnumMapper.genderToApi(gender);
    final apiDiabetesType = ProfileEnumMapper.diabetesTypeToApi(diabetesType);
    final payload = <String, dynamic>{
      'name': ?name,
      'email': ?email,
      'age': ?age,
      'gender': ?apiGender,
      'height_cm': ?heightCm,
      'weight_kg': ?weightKg,
      'diabetes_type': ?apiDiabetesType,
    };

    final response = await _apiClient.put(
      '/users/me',
      data: payload,
    );

    if (response is! Map<String, dynamic>) {
      throw ApiException('Unexpected response format from profile endpoint');
    }

    final updated = UserModel.fromJson(response);
    await _profileCache.write(updated);
    return updated;
  }

  /// Checks if an active session exists (i.e. access token is present).
  Future<bool> hasSession() async {
    final token = await _tokenStorage.readAccess();
    return token != null && token.isNotEmpty;
  }

  /// Revokes the active session server-side (best-effort) and then clears all
  /// stored JWT credentials from device secure storage.
  Future<void> logout() async {
    try {
      final access = await _tokenStorage.readAccess();
      if (access != null && access.isNotEmpty) {
        await _apiClient.post('/auth/logout');
      }
    } catch (_) {
      // Best-effort server logout: ignore offline, 401, timeout, or any other
      // failure so local logout always proceeds.
    } finally {
      await _tokenStorage.clear();
      await _profileCache.clear();
    }
  }

  /// Helper to extract tokens from authentication payload, save them, and parse the user.
  Future<UserModel> _handleAuthResponse(dynamic response) async {
    if (response is! Map) {
      throw ApiException('Unexpected response format from auth endpoint');
    }

    final accessToken = response['access_token'] as String?;
    final refreshToken = response['refresh_token'] as String?;
    final userData = response['user'];

    if (accessToken == null) {
      throw ApiException('Auth response missing access_token');
    }

    if (userData is! Map<String, dynamic>) {
      throw ApiException('Auth response missing user profile data');
    }

    await _tokenStorage.save(
      access: accessToken,
      refresh: refreshToken,
    );

    return UserModel.fromJson(userData);
  }
}
