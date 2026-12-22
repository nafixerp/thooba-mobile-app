import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'prefs.dart';

/// A failed API call, already carrying a message that is safe to show.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.errors});

  final String message;
  final int? statusCode;

  /// Laravel 422 validation bag: {"phone": ["..."], ...}
  final Map<String, List<String>>? errors;

  bool get isUnauthorized => statusCode == 401;
  bool get isValidation => statusCode == 422;

  /// First validation message for [field], if the server sent one.
  String? fieldError(String field) => errors?[field]?.first;

  @override
  String toString() => message;
}

/// Everything the app knows about talking to the Laravel backend.
///
/// The base URL is not compiled in — it lives in SharedPreferences and is
/// edited from the in-app Server Settings screen, so one build can point at
/// localhost, a staging box or production.
class ApiClient {
  ApiClient._() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 60),
        headers: {'Accept': 'application/json'},
        // We inspect the status ourselves so Dio never throws for 4xx.
        validateStatus: (s) => s != null && s < 500,
      ),
    );

    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(requestBody: true, responseBody: true, error: true),
      );
    }
  }

  static final ApiClient instance = ApiClient._();

  late final Dio _dio;

  /// The live server. Release builds always use it; only debug builds can
  /// point elsewhere (for testing against a local server).
  static const String defaultBaseUrl =
      'https://thoobajewellerry.in/thooba/api/v1';

  String? _token;

  /// Called when the server rejects our token, so the UI can bounce to login.
  void Function()? onUnauthorized;

  String get baseUrl => kDebugMode
      ? (Prefs.instance.getString(Prefs.kBaseUrl) ?? defaultBaseUrl)
      : defaultBaseUrl;

  Future<void> setBaseUrl(String url) async {
    await Prefs.instance.setString(Prefs.kBaseUrl, normalizeBaseUrl(url));
  }

  void setToken(String? token) => _token = token;

  /// Accepts what a user would realistically type ("192.168.1.5:8080/schemeerp")
  /// and turns it into a full `/api/v1` base URL.
  static String normalizeBaseUrl(String input) {
    var url = input.trim();
    if (url.isEmpty) return defaultBaseUrl;

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      url = 'http://$url';
    }

    url = url.replaceAll(RegExp(r'/+$'), '');

    if (!url.contains('/api/v1')) {
      url = '$url/api/v1';
    }

    return url;
  }

  /// Absolute URL for the "server root", used to sanity-check connectivity.
  static String rootOf(String baseUrl) =>
      baseUrl.replaceAll(RegExp(r'/api/v1/?$'), '');

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    if (_token != null) 'Authorization': 'Bearer $_token',
  };

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) => _send(
    () => _dio.get(
      '$baseUrl$path',
      queryParameters: query,
      options: Options(headers: _headers),
    ),
  );

  Future<dynamic> post(String path, {Map<String, dynamic>? body}) => _send(
    () => _dio.post(
      '$baseUrl$path',
      data: body,
      options: Options(headers: _headers),
    ),
  );

  Future<dynamic> put(String path, {Map<String, dynamic>? body}) => _send(
    () => _dio.put(
      '$baseUrl$path',
      data: body,
      options: Options(headers: _headers),
    ),
  );

  /// Multipart POST — used for the GPay screenshot and the profile photo.
  Future<dynamic> upload(
    String path, {
    required Map<String, dynamic> fields,
    String? filePath,
    String fileField = 'screenshot',
  }) {
    final form = FormData.fromMap({
      ...fields.map((k, v) => MapEntry(k, v?.toString())),
      if (filePath != null)
        fileField: MultipartFile.fromFileSync(
          filePath,
          filename: filePath.split(Platform.pathSeparator).last,
        ),
    });

    return _send(
      () => _dio.post(
        '$baseUrl$path',
        data: form,
        options: Options(headers: _headers),
      ),
    );
  }

  /// Runs a request and unwraps the Laravel `{success, message, data}` envelope.
  Future<dynamic> _send(Future<Response> Function() request) async {
    late Response res;

    try {
      res = await request();
    } on DioException catch (e) {
      throw ApiException(_networkMessage(e));
    }

    final body = res.data;
    final status = res.statusCode ?? 0;

    if (status == 401) {
      onUnauthorized?.call();
      throw ApiException(
        _messageOf(body) ?? 'Your session has expired. Please login again.',
        statusCode: 401,
      );
    }

    if (status >= 400 || (body is Map && body['success'] == false)) {
      throw ApiException(
        _messageOf(body) ?? 'Something went wrong. Please try again.',
        statusCode: status,
        errors: _errorsOf(body),
      );
    }

    if (body is Map && body.containsKey('data')) return body['data'];

    return body;
  }

  /// The full envelope, for the few calls that need `token` alongside `data`.
  Future<Map<String, dynamic>> postRaw(
    String path, {
    Map<String, dynamic>? body,
  }) async {
    late Response res;

    try {
      res = await _dio.post(
        '$baseUrl$path',
        data: body,
        options: Options(headers: _headers),
      );
    } on DioException catch (e) {
      throw ApiException(_networkMessage(e));
    }

    final data = res.data;
    final status = res.statusCode ?? 0;

    if (status >= 400 || (data is Map && data['success'] == false)) {
      throw ApiException(
        _messageOf(data) ?? 'Something went wrong. Please try again.',
        statusCode: status,
        errors: _errorsOf(data),
      );
    }

    return Map<String, dynamic>.from(data as Map);
  }

  String? _messageOf(dynamic body) {
    if (body is Map) {
      final m = body['message'];
      if (m is String && m.isNotEmpty) return m;
    }
    return null;
  }

  Map<String, List<String>>? _errorsOf(dynamic body) {
    if (body is! Map) return null;
    final errors = body['errors'];
    if (errors is! Map) return null;

    return errors.map(
      (k, v) => MapEntry(
        k.toString(),
        (v is List ? v : [v]).map((e) => e.toString()).toList(),
      ),
    );
  }

  String _networkMessage(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'The server took too long to respond. Check your connection.';
      case DioExceptionType.connectionError:
      case DioExceptionType.unknown:
        return 'Cannot reach the server at $baseUrl.\n'
            'Check the server address in Settings and that you are on the same network.';
      case DioExceptionType.badCertificate:
        return 'The server certificate could not be trusted.';
      case DioExceptionType.cancel:
        return 'Request cancelled.';
      case DioExceptionType.badResponse:
        return _messageOf(e.response?.data) ?? 'The server returned an error.';
      default:
        return 'Could not complete the request. Please try again.';
    }
  }

  /// Used by the Settings screen's "Test connection" button.
  Future<bool> ping(String candidateBaseUrl) async {
    try {
      final res = await _dio.get(
        '$candidateBaseUrl/app-config',
        options: Options(headers: {'Accept': 'application/json'}),
      );
      return res.statusCode == 200 && res.data is Map;
    } catch (_) {
      return false;
    }
  }
}
