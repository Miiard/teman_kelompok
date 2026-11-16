import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config.dart';

class ApiException implements Exception {
  ApiException(this.message, [this.status = 0]);
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// Klien HTTP tipis untuk backend PHP.
class ApiService {
  String baseUrl = kDefaultApiBase;
  String? token;

  /// Dipanggil saat server menjawab 401 (sesi habis).
  void Function()? onUnauthorized;

  Future<Map<String, dynamic>> get(String path) => _send('GET', path);
  Future<Map<String, dynamic>> post(String path, [Map<String, dynamic>? body]) =>
      _send('POST', path, body ?? const {});

  Future<Map<String, dynamic>> _send(String method, String path,
      [Map<String, dynamic>? body]) async {
    final uri = Uri.parse('${baseUrl.replaceAll(RegExp(r'/+$'), '')}$path');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
    http.Response res;
    try {
      final f = method == 'GET'
          ? http.get(uri, headers: headers)
          : http.post(uri, headers: headers, body: jsonEncode(body ?? const {}));
      res = await f.timeout(const Duration(seconds: 12));
    } on TimeoutException {
      throw ApiException(
          'Server tidak merespons. Pastikan backend Docker menyala dan alamat server benar.');
    } on SocketException {
      throw ApiException(
          'Tidak bisa terhubung ke server. Cek alamat server dan koneksi WiFi.');
    } on http.ClientException {
      throw ApiException(
          'Tidak bisa terhubung ke server. Cek alamat server dan koneksi WiFi.');
    }

    Map<String, dynamic> json;
    try {
      final d = jsonDecode(utf8.decode(res.bodyBytes));
      json = d is Map<String, dynamic> ? d : <String, dynamic>{};
    } catch (_) {
      throw ApiException('Jawaban server tidak dikenali (${res.statusCode}).', res.statusCode);
    }
    if (res.statusCode == 401 && token != null) {
      onUnauthorized?.call();
    }
    if (res.statusCode >= 400) {
      throw ApiException(
          (json['error'] ?? 'Terjadi kesalahan (${res.statusCode}).').toString(),
          res.statusCode);
    }
    return json;
  }
}
