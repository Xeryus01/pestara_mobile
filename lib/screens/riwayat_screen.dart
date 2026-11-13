// lib/screens/riwayat_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/absensi_model.dart';
import '../services/api_service.dart';

class RiwayatScreen extends StatefulWidget {
  const RiwayatScreen({super.key});

  @override
  State<RiwayatScreen> createState() => _RiwayatScreenState();
}

class _RiwayatScreenState extends State<RiwayatScreen> {
  List<AbsensiModel> _data = [];
  bool _loading = true;
  int _bulan = DateTime.now().month;
  int _tahun = DateTime.now().year;

  final List<String> _namaBulan = [
    '', 'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await ApiService.getRiwayat(bulan: _bulan, tahun: _tahun);
      if (res['success'] == true) {
        setState(() {
          _data = (res['data'] as List).map((e) => AbsensiModel.fromJson(e)).toList();
        });
      }
    } catch (_) {}
    setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Absensi')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _bulan,
                    decoration: const InputDecoration(
                      labelText: 'Bulan',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: List.generate(12, (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text(_namaBulan[i + 1]),
                    )),
                    onChanged: (v) { if (v != null) setState(() => _bulan = v); },
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 90,
                  child: TextFormField(
                    initialValue: _tahun.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Tahun',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) {
                      final t = int.tryParse(v);
                      if (t != null && t > 2020) setState(() => _tahun = t);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _load,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    minimumSize: const Size(0, 44),
                  ),
                  child: const Text('Cari'),
                ),
              ],
            ),
          ),

          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _data.isEmpty
                    ? const Center(
                        child: Text('Tidak ada data absensi pada bulan ini',
                            style: TextStyle(color: Colors.grey)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        itemCount: _data.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final a = _data[i];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundColor: a.isAlpa
                                  ? Colors.red[100]
                                  : (a.sudahMasuk
                                      ? Colors.green[100]
                                      : Colors.grey[200]),
                              child: Icon(
                                a.isAlpa ? Icons.close : Icons.check,
                                color: a.isAlpa
                                    ? Colors.red
                                    : (a.sudahMasuk ? Colors.green : Colors.grey),
                                size: 18,
                              ),
                            ),
                            title: Text(
                              '${a.tanggal}  •  Sesi ${a.labelSesi}',
                              style: GoogleFonts.inter(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              a.isAlpa
                                  ? 'Tidak melakukan absensi'
                                  : '${a.jamMasuk != null ? 'Masuk: ${a.jamMasuk}' : 'Belum masuk'}'
                                    '${a.jamKeluar != null ? '  |  Keluar: ${a.jamKeluar}' : ''}',
                              style: GoogleFonts.inter(fontSize: 12),
                            ),
                            trailing: _StatusBadge(
                              statusKehadiran: a.statusKehadiran,
                              isAlpa: a.isAlpa,
                              sudahMasuk: a.sudahMasuk,
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String? statusKehadiran;
  final bool isAlpa;
  final bool sudahMasuk;

  const _StatusBadge({
    required this.statusKehadiran,
    required this.isAlpa,
    required this.sudahMasuk,
  });

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;

    // FIX: sebelumnya switch di bawah ini belum punya case untuk
    // 'tidak_scan_keluar' — akibatnya petugas yang lupa scan pulang
    // malah tampil badge hijau "Hadir" seperti biasa (jatuh ke default),
    // padahal seharusnya ditandai khusus warna kuning/oranye supaya
    // petugas sadar dan tidak mengulang kesalahan yang sama.
    // Ejaan 'alpha' (dengan h) juga ditambahkan untuk jaga-jaga, karena
    // endpoint /api/absensi/hari-ini mengirim ejaan itu (beda dengan
    // /api/absensi/riwayat yang memakai 'alpa').
    if (isAlpa || statusKehadiran == 'alpa' || statusKehadiran == 'alpha') {
      color = Colors.red;
      label = 'Alpa';
    } else {
      switch (statusKehadiran) {
        case 'tepat_waktu':
          color = Colors.green;
          label = 'Tepat Waktu';
          break;
        case 'toleransi':
          color = Colors.amber[800]!;
          label = 'Terlambat (Toleransi)';
          break;
        case 'terlambat':
          color = Colors.orange[800]!;
          label = 'Terlambat';
          break;
        case 'tidak_scan_keluar':
          color = Colors.orange[900]!;
          label = 'Lupa Scan Keluar';
          break;
        default:
          // Biasanya untuk baris jenis "keluar" yang tidak punya status_kehadiran
          color = sudahMasuk ? Colors.green : Colors.grey;
          label = sudahMasuk ? 'Hadir' : 'Belum Absen';
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(color: color, fontSize: 10, fontWeight: FontWeight.w600),
      ),
    );
  }
}