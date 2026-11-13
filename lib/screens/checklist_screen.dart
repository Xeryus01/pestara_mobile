// lib/screens/checklist_screen.dart
//
// Checklist Harian — pertanyaan diambil langsung dari server (template
// checklist yang sama dengan yang dipakai di website), sehingga isi
// pertanyaan otomatis mengikuti pengaturan admin/koordinator.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config.dart';
import '../services/api_service.dart';

class ChecklistScreen extends StatefulWidget {
  const ChecklistScreen({super.key});

  @override
  State<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends State<ChecklistScreen> {
  bool _loading = true;
  bool _saving = false;

  List<Map<String, dynamic>> _items = [];
  final Map<String, bool> _jawaban = {};
  final TextEditingController _catatanC = TextEditingController();

  bool _adaJadwal = false;
  bool _dapatDiubah = false;
  String _status = 'belum';
  String _hari = '';
  String? _sesi;
  String? _pesanServer;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _catatanC.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getChecklist();
      if (res['success'] == true) {
        final items = List<Map<String, dynamic>>.from(res['items'] ?? []);
        _jawaban.clear();
        for (final it in items) {
          _jawaban[it['id'].toString()] = it['checked'] == true;
        }
        _catatanC.text = (res['catatan'] ?? '').toString();
        setState(() {
          _items = items;
          _adaJadwal = res['ada_jadwal'] == true;
          _dapatDiubah = res['dapat_diubah'] == true;
          _status = (res['status'] ?? 'belum').toString();
          _hari = (res['hari'] ?? '').toString();
          _sesi = res['sesi']?.toString();
          _pesanServer = res['message']?.toString();
        });
      } else {
        setState(() => _pesanServer = res['message']?.toString());
      }
    } catch (_) {
      _pesanServer = 'Gagal memuat checklist.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _simpan(String action) async {
    if (action == 'submit') {
      final belum = _jawaban.values.where((v) => !v).length;
      if (belum > 0) {
        final lanjut = await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Masih ada item belum dicentang'),
            content: Text(
              '$belum item belum dicentang. Tetap submit checklist ke koordinator?',
              style: GoogleFonts.poppins(fontSize: 13),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Tetap Submit'),
              ),
            ],
          ),
        );
        if (lanjut != true) return;
      }
    }

    setState(() => _saving = true);
    final res = await ApiService.simpanChecklist(
      items: _jawaban,
      catatan: _catatanC.text,
      action: action,
    );
    if (!mounted) return;
    setState(() => _saving = false);

    final ok = res['success'] == true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res['message']?.toString() ??
            (ok ? 'Tersimpan.' : 'Gagal menyimpan.')),
        backgroundColor: ok
            ? const Color(AppConfig.successColorHex)
            : const Color(AppConfig.dangerColorHex),
      ),
    );

    if (ok) _load();
  }

  Color get _statusColor {
    switch (_status) {
      case 'verified':
        return const Color(AppConfig.successColorHex);
      case 'submit':
        return const Color(AppConfig.primaryColorHex);
      case 'draft':
        return const Color(AppConfig.warningColorHex);
      default:
        return Colors.grey;
    }
  }

  String get _statusText {
    switch (_status) {
      case 'verified':
        return 'Terverifikasi';
      case 'submit':
        return 'Sudah Disubmit';
      case 'draft':
        return 'Draft';
      default:
        return 'Belum Diisi';
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalCentang = _jawaban.values.where((v) => v).length;
    final total = _items.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checklist Harian'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_adaJadwal
              ? _buildTanpaJadwal()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      _buildHeader(totalCentang, total),
                      const SizedBox(height: 16),
                      if (total == 0)
                        _buildKosong()
                      else
                        ..._items.map(_buildItem),
                      const SizedBox(height: 16),
                      _buildCatatan(),
                      const SizedBox(height: 20),
                      _buildTombol(),
                      const SizedBox(height: 32),
                    ],
                  ),
                ),
    );
  }

  Widget _buildTanpaJadwal() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Tidak Ada Jadwal Piket',
              style: GoogleFonts.poppins(
                  fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              _pesanServer ??
                  'Checklist harian hanya dapat diisi pada hari Anda bertugas.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600]),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Muat Ulang'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKosong() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(Icons.checklist_rtl, size: 40, color: Colors.grey[400]),
          const SizedBox(height: 10),
          Text(
            'Belum ada pertanyaan checklist untuk satker Anda.',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(int centang, int total) {
    final persen = total == 0 ? 0.0 : centang / total;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _hari.isEmpty ? 'Hari Ini' : _hari,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (_sesi != null)
                      Text(
                        'Shift ${_sesi![0].toUpperCase()}${_sesi!.substring(1)}',
                        style: GoogleFonts.poppins(
                            fontSize: 12, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _statusText,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: persen,
              minHeight: 8,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(
                const Color(AppConfig.successColorHex),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '$centang dari $total item selesai',
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(Map<String, dynamic> item) {
    final id = item['id'].toString();
    final checked = _jawaban[id] ?? false;
    final link = item['link']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: checked
              ? const Color(AppConfig.successColorHex).withOpacity(0.4)
              : Colors.grey.withOpacity(0.2),
        ),
      ),
      child: CheckboxListTile(
        value: checked,
        onChanged: _dapatDiubah
            ? (v) => setState(() => _jawaban[id] = v ?? false)
            : null,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: const Color(AppConfig.successColorHex),
        title: Text(
          item['label']?.toString() ?? '-',
          style: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            decoration: checked ? TextDecoration.lineThrough : null,
            color: checked ? Colors.grey[600] : null,
          ),
        ),
        subtitle: (link != null && link.isNotEmpty)
            ? Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  link,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 11,
                    color: const Color(AppConfig.primaryColorHex),
                  ),
                ),
              )
            : null,
      ),
    );
  }

  Widget _buildCatatan() {
    return TextField(
      controller: _catatanC,
      enabled: _dapatDiubah,
      maxLines: 4,
      style: GoogleFonts.poppins(fontSize: 13),
      decoration: const InputDecoration(
        labelText: 'Catatan (opsional)',
        hintText: 'Tulis kendala atau catatan tugas hari ini...',
        alignLabelWithHint: true,
      ),
    );
  }

  Widget _buildTombol() {
    if (!_dapatDiubah) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _statusColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.lock_outline, size: 18, color: _statusColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _status == 'verified'
                    ? 'Checklist sudah diverifikasi koordinator dan tidak bisa diubah.'
                    : 'Checklist tidak dapat diubah saat ini.',
                style: GoogleFonts.poppins(fontSize: 12, color: _statusColor),
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        ElevatedButton.icon(
          onPressed: _saving ? null : () => _simpan('submit'),
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.send, size: 18),
          label: Text(_saving ? 'Menyimpan...' : 'Submit ke Koordinator'),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _saving ? null : () => _simpan('draft'),
          icon: const Icon(Icons.save_outlined, size: 18),
          label: const Text('Simpan Draft'),
        ),
      ],
    );
  }
}
