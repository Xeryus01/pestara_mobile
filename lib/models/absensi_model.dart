// lib/models/absensi_model.dart

class AbsensiModel {
  final int? id;
  final String tanggal;
  final String sesi;
  final String status;
  final String? jamMasuk;
  final String? jamKeluar;
  final String verifiedStatus;
  final String? statusKehadiran;
  final int? keterlambatanMenit;
  final bool isAlpa;

  AbsensiModel({
    this.id,
    required this.tanggal,
    required this.sesi,
    required this.status,
    this.jamMasuk,
    this.jamKeluar,
    required this.verifiedStatus,
    this.statusKehadiran,
    this.keterlambatanMenit,
    this.isAlpa = false,
  });

  factory AbsensiModel.fromJson(Map<String, dynamic> json) {
    return AbsensiModel(
      id:                 json['id'],
      tanggal:            json['tanggal'] ?? '',
      sesi:               json['sesi'] ?? '',
      status:             json['status'] ?? '',
      jamMasuk:           json['jam_masuk'],
      jamKeluar:          json['jam_keluar'],
      verifiedStatus:     json['verified_status'] ?? 'pending',
      statusKehadiran:    json['status_kehadiran'],
      keterlambatanMenit: json['keterlambatan_menit'],
      isAlpa:             json['is_alpa'] ?? false,
    );
  }

  bool get sudahMasuk  => jamMasuk != null;
  bool get sudahKeluar => jamKeluar != null;

  String get labelSesi {
    switch (sesi) {
      case 'pagi':  return 'Pagi';
      case 'siang': return 'Siang';
      default:      return sesi;
    }
  }

  // Status kehadiran utama yang ditampilkan ke user.
  // Nilai dari backend ada 2 sumber:
  //  - dari /api/absensi/hari-ini  → nilai ASLI kolom database:
  //      'tepat_waktu' | 'toleransi' | 'terlambat' | 'tidak_scan_keluar' | 'alpha'
  //  - dari /api/absensi/riwayat   → sebagian dihitung ulang oleh Laravel
  //      secara real-time, memakai ejaan 'alpa' (tanpa huruf h) khusus
  //      untuk status ini saja.
  // FIX: sebelumnya cuma menangani 'alpa', dan belum ada case untuk
  // 'tidak_scan_keluar' sama sekali — sekarang keduanya ditangani supaya
  // labelnya tetap benar dari sumber manapun nilainya datang.
  String get labelKehadiran {
    switch (statusKehadiran) {
      case 'tepat_waktu':      return 'Tepat Waktu';
      case 'toleransi':        return 'Terlambat (Toleransi)';
      case 'terlambat':        return 'Terlambat';
      case 'tidak_scan_keluar': return 'Lupa Scan Keluar';
      case 'alpa':
      case 'alpha':            return 'Alpa';
      default:                 return sudahMasuk ? 'Hadir' : 'Belum Absen';
    }
  }

  /// @deprecated Sudah tidak ditampilkan di UI riwayat — absensi otomatis approved
  /// begitu user scan QR, jadi badge approval tidak relevan lagi. Dipertahankan
  /// di model untuk kompatibilitas jika dibutuhkan kembali.
  String get labelVerified {
    switch (verifiedStatus) {
      case 'approved': return 'Disetujui';
      case 'rejected': return 'Ditolak';
      default:         return 'Menunggu';
    }
  }
}