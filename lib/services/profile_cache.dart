import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user_model.dart';

/// Persists the signed-in user's [UserModel] as JSON in secure storage under
/// [cachedUserKey] so the greeting and Profile tab hydrate immediately on app
/// restart while `GET /users/me` refreshes in the background.
///
/// Separate from `TokenStorage` so JWT access/refresh token storage remains
/// untouched. All storage operations are best-effort and never throw into auth
/// or UI flows.
class ProfileCache {
  ProfileCache({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  /// Secure storage key for the cached serialized [UserModel].
  static const String cachedUserKey = 'cached_user';

  final FlutterSecureStorage _storage;

  /// Reads the cached [UserModel] from secure storage, or returns `null` if
  /// missing or malformed.
  Future<UserModel?> read() async {
    try {
      final raw = await _storage.read(key: cachedUserKey);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      return UserModel.fromJson(decoded);
    } catch (_) {
      return null;
    }
  }

  /// Writes [user] as JSON to secure storage.
  Future<void> write(UserModel user) async {
    try {
      await _storage.write(
        key: cachedUserKey,
        value: jsonEncode(user.toJson()),
      );
    } catch (_) {
      // Best-effort cache write; never fail auth or profile flows.
    }
  }

  /// Removes the cached user profile from secure storage (e.g. on logout).
  Future<void> clear() async {
    try {
      await _storage.delete(key: cachedUserKey);
    } catch (_) {
      // Best-effort cache clear; never block logout.
    }
  }
}
