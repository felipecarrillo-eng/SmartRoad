import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiClient {
  ApiClient({String? baseUrl})
      : baseUrl = (baseUrl ?? defaultBase).replaceFirst(RegExp(r'/+$'), '');

  static const defaultBase = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://192.168.137.163:4000',
  );
  final String baseUrl;
  String? token;

  Uri _u(String path) => Uri.parse('$baseUrl$path');

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (token != null && token!.isNotEmpty)
          'Authorization': 'Bearer $token',
      };

  Future<void> _ensureToken() async {
    if (token != null && token!.isNotEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('srs_token');
  }

  Future<Map<String, dynamic>> _send(String method, String path,
      [Object? body]) async {
    await _ensureToken();
    final uri = _u(path);
    final headers = _headers;
    final encoded = body == null ? null : jsonEncode(body);
    final http.Response response;
    switch (method) {
      case 'GET':
        response = await http
            .get(uri, headers: headers)
            .timeout(const Duration(seconds: 12));
      case 'POST':
        response = await http
            .post(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 12));
      case 'PUT':
        response = await http
            .put(uri, headers: headers, body: encoded)
            .timeout(const Duration(seconds: 12));
      default:
        throw ApiException('Método no soportado: $method');
    }
    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    final data =
        decoded is Map<String, dynamic> ? decoded : <String, dynamic>{};
    if (response.statusCode == 401) {
      token = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('srs_token');
      await prefs.remove('srs_user');
    }
    if (response.statusCode >= 400) {
      throw ApiException(
          data['error']?.toString() ?? 'Error ${response.statusCode}');
    }
    return data;
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final data = await _send(
        'POST', '/api/auth/login', {'email': email, 'password': password});
    token = data['token'] as String?;
    return data;
  }

  Future<Map<String, dynamic>> me() => _send('GET', '/api/auth/me');

  Future<Map<String, dynamic>> registerDriver(Map<String, dynamic> body) async {
    final data = await _send('POST', '/api/auth/register-driver', body);
    token = data['token'] as String?;
    return data;
  }

  Future<List<dynamic>> vehicles() async {
    final data = await _send('GET', '/api/vehicles');
    return data['vehicles'] as List<dynamic>? ?? [];
  }

  Future<List<dynamic>> events() async {
    final data = await _send('GET', '/api/events');
    return data['events'] as List<dynamic>? ?? [];
  }

  Future<List<dynamic>> activeAlerts() async {
    final data = await _send('GET', '/api/alerts/active');
    return data['alerts'] as List<dynamic>? ?? [];
  }

  Future<void> acknowledgeAlert(int id) async {
    await _send('POST', '/api/alerts/$id/actions', {
      'accion': 'CONFIRMADA',
      'meta': 'Atendida desde la aplicación móvil',
    });
  }

  Future<Map<String, dynamic>> driverProfile() async {
    final data = await _send('GET', '/api/drivers/me/profile');
    return data['driver'] as Map<String, dynamic>? ?? {};
  }

  Future<List<dynamic>> driverEvents() async {
    final data = await _send('GET', '/api/drivers/me/events');
    return data['events'] as List<dynamic>? ?? [];
  }

  Future<Map<String, dynamic>> testDriverDrowsiness(
      {required String nivel, String? descripcion}) async {
    return _send('POST', '/api/telemetry/driver-drowsiness-test', {
      'nivel': nivel,
      if (descripcion != null) 'descripcion': descripcion,
    });
  }

  Future<Map<String, dynamic>> config() async {
    final data = await _send('GET', '/api/config');
    return data['config'] as Map<String, dynamic>? ?? {};
  }

  Future<void> updateConfig(Map<String, dynamic> body) async {
    await _send('PUT', '/api/config', body);
  }

  Future<void> reportSos() async {
    await _send('POST', '/api/telemetry/driver-sos', {});
  }
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}
