import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/app_database.dart';
import '../network/api_exception.dart';

/// Shared behaviour for every view-model:
///  - `loading` and `error` state that screens can show,
///  - [guard] to run an action and turn any exception into a friendly message,
///  - safe notify (no "used after dispose" crashes when a screen closes during an await),
///  - [reloadOn] to refresh automatically when a sync changes the tables a screen shows.
abstract class BaseViewModel extends ChangeNotifier {
  bool _disposed = false;
  bool _loading = false;
  String? _error;
  StreamSubscription<Set<String>>? _dbSub;

  bool get loading => _loading;
  String? get error => _error;
  bool get disposed => _disposed;

  @protected
  set loading(bool v) {
    _loading = v;
    notify();
  }

  @protected
  set error(String? v) {
    _error = v;
    notify();
  }

  void clearError() => error = null;

  @protected
  void notify() {
    if (!_disposed) notifyListeners();
  }

  /// Runs [action]; on failure stores a readable message in [error] and returns null.
  @protected
  Future<T?> guard<T>(Future<T> Function() action, {bool showLoading = true}) async {
    if (showLoading) _loading = true;
    _error = null;
    notify();
    try {
      return await action();
    } on ApiException catch (e) {
      _error = e.message;
      return null;
    } on Object catch (e, st) {
      debugPrint('ViewModel error: $e\n$st');
      _error = 'Something went wrong. Please try again.';
      return null;
    } finally {
      if (showLoading) _loading = false;
      notify();
    }
  }

  /// Calls [reload] whenever one of [tables] changes in the local database.
  @protected
  void reloadOn(AppDatabase db, Set<String> tables, Future<void> Function() reload) {
    _dbSub?.cancel();
    _dbSub = db.changes.where((changed) => changed.any(tables.contains)).listen((_) {
      if (!_disposed) reload();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _dbSub?.cancel();
    super.dispose();
  }
}
