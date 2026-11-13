// lib/screens/absensi_screen.dart

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import '../services/api_service.dart';
import '../config.dart';
import 'checklist_screen.dart';
import 'laporan_screen.dart';

class AbsensiScreen extends StatefulWidget {
  const AbsensiScreen({super.key});

  @override
  State<AbsensiScreen> createState() => _AbsensiScreenState();
}

class _AbsensiScreenState extends State<AbsensiScreen> {
  bool _scanning = false;
  bool _loading = false;
  String? _lastError;

  // Data dari server
  Map<String, dynamic>? _jadwalHariIni;
  Map<String, dynamic>? _absensiHariIni; // response lengkap hari ini
  List<String> _qrAktif = []; // misal: ['masuk_pagi', 'masuk_siang']
  bool _isFullDay = false; // deteksi wilayah 1-shift
  bool _loadingData = true;
  bool _checklistStatusAvailable = false;
  bool _checklistSubmitted = false;
  String? _checklistStatusMessage;
  bool _laporanStatusAvailable = false;
  bool _laporanSubmitted = false;
  String? _laporanStatusMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loadingData = true);
    try {
      final responses = await Future.wait([
        ApiService.getJadwal(),
        ApiService.getAbsensiHariIni(),
        ApiService.getChecklist(),
        ApiService.getLaporan(),
      ]);
      final jadwalRes = responses[0];
      if (jadwalRes['success'] == true) {
        final today = DateTime.now().toIso8601String().split('T')[0];
        final jadwal = (jadwalRes['data'] as List).firstWhere(
          (j) => j['tanggal'] == today,
          orElse: () => null,
        );
        _jadwalHariIni = jadwal;
      } else {
        _jadwalHariIni = null;
      }

      final absenRes = responses[1];
      if (absenRes['success'] == true) {
        _absensiHariIni = absenRes;
        // qr_aktif: list jenis scan yang QR-nya sedang aktif saat ini
        _qrAktif = List<String>.from(absenRes['qr_aktif'] ?? []);
        _isFullDay = absenRes['tipe_wilayah'] == '1_shift';
      } else {
        _absensiHariIni = null;
        _qrAktif = [];
      }

      final checklistRes = responses[2];
      final checklistStatus =
          (checklistRes['status'] ?? '').toString().toLowerCase();
      final laporanRes = responses[3];
      final laporanStatus =
          (laporanRes['status'] ?? '').toString().toLowerCase();

      if (mounted) {
        setState(() {
          _checklistStatusAvailable = checklistRes['success'] == true;
          _checklistSubmitted = const ['submit', 'submitted', 'verified']
              .contains(checklistStatus);
          _checklistStatusMessage = checklistRes['message']?.toString();
          _laporanStatusAvailable = laporanRes['success'] == true;
          _laporanSubmitted =
              const ['submitted', 'approved'].contains(laporanStatus);
          _laporanStatusMessage = laporanRes['message']?.toString();
        });
      }
    } catch (e) {
      debugPrint('Error loading data: $e');
      if (mounted) {
        setState(() {
          _checklistStatusAvailable = false;
          _laporanStatusAvailable = false;
        });
      }
    } finally {
      if (mounted) setState(() => _loadingData = false);
    }
  }

  bool _hasJadwalHariIni() => _jadwalHariIni != null;

  String get _sesiHariIni => _jadwalHariIni?['shift'] ?? '';

  // Cek apakah jenis scan tertentu sudah dilakukan
  bool _sudahScan(String jenisScan) {
    if (_absensiHariIni == null) return false;
    final data = _absensiHariIni!['data'] as List? ?? [];

    // Cari record dengan jenis_scan yang tepat
    final absen = data.firstWhere((a) => a['jenis_scan'] == jenisScan,
        orElse: () => null);
    if (absen == null) return false;

    // Jika ada recordnya, pastikan jam-nya tidak null
    if (jenisScan.startsWith('masuk_')) return absen['jam_masuk'] != null;
    if (jenisScan.startsWith('keluar_')) return absen['jam_keluar'] != null;
    return false;
  }

  // Tentukan scan berikutnya yang bisa dilakukan berdasarkan shift & status
  String? get _scanBerikutnya {
    if (_sesiHariIni.isEmpty) return null;

    if (_isFullDay) {
      // Wilayah 1 shift: masuk pagi -> keluar sore (siang)
      if (!_sudahScan('masuk_pagi')) return 'masuk_pagi';
      if (!_sudahScan('keluar_siang')) return 'keluar_siang';
      return null; // selesai
    }

    if (_sesiHariIni == 'pagi') {
      if (!_sudahScan('masuk_pagi')) return 'masuk_pagi';
      if (!_sudahScan('keluar_pagi')) return 'keluar_pagi';
      return null; // selesai
    }

    if (_sesiHariIni == 'siang') {
      if (!_sudahScan('masuk_siang')) return 'masuk_siang';
      if (!_sudahScan('keluar_siang')) return 'keluar_siang';
      return null; // selesai
    }

    return null;
  }

  // Apakah QR untuk scan berikutnya sedang aktif
  bool get _qrScanBerikutnyaAktif {
    final next = _scanBerikutnya;
    if (next == null) return false;
    return _qrAktif.contains(next);
  }

  String? get _prasyaratBelum {
    final next = _scanBerikutnya;
    if (next == null) return null;

    if (next.startsWith('masuk_')) {
      if (!_checklistStatusAvailable) {
        final detail = _checklistStatusMessage;
        return detail == null || detail.isEmpty
            ? 'Status Checklist SOP Piket belum dapat diperiksa. '
                'Pastikan koneksi tersedia lalu muat ulang.'
            : 'Status Checklist SOP Piket belum dapat diperiksa: $detail';
      }
      if (!_checklistSubmitted) {
        return 'Checklist SOP Piket harian wajib disubmit sebelum presensi masuk.';
      }
    } else if (next.startsWith('keluar_')) {
      if (!_laporanStatusAvailable) {
        final detail = _laporanStatusMessage;
        return detail == null || detail.isEmpty
            ? 'Status laporan harian belum dapat diperiksa. '
                'Pastikan koneksi tersedia lalu muat ulang.'
            : 'Status laporan harian belum dapat diperiksa: $detail';
      }
      if (!_laporanSubmitted) {
        return 'Laporan harian wajib disubmit sebelum presensi keluar.';
      }
    }

    return null;
  }

  Future<String?> _verifikasiPrasyarat(String jenisScan) async {
    try {
      if (jenisScan.startsWith('masuk_')) {
        final res = await ApiService.getChecklist();
        final status = (res['status'] ?? '').toString().toLowerCase();
        final submitted = res['success'] == true &&
            const ['submit', 'submitted', 'verified'].contains(status);
        if (mounted) {
          setState(() {
            _checklistStatusAvailable = res['success'] == true;
            _checklistSubmitted = submitted;
            _checklistStatusMessage = res['message']?.toString();
          });
        }
        if (submitted) return null;
        return res['success'] == true
            ? 'Checklist SOP Piket harian wajib disubmit sebelum presensi masuk.'
            : 'Status Checklist SOP Piket tidak dapat diperiksa. '
                '${res['message'] ?? 'Periksa koneksi lalu coba lagi.'}';
      }

      final res = await ApiService.getLaporan();
      final status = (res['status'] ?? '').toString().toLowerCase();
      final submitted = res['success'] == true &&
          const ['submitted', 'approved'].contains(status);
      if (mounted) {
        setState(() {
          _laporanStatusAvailable = res['success'] == true;
          _laporanSubmitted = submitted;
          _laporanStatusMessage = res['message']?.toString();
        });
      }
      if (submitted) return null;
      return res['success'] == true
          ? 'Laporan harian wajib disubmit sebelum presensi keluar.'
          : 'Status laporan harian tidak dapat diperiksa. '
              '${res['message'] ?? 'Periksa koneksi lalu coba lagi.'}';
    } catch (e) {
      return 'Gagal memeriksa prasyarat presensi: $e';
    }
  }

  Future<void> _bukaFormPrasyarat() async {
    final next = _scanBerikutnya;
    if (next == null) return;

    if (next.startsWith('masuk_')) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ChecklistScreen()),
      );
    } else if (next.startsWith('keluar_')) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LaporanScreen()),
      );
    }
    if (mounted) await _loadData();
  }

  String get _labelScanBerikutnya {
    switch (_scanBerikutnya) {
      case 'masuk_pagi':
        return 'Scan QR untuk MASUK PAGI';
      case 'keluar_pagi':
        return 'Scan QR untuk KELUAR PAGI';
      case 'masuk_siang':
        return 'Scan QR untuk MASUK SIANG';
      case 'keluar_siang':
        return _isFullDay
            ? 'Scan QR untuk KELUAR SORE'
            : 'Scan QR untuk KELUAR SIANG';
      default:
        return 'Absensi hari ini selesai';
    }
  }

  Future<Position?> _getLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        // Dibiarkan lolos tanpa lokasi (sesuai request GPS tidak wajib)
        return null;
      }
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy
              .low, // Tidak butuh akurasi tinggi karena GPS diabaikan
          timeLimit: Duration(seconds: 3), // Jangan nunggu lama
        ),
      );
    } catch (e) {
      return null;
    }
  }

  Future<void> _prosesQr(String qrToken) async {
    if (_loading) return;

    if (!_hasJadwalHariIni()) {
      _showDialog(
        title: 'Tidak Ada Jadwal',
        message: 'Anda tidak memiliki jadwal hari ini.\nHubungi koordinator.',
        isError: true,
      );
      return;
    }

    if (_scanBerikutnya == null) {
      _showDialog(
        title: 'Absen Selesai',
        message: 'Absensi shift $_sesiHariIni hari ini sudah lengkap.',
        isError: false,
      );
      return;
    }

    final jenisScan = _scanBerikutnya!;
    setState(() {
      _scanning = false;
      _loading = true;
      _lastError = null;
    });

    final prasyaratError = await _verifikasiPrasyarat(jenisScan);
    if (!mounted) return;
    if (prasyaratError != null) {
      setState(() => _loading = false);
      _showDialog(
        title: 'Syarat Presensi Belum Terpenuhi',
        message: prasyaratError,
        isError: true,
      );
      return;
    }

    // Ambil GPS (opsional, tidak akan memblokir jika gagal)
    final position = await _getLocation();

    try {
      final res = await ApiService.scanQrAbsen(
        qrToken: qrToken,
        latitude: position?.latitude,
        longitude: position?.longitude,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        _showMessage(res['message'] ?? 'Absen berhasil!');
        await _loadData();
        Future.delayed(const Duration(seconds: 1), () {
          if (mounted) Navigator.pop(context, true);
        });
      } else {
        _showDialog(
          title: 'Gagal Absen',
          message: res['message'] ?? 'Terjadi kesalahan. Silakan coba lagi.',
          isError: true,
        );
        setState(() => _lastError = res['message']);
        await _loadData(); // refresh status setelah gagal
      }
    } catch (e) {
      if (mounted) {
        _showDialog(
          title: 'Koneksi Gagal',
          message: 'Periksa jaringan Anda dan coba lagi.',
          isError: true,
        );
        setState(() => _lastError = e.toString());
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: const Color(AppConfig.successColorHex),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showDialog(
      {required String title, required String message, required bool isError}) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Row(
          children: [
            Icon(
              isError ? Icons.error_outline : Icons.check_circle_outline,
              color: isError
                  ? const Color(AppConfig.dangerColorHex)
                  : const Color(AppConfig.successColorHex),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(title, style: const TextStyle(fontSize: 16))),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _bukaScanner() => setState(() {
        _scanning = true;
        _lastError = null;
      });

  void _tutupScanner() => setState(() => _scanning = false);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Absensi QR Code')),
      body: _scanning ? _buildScanner() : _buildMain(),
    );
  }

  Widget _buildScanner() {
    return Stack(
      children: [
        MobileScanner(
          onDetect: (capture) {
            final barcode = capture.barcodes.firstOrNull;
            if (barcode?.rawValue != null && !_loading) {
              _prosesQr(barcode!.rawValue!);
            }
          },
        ),
        Center(
          child: Container(
            width: 280,
            height: 280,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2),
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
        Positioned(
          bottom: 60,
          left: 0,
          right: 0,
          child: Column(
            children: [
              const Text(
                'Arahkan kamera ke QR Code',
                style: TextStyle(color: Colors.white, fontSize: 14),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _tutupScanner,
                icon: const Icon(Icons.close),
                label: const Text('Batal'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
        if (_loading)
          Container(
            color: Colors.black54,
            child: const Center(child: CircularProgressIndicator()),
          ),
      ],
    );
  }

  Widget _buildMain() {
    if (_loadingData) {
      return const Center(child: CircularProgressIndicator());
    }

    final hasJadwal = _hasJadwalHariIni();
    final scanNext = _scanBerikutnya;
    final selesai = hasJadwal && scanNext == null;
    final qrAktif = _qrScanBerikutnyaAktif;
    final prasyaratBelum = _prasyaratBelum;
    final canScan =
        hasJadwal && scanNext != null && qrAktif && prasyaratBelum == null;

    Color statusColor;
    IconData statusIcon;
    String statusMessage;

    if (!hasJadwal) {
      statusColor = const Color(AppConfig.warningColorHex);
      statusIcon = Icons.warning_amber;
      statusMessage = 'Tidak memiliki jadwal hari ini';
    } else if (selesai) {
      statusColor = const Color(AppConfig.successColorHex);
      statusIcon = Icons.check_circle;
      statusMessage = 'Absensi shift $_sesiHariIni selesai ✓';
    } else if (prasyaratBelum != null) {
      statusColor = const Color(AppConfig.warningColorHex);
      statusIcon = Icons.assignment_late_outlined;
      statusMessage = prasyaratBelum;
    } else if (!qrAktif) {
      statusColor = Colors.grey;
      statusIcon = Icons.access_time;
      statusMessage = '${_labelScanBerikutnya}\n(QR belum aktif)';
    } else {
      statusColor = const Color(AppConfig.primaryColorHex);
      statusIcon = Icons.qr_code_scanner;
      statusMessage = _labelScanBerikutnya;
    }

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Waktu sekarang
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.access_time, size: 16, color: Colors.grey),
                const SizedBox(width: 8),
                Text(
                  'Waktu: ${DateFormat('HH:mm', 'id_ID').format(DateTime.now())} WIB',
                  style: GoogleFonts.poppins(
                      fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Status card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: statusColor.withOpacity(0.2)),
            ),
            child: Column(
              children: [
                Icon(statusIcon, size: 48, color: statusColor),
                const SizedBox(height: 12),
                Text(
                  statusMessage,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: statusColor,
                  ),
                ),
                if (hasJadwal) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Shift ${_sesiHariIni.toUpperCase()}',
                      style: GoogleFonts.poppins(
                          fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Progress absensi hari ini
          if (hasJadwal) _buildProgressAbsensi(),

          const SizedBox(height: 16),

          if (prasyaratBelum != null) ...[
            _buildPrasyaratCard(prasyaratBelum),
            const SizedBox(height: 16),
          ],

          // Tombol scan
          ElevatedButton.icon(
            onPressed: !canScan || _loading ? null : _bukaScanner,
            icon: _loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.qr_code_scanner),
            label: Text(
              _loading
                  ? 'Memproses...'
                  : canScan
                      ? 'SCAN QR CODE'
                      : selesai
                          ? 'ABSENSI SELESAI'
                          : prasyaratBelum != null
                              ? 'SELESAIKAN SYARAT PRESENSI'
                              : 'QR BELUM AKTIF',
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),

          const SizedBox(height: 12),

          // Tombol refresh
          OutlinedButton.icon(
            onPressed: _loadingData ? null : _loadData,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Refresh Status'),
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.grey[500]),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Scan QR Code yang ditampilkan koordinator sesuai urutan shift.',
                    style: GoogleFonts.poppins(
                        fontSize: 11, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrasyaratCard(String message) {
    final next = _scanBerikutnya;
    final masuk = next?.startsWith('masuk_') == true;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(AppConfig.warningColorHex).withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: const Color(AppConfig.warningColorHex).withOpacity(0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            message,
            style: GoogleFonts.poppins(fontSize: 12),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _bukaFormPrasyarat,
            icon: Icon(masuk ? Icons.checklist_rtl : Icons.assignment_outlined),
            label:
                Text(masuk ? 'Buka Checklist Harian' : 'Buka Laporan Harian'),
          ),
        ],
      ),
    );
  }

  Widget _buildProgressAbsensi() {
    List<String> steps;
    if (_isFullDay) {
      steps = ['masuk_pagi', 'keluar_siang'];
    } else {
      steps = _sesiHariIni == 'pagi'
          ? ['masuk_pagi', 'keluar_pagi']
          : ['masuk_siang', 'keluar_siang'];
    }

    final labels = {
      'masuk_pagi': 'Masuk Pagi',
      'keluar_pagi': 'Keluar Pagi',
      'masuk_siang': 'Masuk Siang',
      'keluar_siang': _isFullDay ? 'Keluar Sore' : 'Keluar Siang',
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Progress Absensi',
              style: GoogleFonts.poppins(
                  fontSize: 12, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Row(
            children: steps.map((step) {
              final done = _sudahScan(step);
              final isNext = _scanBerikutnya == step;
              final color = done
                  ? const Color(AppConfig.successColorHex)
                  : isNext
                      ? const Color(AppConfig.primaryColorHex)
                      : Colors.grey[300]!;
              return Expanded(
                child: Row(
                  children: [
                    Icon(
                      done
                          ? Icons.check_circle
                          : isNext
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                      color: color,
                      size: 18,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        labels[step] ?? step,
                        style: GoogleFonts.poppins(
                          fontSize: 10,
                          color: done
                              ? const Color(AppConfig.successColorHex)
                              : isNext
                                  ? const Color(AppConfig.primaryColorHex)
                                  : Colors.grey,
                          fontWeight:
                              isNext ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
