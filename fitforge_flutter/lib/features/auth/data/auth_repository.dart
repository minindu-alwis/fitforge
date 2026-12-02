import 'dart:convert';

import '../../../core/data/app_database.dart';
import '../../../core/network/api_client.dart';
import 'app_user.dart';
import 'token_storage.dart';

/// Login, registration and the user profile. Logging in needs the internet (the server has to
/// check the password), but once logged in the token and the user are cached, so the app opens
/// and works offline afterwards.
class AuthRepository {
  AuthRepository({required this.api, required this.db, required this.tokens});

  final ApiClient api;
  final AppDatabase db;
  final TokenStorage tokens;

  static const _userKey = 'cached_user';

  /// On free hosting the first request after a quiet spell can be slow (the server function and
  /// its database connection start cold), so signing in gets longer than the normal 20 s timeout.
  static const signInTimeout = Duration(seconds: 60);

  /// Restores a previous login without using the network.
  Future<AppUser?> restoreSession() async {
    final token = await tokens.read();
    final raw = await db.getMeta(_userKey);
    if (token == null || raw == null) return null;
    api.token = token;
    return AppUser.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
  }

  Future<AppUser> login(String email, String password) async {
    final res = await api.post('/api/v1/auth/login', {'email': email.trim(), 'password': password},
        timeout: signInTimeout);
    return _storeSession(res);
  }

  Future<AppUser> register({
    required String name,
    required String email,
    required String password,
    UserProfile? profile,
  }) async {
    final res = await api.post('/api/v1/auth/register', {
      'name': name.trim(),
      'email': email.trim(),
      'password': password,
      if (profile != null) 'profile': profile.toJson(),
    }, timeout: signInTimeout);
    return _storeSession(res);
  }

  /// Fetches the latest profile from the server (for example after editing it on another phone).
  Future<AppUser> refreshMe() async {
    final res = await api.get('/api/v1/auth/me');
    return _cacheUser(res['user']);
  }

  Future<AppUser> updateProfile({String? name, UserProfile? profile}) async {
    final res = await api.put('/api/v1/auth/me', {
      if (name != null) 'name': name.trim(),
      if (profile != null) 'profile': profile.toJson(),
    });
    return _cacheUser(res['user']);
  }

  Future<void> deleteAccount() async {
    await api.delete('/api/v1/auth/me');
    await logout();
  }

  /// Removes the token and wipes the local database so the next user starts clean.
  Future<void> logout() async {
    api.token = null;
    await tokens.clear();
    await db.clearAll();
  }

  Future<AppUser> _storeSession(Map<String, dynamic> res) async {
    final token = res['token'] as String;
    // A different account may have used this phone before: start from an empty database.
    await db.clearAll();
    await tokens.write(token);
    api.token = token;
    return _cacheUser(res['user']);
  }

  Future<AppUser> _cacheUser(Object? json) async {
    final user = AppUser.fromJson(Map<String, dynamic>.from(json as Map));
    await db.setMeta(_userKey, jsonEncode(user.toJson()));
    return user;
  }
}
