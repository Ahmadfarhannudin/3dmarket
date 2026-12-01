/// Jenis akun yang tampil di direktori pengguna admin.
enum AdminUserKind { creator, buyer, applicant, admin, suspended }

/// Akun pengguna atau kreator pada panel admin.
///
/// Seluruh isi kelas ini dipetakan langsung dari tabel `profiles` (ditambah
/// agregasi `orders` dan `assets`) sehingga panel admin tidak lagi memakai
/// data contoh yang tidak ada di database.
class AdminUser {
  AdminUser({
    this.id,
    required this.name,
    required this.email,
    required this.avatarUrl,
    required this.kind,
    this.role = '',
    this.dbRole = 'buyer',
    this.assets = 0,
    this.revenue = '—',
    this.rating = 0,
    this.transactions = 0,
    this.joined = '',
    this.permission = '',
    this.lastActive = '',
    this.platform = '',
    this.sample = '',
    this.reason = '',
    this.blockedAt = '',
    this.studio = '',
    this.createdAt,
    this.orders = const [],
  });

  final String? id;
  final String name;
  final String email;
  final String avatarUrl;
  AdminUserKind kind;
  String role;

  /// Peran asli dari kolom `profiles.role` (buyer/admin/creator).
  String dbRole;
  int assets;
  String revenue;
  double rating;
  int transactions;
  String joined;
  String permission;
  String lastActive;
  String platform;
  String sample;
  String reason;
  String blockedAt;
  String studio;
  DateTime? createdAt;

  /// Pesanan mentah milik pengguna, sudah terurut dari yang terbaru.
  List<Map<String, dynamic>> orders;
}
