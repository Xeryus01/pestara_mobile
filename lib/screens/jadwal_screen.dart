// lib/screens/jadwal_screen.dart
//
// Dua tab:
//   1. "Jadwal Saya"  -> jadwal piket milik user yang login
//   2. "Satu Satker"  -> SEMUA jadwal piket pada wilayah/satker yang sama,
//                        sehingga setiap user bisa melihat jadwal rekannya.

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../services/api_service.dart';
import '../config.dart';

class JadwalScreen extends StatefulWidget {
  const JadwalScreen({super.key});

  @override
  State<JadwalScreen> createState() => _JadwalScreenState();
}

class _JadwalScreenState extends State<JadwalScreen> {
  List<Map<String, dynamic>> _saya = [];
  List<Map<String, dynamic>> _satker = [];
  String _wilayah = '-';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getJadwal();
      if (res['success'] == true) {
        setState(() {
          _saya = List<Map<String, dynamic>>.from(res['data'] ?? []);
          _satker = List<Map<String, dynamic>>.from(res['data_wilayah'] ?? []);
          _wilayah = (res['wilayah'] ?? '-').toString();
        });
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Color _shiftColor(String? shift) {
    switch (shift) {
      case 'pagi':
        return const Color(0xFF2B6CB0);
      case 'siang':
        return const Color(0xFF2F855A);
      default:
        return Colors.grey;
    }
  }

  String _shiftText(String? shift) {
    switch (shift) {
      case 'pagi':
        return 'Pagi';
      case 'siang':
        return 'Siang';
      default:
        return shift ?? '-';
    }
  }

  String _tanggalText(String? raw) {
    if (raw == null || raw.isEmpty) return '-';
    try {
      final d = DateTime.parse(raw);
      return DateFormat('EEEE, d MMM yyyy', 'id_ID').format(d);
    } catch (_) {
      return raw;
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Jadwal Piket'),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loading ? null : _load,
            ),
          ],
          bottom: TabBar(
            labelColor: const Color(AppConfig.primaryColorHex),
            unselectedLabelColor: Colors.grey,
            indicatorColor: const Color(AppConfig.primaryColorHex),
            labelStyle: GoogleFonts.poppins(
                fontSize: 13, fontWeight: FontWeight.w600),
            tabs: const [
              Tab(text: 'Jadwal Saya'),
              Tab(text: 'Satu Satker'),
            ],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  _buildJadwalSaya(),
                  _buildJadwalSatker(),
                ],
              ),
      ),
    );
  }

  Widget _buildKosong(String pesan) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          pesan,
          textAlign: TextAlign.center,
          style: GoogleFonts.poppins(color: Colors.grey, fontSize: 13),
        ),
      ),
    );
  }

  Widget _buildJadwalSaya() {
    if (_saya.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            _buildKosong('Tidak ada jadwal dalam 7 hari ke depan'),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _saya.length,
        itemBuilder: (_, i) => _kartuJadwal(_saya[i], tampilkanNama: false),
      ),
    );
  }

  Widget _buildJadwalSatker() {
    if (_satker.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          children: [
            const SizedBox(height: 120),
            _buildKosong(
                'Belum ada jadwal piket satker dalam 7 hari ke depan'),
          ],
        ),
      );
    }

    // Kelompokkan berdasarkan tanggal
    final Map<String, List<Map<String, dynamic>>> grup = {};
    for (final j in _satker) {
      final tgl = (j['tanggal'] ?? '-').toString();
      grup.putIfAbsent(tgl, () => []).add(j);
    }
    final tanggalList = grup.keys.toList()..sort();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: const Color(AppConfig.primaryColorHex).withOpacity(0.07),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.apartment,
                    size: 18, color: Color(AppConfig.primaryColorHex)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Satker: $_wilayah',
                    style: GoogleFonts.poppins(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: const Color(AppConfig.primaryColorHex),
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final tgl in tanggalList) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Text(
                _tanggalText(tgl),
                style: GoogleFonts.poppins(
                    fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
            ...grup[tgl]!.map((j) => _kartuJadwal(j, tampilkanNama: true)),
            const SizedBox(height: 6),
          ],
        ],
      ),
    );
  }

  Widget _kartuJadwal(Map<String, dynamic> j, {required bool tampilkanNama}) {
    final shiftColor = _shiftColor(j['shift']?.toString());
    final saya = j['saya'] == true;
    final keterangan = j['keterangan']?.toString() ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(
          color: saya
              ? const Color(AppConfig.primaryColorHex).withOpacity(0.55)
              : shiftColor.withOpacity(0.3),
          width: saya ? 1.4 : 1,
        ),
      ),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: shiftColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            j['shift'] == 'pagi' ? Icons.wb_sunny : Icons.sunny,
            color: shiftColor,
            size: 20,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                tampilkanNama
                    ? (j['nama']?.toString() ?? '-')
                    : _tanggalText(j['tanggal']?.toString()),
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 13.5,
                ),
              ),
            ),
            if (saya && tampilkanNama)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(AppConfig.primaryColorHex),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Saya',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
        subtitle: Text(
          'Shift ${_shiftText(j['shift']?.toString())}'
          '${keterangan.isNotEmpty ? '\n$keterangan' : ''}',
          style: GoogleFonts.poppins(fontSize: 12),
        ),
      ),
    );
  }
}
