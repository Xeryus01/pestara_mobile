// lib/services/api_service.dart
// Kompatibel Flutter Web (browser iPhone/Chrome) & native mobile

import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config.dart';

class ApiService {
  static final _storage = const FlutterSecureStorage();

  static Future<String?> getToken() async =>
      await _storage.read(key: 'auth_token');

  static Future<void> saveToken(String token) async =>
      await _storage.write(key: 'auth_token', value: token);

  static Future<void> deleteToken() async =>
      await _storage.delete(key: 'auth_token');

  // USER DATA
  static Future<void> saveUserData(String userData) async =>
      await _storage.write(key: 'user_data', value: userData);

  static Future<String?> getUserData() async =>
      await _storage.read(key: 'user_data');

  static Future<void> deleteUserData() async =>
      await _storage.delete(key: 'user_data');

  static Future<Map<String, String>> _authHeaders() async {
    final token = await getToken();
    return {
      'Content-Type': 'application/json',
      'Accept':       'application/json',
      if (token != null) 'Authorization': 'Bearer $token',
    };
  }

  static const Duration _timeout = Duration(seconds: AppConfig.timeoutSeconds);

  // ---------------------------------------------------------------------
  // PENANGANAN RESPONSE
  // Server hosting (mis. InfinityFree) terkadang membalas halaman HTML
  // (limit resource, maintenance, error 500) bukan JSON. Helper ini
  // memastikan kita tidak crash saat itu terjadi, dan memberi pesan yang
  // jelas ke pengguna.
  // ---------------------------------------------------------------------
  static Map<String, dynamic> _handleResponse(http.Response res) {
    // Coba decode JSON dulu, apapun status code-nya, karena Laravel
    // biasa mengirim body JSON yang valid juga untuk status error (4xx).
    Map<String, dynamic>? decoded;
    try {
      final body = jsonDecode(res.body);
      if (body is Map<String, dynamic>) {
        decoded = body;
      }
    } catch (_) {
      decoded = null;
    }

    if (decoded != null) {
      // Pastikan field 'success' selalu ada agar konsisten dipakai di UI.
      decoded.putIfAbsent('success', () => res.statusCode >= 200 && res.statusCode < 300);
      return decoded;
    }

    // Body bukan JSON valid (kemungkinan halaman HTML dari hosting).
    if (res.statusCode >= 500) {
      return {
        'success': false,
        'message': 'Server sedang bermasalah (kode ${res.statusCode}).\n'
            'Coba lagi beberapa saat lagi. Jika terus terjadi, '
            'hubungi admin untuk memeriksa status hosting.',
      };
    }

    if (res.statusCode == 404) {
      return {
        'success': false,
        'message': 'Alamat server tidak ditemukan (404).\n'
            'Periksa kembali baseUrl di config.dart.',
      };
    }

    return {
      'success': false,
      'message': 'Respons server tidak dikenali (kode ${res.statusCode}).\n'
          'Kemungkinan server sedang maintenance atau ada gangguan hosting.',
    };
  }

  static Map<String, dynamic> _networkError(Object e) {
    final msg = e.toString().toLowerCase();

    if (msg.contains('timeout') || msg.contains('timedout')) {
      return {
        'success': false,
        'message':
            'Server tidak merespons (timeout).\n'
            'Periksa koneksi internet Anda dan coba lagi. '
            'Jika berulang, server mungkin sedang sibuk atau gangguan.',
      };
    }

    if (msg.contains('connection refused') || msg.contains('errno = 111')) {
      return {
        'success': false,
        'message':
            'Koneksi ditolak oleh server.\n'
            'Server mungkin sedang down. Coba lagi beberapa saat lagi.',
      };
    }

    if (msg.contains('network is unreachable') ||
        msg.contains('no address associated') ||
        msg.contains('failed host lookup')) {
      return {
        'success': false,
        'message':
            'Tidak dapat menjangkau server.\n'
            'Periksa koneksi internet (WiFi/data seluler) Anda.',
      };
    }

    return {
      'success': false,
      'message': 'Kesalahan jaringan: ${e.toString()}',
    };
  }

  // LOGIN (dengan retry 1x untuk connection refused / timeout)
  static Future<Map<String, dynamic>> login({
    required String username,
    required String password,
    String? deviceInfo,
  }) async {
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        final res = await http
            .post(
              Uri.parse('${AppConfig.baseUrl}/api/login'),
              headers: {
                'Content-Type': 'application/json',
                'Accept':       'application/json',
              },
              body: jsonEncode({
                'username':    username,
                'password':    password,
                'device_info': deviceInfo ?? (kIsWeb ? 'Flutter Web' : 'Flutter Mobile'),
              }),
            )
            .timeout(_timeout);
        return _handleResponse(res);
      } catch (e) {
        final msg = e.toString().toLowerCase();
        final isRetryable = msg.contains('connection refused') ||
            msg.contains('errno = 111') ||
            msg.contains('timeout') ||
            msg.contains('timedout');

        // Retry 1x jika connection refused / timeout pada percobaan pertama
        if (attempt == 0 && isRetryable) {
          await Future.delayed(const Duration(seconds: 2));
          continue;
        }
        return _networkError(e);
      }
    }
    // Fallback — seharusnya tidak pernah tercapai
    return {'success': false, 'message': 'Login gagal setelah percobaan ulang.'};
  }

  // LOGOUT
  static Future<void> logout() async {
    try {
      final headers = await _authHeaders();
      await http
          .post(Uri.parse('${AppConfig.baseUrl}/api/logout'), headers: headers)
          .timeout(_timeout);
    } catch (_) {
      // Tetap hapus token lokal meski request gagal
    } finally {
      await deleteToken();
    }
  }

  // PROFIL
  static Future<Map<String, dynamic>> getProfil() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/profil'), headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // SCAN QR ABSEN (tanpa wajib GPS)
  static Future<Map<String, dynamic>> scanQrAbsen({
    required String qrToken,
    double? latitude,
    double? longitude,
    String? deviceInfo,
  }) async {
    try {
      final token = await getToken();
      final res = await http
          .post(
            Uri.parse('${AppConfig.baseUrl}/api/absensi/scan-qr'),
            headers: {
              'Content-Type': 'application/json',
              'Accept':       'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({
              'qr_token':    qrToken,
              if (latitude != null) 'latitude': latitude,
              if (longitude != null) 'longitude': longitude,
              'device_info': deviceInfo ?? (kIsWeb ? 'Flutter Web' : 'Flutter Mobile'),
            }),
          )
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // ABSENSI HARI INI
  static Future<Map<String, dynamic>> getAbsensiHariIni() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/absensi/hari-ini'), headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // RIWAYAT
  static Future<Map<String, dynamic>> getRiwayat({int? bulan, int? tahun}) async {
    try {
      final headers = await _authHeaders();
      final uri = Uri.parse('${AppConfig.baseUrl}/api/absensi/riwayat').replace(
        queryParameters: {
          if (bulan != null) 'bulan': bulan.toString(),
          if (tahun != null) 'tahun': tahun.toString(),
        },
      );
      final res = await http.get(uri, headers: headers).timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // JADWAL (milik sendiri + jadwal satu satker pada key 'data_wilayah')
  static Future<Map<String, dynamic>> getJadwal() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/jadwal'), headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // JADWAL SATU SATKER — semua petugas di wilayah yang sama
  static Future<Map<String, dynamic>> getJadwalWilayah() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/jadwal/wilayah'),
              headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // ── CHECKLIST HARIAN ────────────────────────────────────────────────

  // Ambil pertanyaan checklist + jawaban tersimpan hari ini
  static Future<Map<String, dynamic>> getChecklist() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/checklist'), headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // Simpan checklist. action: 'draft' atau 'submit'
  static Future<Map<String, dynamic>> simpanChecklist({
    required Map<String, bool> items,
    String? catatan,
    required String action,
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .post(
            Uri.parse('${AppConfig.baseUrl}/api/checklist'),
            headers: headers,
            body: jsonEncode({
              'items':   items,
              'catatan': catatan ?? '',
              'action':  action,
            }),
          )
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // Riwayat checklist 7 hari terakhir
  static Future<Map<String, dynamic>> getChecklistRiwayat() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/checklist/riwayat'),
              headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // ── LAPORAN HARIAN ───────────────────────────────────────

  // Form laporan harian hari ini (pertanyaan + jawaban tersimpan)
  static Future<Map<String, dynamic>> getLaporan() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/laporan'), headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // Simpan laporan harian. action: 'draft' atau 'submit'
  static Future<Map<String, dynamic>> simpanLaporan({
    required Map<String, String> jawaban,
    required String action,
  }) async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .post(
            Uri.parse('${AppConfig.baseUrl}/api/laporan'),
            headers: headers,
            body: jsonEncode({
              'jawaban': jawaban,
              'action':  action,
            }),
          )
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // Riwayat laporan harian milik user
  static Future<Map<String, dynamic>> getLaporanRiwayat() async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/laporan/riwayat'),
              headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }

  // Detail satu laporan harian milik user
  static Future<Map<String, dynamic>> getLaporanDetail(int id) async {
    try {
      final headers = await _authHeaders();
      final res = await http
          .get(Uri.parse('${AppConfig.baseUrl}/api/laporan/$id'),
              headers: headers)
          .timeout(_timeout);
      return _handleResponse(res);
    } catch (e) {
      return _networkError(e);
    }
  }
}