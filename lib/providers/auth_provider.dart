import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/mock_auth_service.dart';

/// State management provider for authentication and session lifecycle.
///
/// Implements [ChangeNotifier] according to the Provider architecture.
/// Manages loading states, authenticated status, current user profile,
/// and error messages.
///
/// By default during offline development, initializes with [MockAuthService]
/// unless an alternative [AuthService] is injected.
class AuthProvider extends ChangeNotifier {
  AuthProvider([AuthService? service])
      : _service = service ?? MockAuthService();

  final AuthService _service;

  bool _isCheckingSession = true;
  bool _isAuthenticated = false;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isRefreshingUser = false;
  bool _didStartupProfileRetry = false;
  UserModel? _currentUser;
  String? _errorMessage;
  String? _successMessage;

  /// Message shown on the Login screen after a successful registration.
  static const String registrationSuccessMessage =
      'Registration successful! Please log in with your new account.';

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True during startup when reading stored credentials from secure storage.
  bool get isCheckingSession => _isCheckingSession;

  /// True if the user is currently authenticated with a valid session.
  bool get isAuthenticated => _isAuthenticated;

  /// True if an authentication action (login, register, logout) is in progress.
  bool get isLoading => _isLoading;

  /// True if a profile update is currently being saved.
  bool get isSaving => _isSaving;

  /// The profile of the currently logged-in user, or null if unauthenticated.
  UserModel? get currentUser => _currentUser;

  /// The latest error message, if any occurred during auth actions.
  String? get errorMessage => _errorMessage;

  /// Latest success notice (e.g. after registration), if any.
  String? get successMessage => _successMessage;

  // ── Convenience Aliases (matching Guide Edition 3.0 conventions) ──────────
  bool get isChecking => _isCheckingSession;
  bool get isLoggedIn => _isAuthenticated;
  bool get isBusy => _isLoading;
  UserModel? get user => _currentUser;
  String? get error => _errorMessage;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Called once during app startup to check if a stored session exists in
  /// secure storage, immediately hydrate [currentUser] from the local profile
  /// cache if present, and refresh from `GET /users/me`.
  Future<void> initialize() async {
    _isCheckingSession = true;
    _didStartupProfileRetry = false;
    _errorMessage = null;
    notifyListeners();

    try {
      final hasStoredSession = await _service.hasSession();
      debugPrint(
        '[PROFILE] AuthProvider.initialize: hasSession=$hasStoredSession',
      );
      if (!hasStoredSession) {
        _isAuthenticated = false;
        _currentUser = null;
        return;
      }

      // 1. Hydrate immediately from local profile cache so greeting/profile
      //    render without waiting on the network refresh.
      try {
        final cached = await _service.getCachedUser();
        if (cached != null) {
          _currentUser = cached;
          _isAuthenticated = true;
          debugPrint(
            '[PROFILE] AuthProvider.initialize: hydrated from cache name="${cached.name}"',
          );
          notifyListeners();
        }
      } catch (e) {
        debugPrint(
          '[PROFILE] AuthProvider.initialize: catch cache-read error="$e"',
        );
      }

      // 2. Refresh profile from the backend.
      try {
        final fresh = await _service.getCurrentUser();
        _currentUser = fresh;
        _isAuthenticated = true;
        debugPrint(
          '[PROFILE] AuthProvider.initialize: got user: ${fresh.name}',
        );
      } on ApiException catch (e) {
        if (e.isUnauthorized) {
          debugPrint(
            '[PROFILE] AuthProvider.initialize: catch ApiException(401) error="${e.message}"',
          );
          try {
            await _service.logout();
          } catch (_) {
            // Best-effort token cleanup on unauthorized startup check.
          }
          _isAuthenticated = false;
          _currentUser = null;
          _errorMessage = e.message;
        } else {
          // Transient / network / rate-limit / server failure: preserve the
          // stored session and any cached user instead of blanking or logging out.
          debugPrint(
            '[PROFILE] AuthProvider.initialize: catch ApiException(non-401 status=${e.statusCode}) error="${e.message}"',
          );
          _isAuthenticated = true;
          _errorMessage = e.message;
        }
      } catch (e) {
        debugPrint(
          '[PROFILE] AuthProvider.initialize: catch generic(getCurrentUser) error="$e"',
        );
        _isAuthenticated = true;
        _errorMessage = e.toString();
      }
    } catch (e) {
      debugPrint(
        '[PROFILE] AuthProvider.initialize: catch outer error="$e"',
      );
      _isAuthenticated = false;
      _currentUser = null;
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isCheckingSession = false;
      debugPrint(
        '[PROFILE] AuthProvider.initialize: finally isAuthenticated=$_isAuthenticated final _currentUser?.name=${_currentUser?.name}',
      );
      notifyListeners();
    }
  }

  /// Retries fetching `GET /users/me` once when authenticated with no hydrated
  /// [currentUser] (e.g. cold startup timing miss with no local cache), or
  /// forces a refresh when [force] is `true` (e.g. Home pull-to-refresh).
  Future<void> ensureCurrentUserLoaded({bool force = false}) async {
    if (!_isAuthenticated || _isCheckingSession || _isRefreshingUser) return;
    if (!force && (_currentUser != null || _didStartupProfileRetry)) return;

    _isRefreshingUser = true;
    if (!force) {
      _didStartupProfileRetry = true;
    }

    try {
      final fresh = await _service.getCurrentUser();
      _currentUser = fresh;
      _errorMessage = null;
      debugPrint(
        '[PROFILE] AuthProvider.ensureCurrentUserLoaded: got user: ${fresh.name}',
      );
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        debugPrint(
          '[PROFILE] AuthProvider.ensureCurrentUserLoaded: catch ApiException(401) error="${e.message}"',
        );
        try {
          await _service.logout();
        } catch (_) {
          // Best-effort cleanup.
        }
        _isAuthenticated = false;
        _currentUser = null;
        _errorMessage = e.message;
      } else {
        debugPrint(
          '[PROFILE] AuthProvider.ensureCurrentUserLoaded: catch ApiException(non-401 status=${e.statusCode}) error="${e.message}"',
        );
        _errorMessage = e.message;
      }
    } catch (e) {
      debugPrint(
        '[PROFILE] AuthProvider.ensureCurrentUserLoaded: catch generic error="$e"',
      );
      _errorMessage = e.toString();
    } finally {
      _isRefreshingUser = false;
      debugPrint(
        '[PROFILE] AuthProvider.ensureCurrentUserLoaded: finally _currentUser?.name=${_currentUser?.name}',
      );
      notifyListeners();
    }
  }

  /// Alias for [initialize] matching Guide Edition 3.0.
  Future<void> bootstrap() => initialize();

  /// Logs in using [email] and [password].
  ///
  /// Prevents duplicate submissions while an action is already in progress.
  /// Returns `true` on success, or `false` if authentication fails.
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    if (_isLoading) return false;

    return _runAuthAction(() => _service.login(
      email: email.trim(),
      password: password,
    ));
  }

  /// Registers a new user with [name], [email], and [password].
  ///
  /// Prevents duplicate submissions while an action is already in progress.
  /// Returns `true` on success, or `false` if registration fails.
  Future<bool> register({
    required String name,
    required String email,
    required String password,
  }) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      await _service.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
      );
      // Registration creates the account only; it never signs the user in.
      // Discard any session a service may have issued so the user must log in.
      await _service.logout();
      _isAuthenticated = false;
      _currentUser = null;
      _successMessage = registrationSuccessMessage;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Submits a password reset request for [email].
  Future<bool> forgotPassword(String email) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.forgotPassword(email.trim());
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Changes the user's password using [currentPassword] and [newPassword].
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_isLoading) return false;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Updates the signed-in user's profile fields.
  ///
  /// Prevents duplicate submissions while a save is already in progress.
  /// Returns `true` on success and updates [currentUser], or `false` on failure.
  Future<bool> updateProfile({
    String? name,
    String? email,
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? diabetesType,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _service.updateProfile(
        name: name?.trim(),
        email: email?.trim(),
        age: age,
        gender: gender,
        heightCm: heightCm,
        weightKg: weightKg,
        diabetesType: diabetesType,
      );
      _currentUser = updated;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Logs out the user and clears secure credentials.
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    try {
      await _service.logout();
    } finally {
      _isAuthenticated = false;
      _currentUser = null;
      _errorMessage = null;
      _successMessage = null;
      _isCheckingSession = false;
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Called by the networking layer when a token refresh fails and the session expires.
  void onSessionExpired() {
    _isAuthenticated = false;
    _currentUser = null;
    _errorMessage = 'Your session has expired. Please log in again.';
    notifyListeners();
  }

  /// Clears any currently displayed error message.
  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  /// Clears both error and success messages (e.g. when leaving a screen).
  void clearMessages() {
    if (_errorMessage != null || _successMessage != null) {
      _errorMessage = null;
      _successMessage = null;
      notifyListeners();
    }
  }

  /// Internal helper to execute an authentication action with state transitions.
  Future<bool> _runAuthAction(Future<UserModel> Function() action) async {
    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    notifyListeners();

    try {
      _currentUser = await action();
      _isAuthenticated = true;
      _isCheckingSession = false;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
