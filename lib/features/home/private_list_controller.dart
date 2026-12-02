import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/api/api_failure.dart';
import '../../core/api/page_result.dart';
import '../../core/api/private_api.dart';

class PrivateListController<T> extends ChangeNotifier {
  PrivateListController(this.api, this.fetch) : _epoch = api.sessionEpoch {
    api.addListener(_onSession);
  }

  final PrivateApi api;
  final Future<PageResult<T>> Function(String query, int page) fetch;
  int _epoch;
  int _request = 0;
  bool _disposed = false;
  DateTime? _blockedUntil;
  Timer? _rateTimer;
  List<T> items = [];
  int page = 1;
  int pageSize = 20;
  int total = 0;
  String query = '';
  bool loading = false;
  bool hasLoaded = false;
  ApiFailure? error;
  bool get hasNext => page * pageSize < total;
  bool get isBlocked => _blockedUntil?.isAfter(DateTime.now()) ?? false;

  Future<void> load({String? query, int? page}) async {
    if (!api.canAccessPrivateArea || isBlocked) return;
    final targetQuery = query ?? this.query;
    final targetPage = page ?? 1;
    final request = ++_request;
    final epoch = api.sessionEpoch;
    loading = true;
    error = null;
    notifyListeners();
    try {
      final result = await fetch(targetQuery, targetPage);
      if (!_valid(request, epoch)) return;
      items = result.items;
      total = result.total;
      this.page = result.page;
      pageSize = result.pageSize;
      this.query = targetQuery;
      hasLoaded = true;
    } on ApiFailure catch (failure) {
      if (!_valid(request, epoch)) return;
      error = failure;
      if (failure.kind == ApiFailureKind.rateLimited) {
        final wait =
            failure.retryAfter != null && failure.retryAfter! > Duration.zero
            ? failure.retryAfter!
            : const Duration(seconds: 60);
        _blockedUntil = DateTime.now().add(wait);
        _rateTimer?.cancel();
        _rateTimer = Timer(wait, () {
          if (!_disposed) notifyListeners();
        });
      }
    } finally {
      if (_valid(request, epoch)) {
        loading = false;
        notifyListeners();
      }
    }
  }

  bool _valid(int request, int epoch) =>
      !_disposed &&
      request == _request &&
      epoch == api.sessionEpoch &&
      api.canAccessPrivateArea;

  void _onSession() {
    if (api.sessionEpoch != _epoch || !api.canAccessPrivateArea) {
      _epoch = api.sessionEpoch;
      _request++;
      items = [];
      total = 0;
      page = 1;
      pageSize = 20;
      query = '';
      loading = false;
      hasLoaded = false;
      error = null;
      _blockedUntil = null;
      _rateTimer?.cancel();
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _rateTimer?.cancel();
    api.removeListener(_onSession);
    super.dispose();
  }
}
