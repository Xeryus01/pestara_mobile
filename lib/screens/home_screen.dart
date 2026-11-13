// lib/screens/home_screen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config.dart';
import '../models/user_model.dart';
import '../models/absensi_model.dart';
import '../services/api_service.dart';
import 'absensi_screen.dart';
import 'riwayat_screen.dart';
import 'jadwal_screen.dart';
import 'checklist_screen.dart';
import 'laporan_screen.dart';
import 'profil_screen.dart';
import 'login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _storage = const FlutterSecureStorage();

  UserModel? _user;
  List<AbsensiModel> _absensiHariIni = [];
  Map<String, dynamic>? _jadwalHariIni;
  bool _loadingAbsensi = true;
  bool _loadingJadwal = true;

  @override
  void initState() {
    super.initState();
    initializeDateFormatting('id_ID', null);
    _loadUser();
    _loadData();
  }

  Future<void> _loadUser() async {
    final raw = await _storage.read(key: 'user_data');
    if (raw != null) {
      setState(() => _user = UserModel.fromJson(jsonDecode(raw)));
    }
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadAbsensiHariIni(),
      _loadJadwalHariIni(),
    ]);
  }

  Future<void> _loadAbsensiHariIni() async {
    setState(() => _loadingAbsensi = true);
    try {
      final res = await ApiService.getAbsensiHariIni();
      if (res['success'] == true) {
        final list = (res['data'] as List)
            .map((e) => AbsensiModel.fromJson(e))
            .toList();
        setState(() => _absensiHariIni = list);
      }
    } catch (_) {}
    setState(() => _loadingAbsensi = false);
  }

  Future<void> _loadJadwalHariIni() async {
    setState(() => _loadingJadwal = true);
    try {
      final res = await ApiService.getJadwal();
      if (res['success'] == true) {
        final today = DateTime.now().toIso8601String().split('T')[0];
        final jadwal = (res['data'] as List).firstWhere(
          (j) => j['tanggal'] == today,
          orElse: () => null,
        );
        setState(() => _jadwalHariIni = jadwal);
      }
    } catch (_) {}
    setState(() => _loadingJadwal = false);
  }

  String get _formattedDate {
    final now = DateTime.now();
    final formatter = DateFormat('EEEE, d MMMM yyyy', 'id_ID');
    return formatter.format(now);
  }

  Future<void> _logout() async {
    final konfirmasi = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Konfirmasi Keluar'),
        content: const Text('Apakah Anda yakin ingin keluar dari aplikasi?'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(AppConfig.dangerColorHex),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (konfirmasi == true) {
      await ApiService.logout();
      await _storage.delete(key: 'user_data');
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final primaryColor = Color(AppConfig.primaryColorHex);
    final textPrimary = Color(AppConfig.textPrimaryHex);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          AppConfig.appName,
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _loadData,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout, size: 20),
            onPressed: _logout,
            tooltip: 'Keluar',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadData,
        color: primaryColor,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header Selamat Datang
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.person_outline,
                        color: primaryColor,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Halo, ${_user?.name ?? 'Petugas'}!',
                            style: GoogleFonts.poppins(
                              color: textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_user?.wilayah != null)
                            Text(
                              _user!.wilayah!,
                              style: GoogleFonts.poppins(
                                color: Colors.grey[500],
                                fontSize: 11,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              // Kartu Jadwal Hari Ini
              _buildJadwalCard(),

              const SizedBox(height: 16),

              // Kartu Absensi
              _buildAbsensiCard(),

              const SizedBox(height: 16),

              // Menu
              Text(
                'MENU',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey[500],
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 12),
              _buildMenuGrid(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildJadwalCard() {
    final primaryColor = Color(AppConfig.primaryColorHex);
    final textPrimary = Color(AppConfig.textPrimaryHex);

    if (_loadingJadwal) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_jadwalHariIni == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey[200]!),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today, size: 20, color: Colors.grey[400]),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Tidak ada jadwal hari ini. Silakan hubungi koordinator.',
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600]),
              ),
            ),
          ],
        ),
      );
    }

    final shift = _jadwalHariIni!['shift'] ?? '-';
    String shiftText;
    Color shiftColor;

    switch (shift) {
      case 'pagi':
        shiftText = 'Shift Pagi';
        shiftColor = const Color(0xFF10B981);
        break;
      case 'siang':
        shiftText = 'Shift Siang';
        shiftColor = const Color(0xFF3B82F6);
        break;
      default:
        shiftText = 'Shift ${shift.toUpperCase()}';
        shiftColor = Colors.grey;
    }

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
          Text(
            'JADWAL HARI INI',
            style: GoogleFonts.poppins(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.grey[500],
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 3,
                height: 30,
                decoration: BoxDecoration(
                  color: shiftColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shiftText,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: textPrimary,
                      ),
                    ),
                    if (_jadwalHariIni!['keterangan'] != null &&
                        _jadwalHariIni!['keterangan'].toString().isNotEmpty)
                      Text(
                        _jadwalHariIni!['keterangan'],
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          color: Colors.grey[500],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAbsensiCard() {
    final primaryColor = Color(AppConfig.primaryColorHex);
    final textPrimary = Color(AppConfig.textPrimaryHex);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'STATUS ABSENSI',
                  style: GoogleFonts.poppins(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[500],
                    letterSpacing: 1,
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AbsensiScreen()),
                    );
                    if (result == true) {
                      _loadData();
                    }
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    minimumSize: Size.zero,
                  ),
                  child: Text(
                    'ABSEN',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          if (_loadingAbsensi)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_absensiHariIni.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(Icons.fingerprint, size: 44, color: Colors.grey[300]),
                  const SizedBox(height: 12),
                  Text(
                    'Belum ada absensi hari ini',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[500],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Silakan scan QR Code untuk absen',
                    style: GoogleFonts.poppins(
                      fontSize: 11,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            )
          else
            ..._absensiHariIni.map((a) => _AbsensiTile(absensi: a)),

          const SizedBox(height: 8),
        ],
      ),
    );
  }

  Widget _buildMenuGrid() {
    final menus = [
      _MenuData(
        icon: Icons.qr_code_scanner,
        label: 'ABSEN',
        color: const Color(AppConfig.primaryColorHex),
        onTap: () async {
          final result = await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AbsensiScreen()),
          );
          if (result == true) _loadData();
        },
      ),
      _MenuData(
        icon: Icons.checklist_rtl,
        label: 'CHECKLIST',
        color: const Color(AppConfig.warningColorHex),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ChecklistScreen()),
          );
          _loadData();
        },
      ),
      _MenuData(
        icon: Icons.assignment_outlined,
        label: 'LAPORAN',
        color: const Color(0xFFEC4899),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const LaporanScreen()),
          );
          _loadData();
        },
      ),
      _MenuData(
        icon: Icons.history,
        label: 'RIWAYAT',
        color: const Color(AppConfig.successColorHex),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const RiwayatScreen()),
        ),
      ),
      _MenuData(
        icon: Icons.calendar_month,
        label: 'JADWAL',
        color: const Color(AppConfig.accentColorHex),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const JadwalScreen()),
        ),
      ),
      _MenuData(
        icon: Icons.person,
        label: 'PROFIL',
        color: const Color(0xFF8B5CF6),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProfilScreen()),
        ),
      ),
    ];

    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: menus.map((m) => _MenuCard(data: m)).toList(),
    );
  }
}

class _AbsensiTile extends StatelessWidget {
  final AbsensiModel absensi;
  const _AbsensiTile({required this.absensi});

  @override
  Widget build(BuildContext context) {
    Color statusColor;
    String statusText;

    switch (absensi.statusKehadiran) {
      case 'tepat_waktu':
        statusColor = const Color(AppConfig.successColorHex);
        statusText = 'TEPAT WAKTU';
        break;
      case 'toleransi':
        statusColor = const Color(0xFF059669);
        statusText = 'TOLERANSI';
        break;
      case 'terlambat':
        statusColor = const Color(AppConfig.dangerColorHex);
        statusText = 'TERLAMBAT';
        break;
      case 'tidak_scan_keluar':
        statusColor = const Color(AppConfig.warningColorHex);
        statusText = 'BLM KELUAR';
        break;
      case 'alpha':
        statusColor = Colors.grey;
        statusText = 'ALPHA';
        break;
      default:
        // Jika statusKehadiran null tapi sudah scan masuk, tampilkan HADIR
        if (absensi.sudahMasuk) {
          statusColor = const Color(AppConfig.successColorHex);
          statusText = 'HADIR';
        } else {
          statusColor = Colors.grey;
          statusText = '-';
        }
    }

    return ListTile(
      dense: true,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: absensi.sudahMasuk
              ? const Color(AppConfig.successColorHex).withOpacity(0.1)
              : Colors.grey[100],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          absensi.sudahMasuk ? Icons.check : Icons.access_time,
          color: absensi.sudahMasuk
              ? const Color(AppConfig.successColorHex)
              : Colors.grey,
          size: 18,
        ),
      ),
      title: Text(
        'Shift ${absensi.labelSesi}',
        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      subtitle: Text(
        absensi.sudahMasuk
            ? 'Masuk: ${absensi.jamMasuk}  ${absensi.sudahKeluar ? '| Keluar: ${absensi.jamKeluar}' : ''}'
            : 'Belum absen',
        style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey[600]),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: statusColor.withOpacity(0.1),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: statusColor.withOpacity(0.3)),
        ),
        child: Text(
          statusText,
          style: GoogleFonts.poppins(
            color: statusColor,
            fontSize: 9,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _MenuData {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  _MenuData({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
}

class _MenuCard extends StatelessWidget {
  final _MenuData data;
  const _MenuCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: data.onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        decoration: BoxDecoration(
          color: data.color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: data.color.withOpacity(0.15)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(data.icon, color: data.color, size: 26),
            const SizedBox(height: 8),
            Text(
              data.label,
              style: GoogleFonts.poppins(
                color: data.color,
                fontWeight: FontWeight.w600,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}