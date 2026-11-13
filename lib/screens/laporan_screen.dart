import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../config.dart';
import '../services/api_service.dart';

/// Halaman pengisian LAPORAN HARIAN dari aplikasi Android.
///
/// Sama seperti pada website (petugas/laporanharian/create):
///   - pertanyaan diambil dari template laporan yang aktif
///   - tipe 'teks'    -> isian bebas (multiline)
///   - tipe 'pilihan' -> dropdown sesuai opsi
///   - pertanyaan bertanda "Wajib" harus diisi sebelum dikirim
///   - bisa Simpan Draft dulu, lalu Kirim ke koordinator
///   - laporan yang sudah dikirim / disetujui tidak bisa diubah lagi
///   - laporan yang dikembalikan koordinator bisa diperbaiki & dikirim ulang
class LaporanScreen extends StatefulWidget {
  const LaporanScreen({super.key});

  @override
  State<LaporanScreen> createState() => _LaporanScreenState();
}

class _LaporanScreenState extends State<LaporanScreen> {
  bool _loading = true;
  bool _saving = false;

  List<Map<String, dynamic>> _items = [];
  final Map<String, TextEditingController> _teksC = {};
  final Map<String, String> _jawaban = {};

  bool _adaJadwal = false;
  bool _dapatDiubah = false;
  String _status = 'belum';
  String _statusLabel = 'Belum Diisi';
  String _hari = '';
  String _tanggal = '';
  String _sesi = '';
  String _pesanServer = '';
  String? _catatanKoordinator;

  List<Map<String, dynamic>> _riwayat = [];
  bool _loadingRiwayat = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in _teksC.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final res = await ApiService.getLaporan();

    if (!mounted) return;

    if (res['success'] == true) {
      final items = (res['items'] as List?) ?? [];

      _items = items.map((e) => Map<String, dynamic>.from(e as Map)).toList();

      _jawaban.clear();
      for (final it in _items) {
        final id = it['id'].toString();
        final isi = (it['jawaban'] ?? '').toString();
        _jawaban[id] = isi;

        if ((it['tipe'] ?? 'teks').toString() == 'teks') {
          final c = _teksC.putIfAbsent(id, () => TextEditingController());
          c.text = isi;
        }
      }

      setState(() {
        _adaJadwal = res['ada_jadwal'] == true;
        _dapatDiubah = res['dapat_diubah'] == true;
        _status = (res['status'] ?? 'belum').toString();
        _statusLabel = (res['status_label'] ?? '-').toString();
        _hari = (res['hari'] ?? '').toString();
        _tanggal = (res['tanggal'] ?? '').toString();
        _sesi = (res['sesi'] ?? '').toString();
        _pesanServer = (res['message'] ?? '').toString();
        _catatanKoordinator = res['catatan_koordinator']?.toString();
        _loading = false;
      });
    } else {
      setState(() {
        _loading = false;
        _pesanServer =
            (res['message'] ?? 'Gagal memuat laporan harian.').toString();
      });
    }
  }

  Future<void> _simpan(String action) async {
    // Sinkronkan isian teks terbaru
    for (final entry in _teksC.entries) {
      _jawaban[entry.key] = entry.value.text;
    }

    if (action == 'submit') {
      final kosong = _items
          .where((it) =>
              it['wajib'] == true &&
              (_jawaban[it['id'].toString()] ?? '').trim().isEmpty)
          .map((it) => (it['judul'] ?? '').toString())
          .toList();

      if (kosong.isNotEmpty) {
        _snack('Pertanyaan wajib belum diisi: ${kosong.join(", ")}',
            error: true);
        return;
      }

      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Kirim Laporan?',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          content: Text(
            'Laporan yang sudah dikirim tidak dapat diubah lagi kecuali dikembalikan oleh koordinator.',
            style: GoogleFonts.poppins(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('Batal', style: GoogleFonts.poppins()),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text('Kirim', style: GoogleFonts.poppins()),
            ),
          ],
        ),
      );

      if (ok != true) return;
    }

    setState(() => _saving = true);

    final res = await ApiService.simpanLaporan(
      jawaban: _jawaban,
      action: action,
    );

    if (!mounted) return;
    setState(() => _saving = false);

    if (res['success'] == true) {
      _snack((res['message'] ?? 'Laporan tersimpan.').toString());
      await _load();
      if (_loadingRiwayat == false && _riwayat.isNotEmpty) {
        await _loadRiwayat();
      }
    } else {
      _snack((res['message'] ?? 'Gagal menyimpan laporan.').toString(),
          error: true);
    }
  }

  Future<void> _loadRiwayat() async {
    setState(() => _loadingRiwayat = true);
    final res = await ApiService.getLaporanRiwayat();
    if (!mounted) return;

    setState(() {
      _loadingRiwayat = false;
      if (res['success'] == true) {
        _riwayat = ((res['data'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();
      }
    });
  }

  void _snack(String msg, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.poppins(fontSize: 13)),
        backgroundColor: error
            ? const Color(AppConfig.dangerColorHex)
            : const Color(AppConfig.successColorHex),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Color get _statusColor {
    switch (_status) {
      case 'approved':
        return const Color(AppConfig.successColorHex);
      case 'submitted':
        return const Color(AppConfig.primaryColorHex);
      case 'rejected':
        return const Color(AppConfig.dangerColorHex);
      case 'draft':
        return const Color(AppConfig.warningColorHex);
      default:
        return Colors.grey;
    }
  }

  // ── UI ────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(AppConfig.backgroundColorHex),
      appBar: AppBar(
        backgroundColor: const Color(AppConfig.primaryColorHex),
        foregroundColor: Colors.white,
        title: Text('Laporan Harian',
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildHeader(),
                  const SizedBox(height: 14),
                  if (!_adaJadwal)
                    _buildInfoBox(
                      icon: Icons.event_busy,
                      color: const Color(AppConfig.dangerColorHex),
                      text: _pesanServer.isEmpty
                          ? 'Anda tidak terjadwal bertugas hari ini.'
                          : _pesanServer,
                    )
                  else if (_items.isEmpty)
                    _buildInfoBox(
                      icon: Icons.info_outline,
                      color: const Color(AppConfig.warningColorHex),
                      text: _pesanServer.isEmpty
                          ? 'Belum ada pertanyaan laporan harian yang aktif.'
                          : _pesanServer,
                    )
                  else ...[
                    if (_catatanKoordinator != null &&
                        _catatanKoordinator!.trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: _buildInfoBox(
                          icon: Icons.comment_outlined,
                          color: const Color(AppConfig.dangerColorHex),
                          text: 'Catatan koordinator: $_catatanKoordinator',
                        ),
                      ),
                    ..._items.map(_buildPertanyaan),
                    const SizedBox(height: 6),
                    _buildTombol(),
                  ],
                  const SizedBox(height: 20),
                  _buildRiwayatSection(),
                  const SizedBox(height: 30),
                ],
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.assignment_outlined,
                  size: 20, color: const Color(AppConfig.primaryColorHex)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _hari.isEmpty ? _tanggal : '$_hari, $_tanggal',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(AppConfig.textPrimaryHex),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: _statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusLabel,
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: _statusColor,
                  ),
                ),
              ),
            ],
          ),
          if (_sesi.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Sesi: $_sesi',
              style: GoogleFonts.poppins(
                  fontSize: 11, color: const Color(AppConfig.textSecondaryHex)),
            ),
          ],
          if (_pesanServer.isNotEmpty && _adaJadwal && _items.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              _pesanServer,
              style: GoogleFonts.poppins(
                  fontSize: 11, color: const Color(AppConfig.textSecondaryHex)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInfoBox({
    required IconData icon,
    required Color color,
    required String text,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.poppins(fontSize: 12, color: color),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPertanyaan(Map<String, dynamic> item) {
    final id = item['id'].toString();
    final tipe = (item['tipe'] ?? 'teks').toString();
    final wajib = item['wajib'] == true;
    final deskripsi = (item['deskripsi'] ?? '').toString();
    final opsi = ((item['opsi'] as List?) ?? [])
        .map((e) => e.toString())
        .where((e) => e.trim().isNotEmpty)
        .toList();

    final nilai = _jawaban[id] ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  (item['judul'] ?? '').toString(),
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(AppConfig.textPrimaryHex),
                  ),
                ),
              ),
              if (wajib)
                Text(
                  'Wajib',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: const Color(AppConfig.dangerColorHex),
                  ),
                ),
            ],
          ),
          if (deskripsi.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              deskripsi,
              style: GoogleFonts.poppins(
                  fontSize: 11, color: const Color(AppConfig.textSecondaryHex)),
            ),
          ],
          const SizedBox(height: 10),
          if (tipe == 'pilihan' && opsi.isNotEmpty)
            DropdownButtonFormField<String>(
              value: opsi.contains(nilai) ? nilai : null,
              isExpanded: true,
              decoration: InputDecoration(
                hintText: '— Pilih jawaban —',
                hintStyle: GoogleFonts.poppins(fontSize: 12),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                enabled: _dapatDiubah,
                filled: !_dapatDiubah,
                fillColor: Colors.grey[100],
              ),
              items: opsi
                  .map((o) => DropdownMenuItem<String>(
                        value: o,
                        child: Text(o,
                            style: GoogleFonts.poppins(fontSize: 12)),
                      ))
                  .toList(),
              onChanged: _dapatDiubah
                  ? (val) => setState(() => _jawaban[id] = val ?? '')
                  : null,
            )
          else
            TextField(
              controller: _teksC.putIfAbsent(
                  id, () => TextEditingController(text: nilai)),
              enabled: _dapatDiubah,
              maxLines: 4,
              minLines: 2,
              style: GoogleFonts.poppins(fontSize: 12),
              decoration: InputDecoration(
                hintText: 'Tulis jawaban Anda...',
                hintStyle: GoogleFonts.poppins(fontSize: 12),
                contentPadding: const EdgeInsets.all(12),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8)),
                filled: !_dapatDiubah,
                fillColor: Colors.grey[100],
              ),
              onChanged: (val) => _jawaban[id] = val,
            ),
        ],
      ),
    );
  }

  Widget _buildTombol() {
    if (!_dapatDiubah) {
      return _buildInfoBox(
        icon: Icons.lock_outline,
        color: const Color(AppConfig.textSecondaryHex),
        text: _status == 'submitted'
            ? 'Laporan sudah dikirim dan menunggu verifikasi koordinator.'
            : 'Laporan ini sudah tidak dapat diubah.',
      );
    }

    return Column(
      children: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : () => _simpan('submit'),
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.send, size: 18),
            label: Text(
              _saving ? 'Menyimpan...' : 'Kirim ke Koordinator',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(AppConfig.primaryColorHex),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _saving ? null : () => _simpan('draft'),
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text('Simpan Draft',
                style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(AppConfig.primaryColorHex),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRiwayatSection() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Riwayat Laporan',
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: const Color(AppConfig.textPrimaryHex),
                  ),
                ),
              ),
              TextButton(
                onPressed: _loadingRiwayat ? null : _loadRiwayat,
                child: Text(
                  _riwayat.isEmpty ? 'Muat' : 'Muat ulang',
                  style: GoogleFonts.poppins(fontSize: 11),
                ),
              ),
            ],
          ),
          if (_loadingRiwayat)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_riwayat.isEmpty)
            Text(
              'Tekan "Muat" untuk melihat laporan yang pernah Anda kirim.',
              style: GoogleFonts.poppins(
                  fontSize: 11, color: const Color(AppConfig.textSecondaryHex)),
            )
          else
            ..._riwayat.map(_buildRiwayatItem),
        ],
      ),
    );
  }

  Widget _buildRiwayatItem(Map<String, dynamic> r) {
    final status = (r['status'] ?? '').toString();

    Color color;
    switch (status) {
      case 'approved':
        color = const Color(AppConfig.successColorHex);
        break;
      case 'submitted':
        color = const Color(AppConfig.primaryColorHex);
        break;
      case 'rejected':
        color = const Color(AppConfig.dangerColorHex);
        break;
      default:
        color = const Color(AppConfig.warningColorHex);
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(AppConfig.backgroundColorHex),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${r['hari'] ?? ''} ${r['tanggal_label'] ?? r['tanggal'] ?? ''}',
                  style: GoogleFonts.poppins(
                      fontSize: 12, fontWeight: FontWeight.w500),
                ),
                Text(
                  'Sesi ${r['sesi'] ?? '-'}',
                  style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: const Color(AppConfig.textSecondaryHex)),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              (r['status_label'] ?? status).toString(),
              style: GoogleFonts.poppins(
                  fontSize: 10, fontWeight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}
