import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'local_storage_service.dart';

/// Result returned from a cloud synchronization attempt.
class SyncResult {
  const SyncResult({
    required this.success,
    required this.message,
    this.syncedAt,
  });

  final bool success;
  final String message;
  final DateTime? syncedAt;
}

/// Abstract provider interface so Firebase, Supabase, Google Drive, or WebDAV
/// can be plugged in later without modifying any UI or state logic.
abstract class CloudSyncProvider {
  Future<SyncResult> testConnection();
  Future<SyncBundle?> pullBundle();
  Future<SyncResult> pushBundle(SyncBundle bundle);
}

/// Default no-op provider used when the user chooses strictly local storage.
class LocalOnlySyncProvider implements CloudSyncProvider {
  @override
  Future<SyncResult> testConnection() async {
    return const SyncResult(
      success: true,
      message: 'وضع الحفظ المحلي فقط مفعّل — لا يوجد اتصال سحابي مطلوب.',
    );
  }

  @override
  Future<SyncBundle?> pullBundle() async => null;

  @override
  Future<SyncResult> pushBundle(SyncBundle bundle) async {
    return const SyncResult(
      success: true,
      message: 'تم الحفظ محلياً على الجهاز.',
    );
  }
}

/// Generic REST API cloud sync provider supporting custom servers, Supabase Edge Functions,
/// Cloudflare Workers, or self-hosted WebDAV-like JSON endpoints.
///
/// Expected contract:
/// - `GET <endpointUrl>` returns HTTP 200 with a JSON [SyncBundle] (or 404/204 if empty)
/// - `PUT <endpointUrl>` accepts a JSON [SyncBundle] body and returns HTTP 200/201/204
class RestCloudSyncProvider implements CloudSyncProvider {
  RestCloudSyncProvider({
    required this.endpointUrl,
    this.authToken = '',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String endpointUrl;
  final String authToken;
  final http.Client _client;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json; charset=utf-8',
        'Accept': 'application/json',
        if (authToken.trim().isNotEmpty) 'Authorization': 'Bearer ${authToken.trim()}',
      };

  Uri? _parseUri() {
    final trimmed = endpointUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || (!uri.isScheme('http') && !uri.isScheme('https'))) {
      return null;
    }
    return uri;
  }

  @override
  Future<SyncResult> testConnection() async {
    final uri = _parseUri();
    if (uri == null) {
      return const SyncResult(
        success: false,
        message: 'الرابط غير صالح. يجب أن يبدأ بـ https:// أو http://',
      );
    }
    try {
      final response = await _client
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 12));
      if (response.statusCode >= 200 && response.statusCode < 300 ||
          response.statusCode == 404) {
        return const SyncResult(
          success: true,
          message: 'تم الاتصال بالخادم السحابي بنجاح.',
        );
      }
      return SyncResult(
        success: false,
        message: 'رفض الخادم الاتصال (رمز الحالة: ${response.statusCode}).',
      );
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'تعذّر الوصول إلى الخادم السحابي: $e',
      );
    }
  }

  @override
  Future<SyncBundle?> pullBundle() async {
    final uri = _parseUri();
    if (uri == null) return null;
    final response = await _client
        .get(uri, headers: _headers)
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 204 || response.statusCode == 404) {
      return null;
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException('HTTP ${response.statusCode}: ${response.body}');
    }
    if (response.body.trim().isEmpty) return null;
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    return SyncBundle.fromJson(decoded);
  }

  @override
  Future<SyncResult> pushBundle(SyncBundle bundle) async {
    final uri = _parseUri();
    if (uri == null) {
      return const SyncResult(
        success: false,
        message: 'الرابط غير صالح.',
      );
    }
    final response = await _client
        .put(
          uri,
          headers: _headers,
          body: jsonEncode(bundle.toJson()),
        )
        .timeout(const Duration(seconds: 25));
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return SyncResult(
        success: true,
        message: 'تمت المزامنة السحابية وحفظ النسخة بنجاح.',
        syncedAt: DateTime.now().toUtc(),
      );
    }
    return SyncResult(
      success: false,
      message: 'فشل الرفع إلى السحابة (رمز الحالة: ${response.statusCode}).',
    );
  }
}

class HttpException implements Exception {
  HttpException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Orchestrates two-way pull → merge → push sync without ever blocking offline usage.
class CloudSyncCoordinator {
  CloudSyncCoordinator({
    required this.storage,
    required CloudSyncProvider provider,
  }) : _provider = provider;

  final LocalStorageService storage;
  CloudSyncProvider _provider;

  void updateProvider(CloudSyncProvider provider) {
    _provider = provider;
  }

  static CloudSyncProvider providerFromConfig(CloudSyncConfig config) {
    if (config.isCloudEnabled) {
      return RestCloudSyncProvider(
        endpointUrl: config.endpointUrl,
        authToken: config.authToken,
      );
    }
    return LocalOnlySyncProvider();
  }

  Future<SyncResult> testConnection() => _provider.testConnection();

  Future<SyncResult> syncNow() async {
    try {
      final remote = await _provider.pullBundle();
      if (remote != null) {
        await storage.mergeBundle(remote);
      }
      final mergedLocal = await storage.buildBundle();
      return await _provider.pushBundle(mergedLocal);
    } catch (e) {
      return SyncResult(
        success: false,
        message: 'تعذرت المزامنة حالياً، بياناتك محفوظة محلياً بأمان. ($e)',
      );
    }
  }
}
