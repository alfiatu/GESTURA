/// Konfigurasi global aplikasi Gestura.
///
/// Nilai di sini dipakai lintas layar agar branding dan status fitur
/// tidak tersebar sebagai string literal.
class AppConfig {
  const AppConfig._();

  static const appName = 'Gestura';
  static const tagline = 'Penerjemah Bahasa Isyarat Bisindo';
  static const version = '1.0.0';
  static const buildLabel = 'MVP';

  /// Aktif selama pengenalan abjad masih memakai model lokal di perangkat
  /// (nearest-neighbour) dan belum diganti model TFLite terlatih.
  /// Saat model asli dipasang, ubah menjadi `false` agar badge "Mode Demo"
  /// hilang dari layar kamera.
  static const demoMode = true;

  /// Akun admin bawaan untuk pengembangan.
  ///
  /// Hanya dibuat saat [demoMode] bernilai `true`, hanya hidup di memori, dan
  /// **wajib dihapus pada Langkah 4** ketika peran admin diambil dari Firestore
  /// setelah login Firebase. Kredensial ini tidak pernah dikirim ke jaringan.
  static const demoAdminEmail = 'admin@gestura.local';
  static const demoAdminPassword = 'gestura-admin';
  static const demoAdminName = 'Administrator Gestura';

  /// Deskripsi arsitektur deteksi isyarat ke teks (ditampilkan di Status Sistem).
  static const visionPipelineLabel =
      'MediaPipe Hand Landmarker · siap integrasi OpenCV open-source';

  static const developerLine = 'UIN Maulana Malik Ibrahim Malang';
}
