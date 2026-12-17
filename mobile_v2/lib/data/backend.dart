import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/env.dart';
import 'models.dart';

/// Thrown for API errors with a message that can be shown to the user.
class ApiException implements Exception {
  ApiException(this.message, [this.statusCode]);
  final String message;
  final int? statusCode;
  @override
  String toString() => message;
}

/// Client for the SMROD Django REST API (`/api/v1`).
///
/// Auth is JWT (SimpleJWT): the access token is sent as a Bearer header and
/// refreshed automatically with the stored refresh token when it expires.
class Backend {
  Backend._();
  static final Backend instance = Backend._();

  static const _kAccess = 'smrod.access';
  static const _kRefresh = 'smrod.refresh';
  static const _kBioEmail = 'smrod.bio.email';
  static const _kBioPass = 'smrod.bio.pass';
  final _store = const FlutterSecureStorage();

  String? _access;
  String? _refresh;
  bool _initialized = false;
  bool get initialized => _initialized;
  bool get hasSession => _refresh != null;

  /// Fires when the refresh token is rejected and the user must sign in again.
  final _expired = StreamController<void>.broadcast();
  Stream<void> get sessionExpired => _expired.stream;

  late final Dio _dio = Dio(BaseOptions(
    baseUrl: Env.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    contentType: Headers.jsonContentType,
  ))
    ..interceptors.add(QueuedInterceptorsWrapper(
      onRequest: (o, h) {
        if (_access != null && o.extra['noAuth'] != true) {
          o.headers['Authorization'] = 'Bearer $_access';
        }
        h.next(o);
      },
      onError: (e, h) async {
        final req = e.requestOptions;
        if (e.response?.statusCode == 401 &&
            req.extra['noAuth'] != true &&
            req.extra['retried'] != true &&
            _refresh != null) {
          if (await _refreshTokens()) {
            req.extra['retried'] = true;
            req.headers['Authorization'] = 'Bearer $_access';
            try {
              return h.resolve(await _dio.fetch(req));
            } on DioException catch (err) {
              return h.next(err);
            }
          }
          await _clearTokens();
          _expired.add(null);
        }
        h.next(e);
      },
    ));

  Future<void> init() async {
    try {
      _access = await _store.read(key: _kAccess);
      _refresh = await _store.read(key: _kRefresh);
    } catch (e) {
      debugPrint('Token storage unavailable: $e');
    }
    _initialized = true;
  }

  Future<void> saveBiometricCredentials(String email, String password) async {
    try {
      await _store.write(key: _kBioEmail, value: email.trim());
      await _store.write(key: _kBioPass, value: password);
    } catch (_) {}
  }

  Future<(String, String)?> readBiometricCredentials() async {
    try {
      final e = await _store.read(key: _kBioEmail);
      final p = await _store.read(key: _kBioPass);
      if (e != null && e.isNotEmpty && p != null && p.isNotEmpty) {
        return (e, p);
      }
    } catch (_) {}
    return null;
  }

  Future<bool> _refreshTokens() async {
    try {
      final res = await _dio.post('/auth/refresh/',
          data: {'refresh': _refresh}, options: Options(extra: {'noAuth': true}));
      await _saveTokens(res.data['access'], res.data['refresh'] ?? _refresh);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _saveTokens(String? access, String? refresh) async {
    _access = access;
    _refresh = refresh;
    try {
      await _store.write(key: _kAccess, value: access);
      await _store.write(key: _kRefresh, value: refresh);
    } catch (e) {
      debugPrint('Token storage write failed: $e');
    }
  }

  Future<void> _clearTokens() async {
    _access = null;
    _refresh = null;
    try {
      await _store.delete(key: _kAccess);
      await _store.delete(key: _kRefresh);
    } catch (_) {}
  }

  Future<dynamic> _call(Future<Response> Function() f) async {
    try {
      return (await f()).data;
    } on DioException catch (e) {
      throw ApiException(_message(e), e.response?.statusCode);
    }
  }

  Future<dynamic> _get(String p, [Map<String, dynamic>? q]) =>
      _call(() => _dio.get(p, queryParameters: q));
  Future<dynamic> _post(String p, [Object? data]) => _call(() => _dio.post(p, data: data));
  Future<dynamic> _patch(String p, Object data) => _call(() => _dio.patch(p, data: data));

  // ---------------------------------------------------------------- Auth

  Future<UserProfile> _session(dynamic data) async {
    await _saveTokens(data['access'], data['refresh']);
    return UserProfile.fromJson(Map<String, dynamic>.from(data['user']));
  }

  Future<UserProfile> signIn(String email, String password) async => _session(await _call(() =>
      _dio.post('/auth/login/',
          data: {'email': email.trim(), 'password': password},
          options: Options(extra: {'noAuth': true}))));

  Future<UserProfile> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
  }) async =>
      _session(await _call(() => _dio.post('/auth/register/',
          data: {
            'email': email.trim(),
            'password': password,
            'full_name': fullName.trim(),
            'phone': phone.trim(),
          },
          options: Options(extra: {'noAuth': true}))));

  Future<UserProfile> signInWithGoogle({String? idToken, String? accessToken}) async =>
      _session(await _call(() => _dio.post('/auth/google/',
          data: {
            if (idToken != null && idToken.isNotEmpty) 'id_token': idToken,
            if (accessToken != null && accessToken.isNotEmpty) 'access_token': accessToken,
          },
          options: Options(extra: {'noAuth': true}))));

  Future<void> resetPassword(String email) => _call(() => _dio.post('/auth/password-reset/',
      data: {'email': email.trim()}, options: Options(extra: {'noAuth': true})));

  Future<void> changePassword(String oldPassword, String newPassword) async {
    final data = await _post('/auth/change-password/',
        {'old_password': oldPassword, 'new_password': newPassword});
    await _saveTokens(data['access'], data['refresh']);
  }

  Future<void> signOut() async {
    final r = _refresh;
    if (r != null) {
      try {
        await _dio.post('/auth/logout/', data: {'refresh': r});
      } catch (_) {}
    }
    await _clearTokens();
  }

  Future<UserProfile> loadProfile() async =>
      UserProfile.fromJson(Map<String, dynamic>.from(await _get('/auth/me/')));

  Future<UserProfile> saveProfile(String fullName, String phone) async => UserProfile.fromJson(
      Map<String, dynamic>.from(await _patch('/auth/me/', {'full_name': fullName, 'phone': phone})));

  // ---------------------------------------------------------- Live data

  /// One request with everything the app shows: vehicle, events, commands,
  /// geofences and the server-side risk score.
  Future<LiveSnapshot> live() async =>
      LiveSnapshot.fromJson(Map<String, dynamic>.from(await _get('/me/live/')));

  Future<DeviceLookup> lookupDevice(String serial) async => DeviceLookup.fromJson(
      Map<String, dynamic>.from(await _get('/me/devices/lookup/', {'serial': serial})));

  Future<Vehicle> pairDevice({
    required String serial,
    required String plateNumber,
    required String make,
    required String model,
  }) async =>
      Vehicle.fromRow(Map<String, dynamic>.from(await _post('/me/vehicle/pair/', {
        'serial_number': serial,
        'plate_number': plateNumber,
        'make': make,
        'model': model,
      })));

  Future<RemoteCommand> sendCommand(String type) async => RemoteCommand.fromRow(
      Map<String, dynamic>.from(await _post('/me/commands/', {'command_type': type})));

  Future<SecurityEvent> setEventStatus(String id, String status) async => SecurityEvent.fromRow(
      Map<String, dynamic>.from(await _patch('/me/events/$id/', {'status': status})));

  Future<void> markAllRead() => _post('/me/events/read-all/');

  Future<SecurityEvent> sos({double? lat, double? lng}) async => SecurityEvent.fromRow(
      Map<String, dynamic>.from(await _post('/me/sos/', {
        if (lat != null) 'latitude': lat,
        if (lng != null) 'longitude': lng,
      })));

  Future<AiAnalysis> analyzeEvent(String id) async =>
      AiAnalysis.fromJson(Map<String, dynamic>.from(await _post('/me/events/$id/analyze/')));

  Future<Geofence> createGeofence(Map<String, dynamic> body) async =>
      Geofence.fromRow(Map<String, dynamic>.from(await _post('/me/geofences/', body)));

  Future<Geofence> updateGeofence(String id, Map<String, dynamic> body) async =>
      Geofence.fromRow(Map<String, dynamic>.from(await _patch('/me/geofences/$id/', body)));

  Future<void> deleteGeofence(String id) => _call(() => _dio.delete('/me/geofences/$id/'));

  Future<List<BiometricStartRequest>> pendingStartAuth() async {
    final data = await _get('/me/start-auth/pending/');
    final list = data is List ? data : const [];
    return list
        .whereType<Map>()
        .map((e) => BiometricStartRequest.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<BiometricStartRequest> approveStartAuth(
    String id, {
    required bool biometricOk,
    String biometricMethod = 'biometric',
  }) async =>
      BiometricStartRequest.fromJson(Map<String, dynamic>.from(await _post(
        '/me/start-auth/$id/approve/',
        {'biometric_ok': biometricOk, 'biometric_method': biometricMethod},
      )));

  Future<BiometricStartRequest> denyStartAuth(String id, {String reason = 'Denied by owner'}) async =>
      BiometricStartRequest.fromJson(Map<String, dynamic>.from(
          await _post('/me/start-auth/$id/deny/', {'reason': reason})));

  Future<Map<String, dynamic>> nearbyEmergency(double lat, double lng) async =>
      Map<String, dynamic>.from(await _get('/me/emergency/nearby/', {'lat': lat, 'lng': lng}));

  Future<Map<String, dynamic>> diagnoseVehicle() async =>
      Map<String, dynamic>.from(await _get('/me/vehicle/diagnose/'));
}

String _message(DioException e) {
  final data = e.response?.data;
  if (data is Map) {
    if (data['detail'] != null) return '${data['detail']}';
    for (final v in data.values) {
      if (v is List && v.isNotEmpty) return '${v.first}';
      if (v is String) return v;
    }
  }
  final code = e.response?.statusCode;
  if (code != null && code >= 500) return 'VSCU100 server error ($code). Try again shortly.';
  if (code == 404) return 'Not found.';
  if (e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.connectionError) {
    return 'No connection to VSCU100 servers. Check your internet.';
  }
  return e.message ?? 'Request failed.';
}

/// Human-readable message for any error.
String friendlyError(Object e) {
  if (e is ApiException) return e.message;
  if (e is DioException) return _message(e);
  return '$e'.replaceFirst('Exception: ', '');
}
