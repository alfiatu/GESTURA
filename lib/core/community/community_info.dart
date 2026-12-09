/// Kategori informasi komunitas Tuli di Beranda.
enum CommunityCategory {
  komunitas('Komunitas'),
  kegiatan('Kegiatan'),
  berita('Berita'),
  edukasi('Edukasi');

  const CommunityCategory(this.label);
  final String label;
}

/// Satu artikel berita, kegiatan, atau info komunitas Tuli.
class CommunityPost {
  const CommunityPost({
    required this.id,
    required this.title,
    required this.category,
    required this.region,
    required this.location,
    required this.dateLabel,
    required this.summary,
    required this.paragraphs,
    required this.contactHint,
  });

  final String id;
  final String title;
  final CommunityCategory category;
  final String region;
  final String location;
  final String dateLabel;
  final String summary;
  final List<String> paragraphs;
  final String contactHint;
}

/// Daftar wilayah komunitas Tuli terdekat.
const List<String> kCommunityRegions = [
  'Malang',
  'Surabaya',
  'Yogyakarta',
  'Jakarta',
  'Nasional',
];

/// Kurasi info & berita komunitas Tuli dengan tulisan ringkas dan jelas.
const List<CommunityPost> kCommunityPosts = [
  CommunityPost(
    id: 'malang_gerkatin',
    title: 'GERKATIN Malang Raya',
    category: CommunityCategory.komunitas,
    region: 'Malang',
    location: 'Kota Malang & Malang Raya',
    dateLabel: 'Komunitas',
    summary: 'Wadah advokasi, budaya Tuli, dan pengenalan BISINDO di Malang.',
    paragraphs: [
      'GERKATIN Malang Raya merupakan organisasi komunitas Tuli yang mendorong '
          'aksesibilitas dan pemasyarakatan BISINDO di Malang.',
      'Masyarakat dapat mengikuti forum terbuka atau kelas bahasa isyarat '
          'bersama penutur asli Tuli.',
    ],
    contactHint: 'Cek kanal resmi GERKATIN Malang untuk jadwal terbaru.',
  ),
  CommunityPost(
    id: 'malang_kopdar_bisindo',
    title: 'Kelas & Kopdar BISINDO Malang',
    category: CommunityCategory.kegiatan,
    region: 'Malang',
    location: 'Kota Malang',
    dateLabel: 'Rutin',
    summary: 'Sesi latihan sapaan dan percakapan dasar terbuka untuk pemula.',
    paragraphs: [
      'Komunitas inklusi dan mahasiswa di Malang rutin menggelar sesi obrolan '
          'santai untuk mempraktikkan abjad dan percakapan dasar.',
      'Peserta pemula didampingi langsung oleh teman Tuli dengan suasana santai.',
    ],
    contactHint: 'Terbuka untuk umum dan pemula.',
  ),
  CommunityPost(
    id: 'surabaya_gerkatin_jatim',
    title: 'GERKATIN Jawa Timur & Layanan JBI',
    category: CommunityCategory.komunitas,
    region: 'Surabaya',
    location: 'Surabaya, Jawa Timur',
    dateLabel: 'Komunitas',
    summary: 'Pusat komunitas Tuli Jawa Timur, kelas BISINDO, dan layanan JBI.',
    paragraphs: [
      'GERKATIN Jawa Timur aktif berkolaborasi dengan instansi dan kampus di '
          'Surabaya untuk menghadirkan Juru Bahasa Isyarat (JBI).',
      'Kelas BISINDO berjenjang bersama pengajar Tuli dibuka berkala.',
    ],
    contactHint: 'Pantau kanal resmi GERKATIN Jatim / Pusbisindo Surabaya.',
  ),
  CommunityPost(
    id: 'surabaya_kafe_ramah_tuli',
    title: 'Kafe & Ruang Publik Ramah Tuli',
    category: CommunityCategory.berita,
    region: 'Surabaya',
    location: 'Surabaya',
    dateLabel: 'Berita',
    summary: 'Makin banyak ruang usaha di Surabaya yang melibatkan barista Tuli.',
    paragraphs: [
      'Ruang publik ramah Tuli membuka komunikasi dua arah yang setara antara '
          'pengunjung dan pekerja Tuli.',
      'Gunakan sapaan isyarat sederhana atau fitur Papan Teks saat memesan.',
    ],
    contactHint: 'Dukung ruang usaha inklusif di sekitarmu.',
  ),
  CommunityPost(
    id: 'yogya_pusbisindo',
    title: 'Komunitas & Kelas BISINDO Yogyakarta',
    category: CommunityCategory.komunitas,
    region: 'Yogyakarta',
    location: 'DI Yogyakarta',
    dateLabel: 'Komunitas',
    summary: 'Kelas bahasa isyarat dan kegiatan seni inklusif di Yogyakarta.',
    paragraphs: [
      'Pusbisindo Yogyakarta dan GERKATIN DIY aktif menyelenggarakan kelas '
          'BISINDO dasar hingga lanjutan serta acara seni inklusif.',
    ],
    contactHint: 'Ikuti pengumuman Pusbisindo Yogyakarta & GERKATIN DIY.',
  ),
  CommunityPost(
    id: 'jakarta_pusbisindo',
    title: 'Pusbisindo & GERKATIN Pusat',
    category: CommunityCategory.komunitas,
    region: 'Jakarta',
    location: 'DKI Jakarta',
    dateLabel: 'Komunitas',
    summary: 'Program belajar BISINDO daring dan luring bersama pengajar Tuli.',
    paragraphs: [
      'Pusbisindo di bawah naungan GERKATIN menyelenggarakan pengajaran '
          'BISINDO serta pelatihan Juru Bahasa Isyarat.',
      'Kelas daring juga terbuka bagi peserta dari luar Jakarta.',
    ],
    contactHint: 'Informasi pendaftaran tersedia di kanal resmi Pusbisindo.',
  ),
  CommunityPost(
    id: 'nasional_etika_tuli',
    title: 'Etika Berkomunikasi dengan Teman Tuli',
    category: CommunityCategory.edukasi,
    region: 'Nasional',
    location: 'Indonesia',
    dateLabel: 'Panduan',
    summary: 'Tiga langkah dasar agar percakapan terasa nyaman dan setara.',
    paragraphs: [
      '1. Tarik perhatian dengan sopan (lambaikan tangan atau tepuk bahu lembut).',
      '2. Jaga kontak mata dan pastikan wajah terlihat jelas.',
      '3. Gunakan gerak tubuh wajar atau Papan Teks jika diperlukan.',
    ],
    contactHint: 'Gunakan Papan Teks di Beranda untuk komunikasi tatap muka.',
  ),
  CommunityPost(
    id: 'nasional_bisindo_sibi',
    title: 'Mengenal Bahasa Isyarat BISINDO',
    category: CommunityCategory.berita,
    region: 'Nasional',
    location: 'Indonesia',
    dateLabel: 'Wawasan',
    summary: 'Bahasa alami komunitas Tuli Indonesia yang kaya variasi daerah.',
    paragraphs: [
      'BISINDO berkembang alami di komunitas Tuli Indonesia sehingga tiap '
          'daerah bisa memiliki variasi kosakata.',
      'Gestura membantu belajar kosakata dasar sebelum berlatih langsung bersama '
          'komunitas Tuli setempat.',
    ],
    contactHint: 'Aktifkan lokasi HP untuk info komunitas terdekat.',
  ),
];

List<CommunityPost> communityPostsForRegion(String region) {
  final local = kCommunityPosts
      .where((p) => p.region.toLowerCase() == region.toLowerCase())
      .toList();
  if (region.toLowerCase() == 'nasional') {
    return List.unmodifiable(local);
  }
  final national = kCommunityPosts
      .where((p) => p.region.toLowerCase() == 'nasional')
      .toList();
  return List.unmodifiable([...local, ...national]);
}
