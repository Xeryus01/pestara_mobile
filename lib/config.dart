class AppConfig {
  
  // ── PENTING ──────────────────────────────────────────────────────────
  // Alamat server sistem PESTARA (produksi cPanel, subfolder /pestara).
  // Seluruh endpoint dipanggil sebagai `${baseUrl}/api/...`, sehingga URL
  // akhirnya menjadi https://digistat.web.bps.go.id/pestara/api/...
  //
  // CATATAN:
  // - JANGAN akhiri dengan garis miring '/' (nanti jadi '//api').
  // - Wajib https:// karena server memaksa HTTPS.
  // - Untuk pengujian lokal, ganti sementara ke http://<IP>:8000
  //   (mis. `php artisan serve`) atau http://<IP>:8080 (Laragon/Apache).
  // ─────────────────────────────────────────────────────────────────────
  static const String baseUrl = 'https://digistat.web.bps.go.id/pestara';

  static const String appName = 'Absensi PST Babel';

  
  static const int primaryColorHex = 0xFF1565C0;      // Biru BPS
  static const int primaryLightHex = 0xFF42A5F5;     // Biru muda
  static const int accentColorHex = 0xFF1E88E5;      // Biru aksen
  static const int warningColorHex = 0xFFF59E0B;     // Oranye
  static const int successColorHex = 0xFF10B981;     // Hijau
  static const int dangerColorHex = 0xFFEF4444;      // Merah
  
  
  static const int backgroundColorHex = 0xFFF8F9FA;   // Abu sangat terang
  static const int cardColorHex = 0xFFFFFFFF;         // Putih
  static const int textPrimaryHex = 0xFF1F2937;       // Abu gelap
  static const int textSecondaryHex = 0xFF6B7280;     // Abu sedang

  static const int timeoutSeconds = 30;
}