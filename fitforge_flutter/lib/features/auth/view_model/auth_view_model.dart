import 'dart:async';

import '../../../core/network/api_exception.dart';
import '../../../core/sync/sync_service.dart';
import '../../../core/viewmodel/base_view_model.dart';
import '../data/app_user.dart';
import '../data/auth_repository.dart';

enum AuthStatus { unknown, signedOut, signedIn }

/// App-wide authentication state. The root widget switches between the login flow and the
/// main app based on [status].
class AuthViewModel extends BaseViewModel {
  AuthViewModel({required this.repository, required this.sync}) {
    repository.api.onUnauthorized = _onTokenRejected;
  }

  final AuthRepository repository;
  final SyncService sync;

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _user;
  Map<String, String> _fieldErrors = const {};

  AuthStatus get status => _status;
  AppUser? get user => _user;

  /// Field errors returned by the server (e.g. "email" → "An account with this email already exists").
  Map<String, String> get fieldErrors => _fieldErrors;

  Future<void> init() async {
    _user = await repository.restoreSession();
    _status = _user == null ? AuthStatus.signedOut : AuthStatus.signedIn;
    notify();
    if (_user != null) {
      unawaited(sync.start());
      unawaited(_refreshProfileQuietly());
    }
  }

  Future<bool> login(String email, String password) => _signIn(() => repository.login(email, password));

  Future<bool> register({required String name, required String email, required String password, UserProfile? profile}) =>
      _signIn(() => repository.register(name: name, email: email, password: password, profile: profile));

  bool _slowServer = false;
  Timer? _slowTimer;

  /// True when signing in has taken a while, usually because the server is starting cold.
  bool get slowServer => _slowServer;

  Future<bool> _signIn(Future<AppUser> Function() action) async {
    _fieldErrors = const {};
    loading = true;
    error = null;
    _slowTimer = Timer(const Duration(seconds: 6), () {
      _slowServer = true;
      notify();
    });
    try {
      _user = await action();
      await sync.reset();
      _status = AuthStatus.signedIn;
      unawaited(sync.start());
      return true;
    } on ApiException catch (e) {
      _fieldErrors = e.fieldErrors;
      error = e.isNetwork ? '${e.message} You need to be online to sign in the first time.' : e.message;
      return false;
    } finally {
      _slowTimer?.cancel();
      _slowServer = false;
      loading = false;
    }
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  Future<bool> updateProfile({String? name, UserProfile? profile}) async {
    final updated = await guard(() => repository.updateProfile(name: name, profile: profile));
    if (updated == null) return false;
    _user = updated;
    notify();
    return true;
  }

  Future<void> logout() async {
    sync.stop();
    await repository.logout();
    await sync.reset();
    _user = null;
    _status = AuthStatus.signedOut;
    notify();
  }

  Future<bool> deleteAccount() async {
    final ok = await guard(() async {
      sync.stop();
      await repository.deleteAccount();
      return true;
    });
    if (ok != true) return false;
    await sync.reset();
    _user = null;
    _status = AuthStatus.signedOut;
    notify();
    return true;
  }

  Future<void> _refreshProfileQuietly() async {
    try {
      _user = await repository.refreshMe();
      notify();
    } on ApiException {
      // Offline or server asleep: keep the cached profile.
    }
  }

  void _onTokenRejected() {
    if (_status == AuthStatus.signedIn) {
      error = 'Your session has expired. Please log in again.';
      unawaited(logout());
    }
  }
}
