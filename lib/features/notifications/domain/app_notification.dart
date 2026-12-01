/// Jenis notifikasi yang dipakai tabel `public.notifications`.
enum NotificationType {
  order,
  catalog,
  system,
  info;

  /// Kode teks yang disimpan pada kolom `type` di database.
  String get code => name;

  /// Label singkat untuk header kartu notifikasi.
  String get label => switch (this) {
    NotificationType.order => 'TRANSAKSI',
    NotificationType.catalog => 'PEMBARUAN ASET',
    NotificationType.system => 'SISTEM',
    NotificationType.info => 'INFORMASI',
  };

  /// Nama filter yang tampil pada chip.
  String get filterLabel => switch (this) {
    NotificationType.order => 'Transaksi',
    NotificationType.catalog => 'Pembaruan Aset',
    NotificationType.system => 'Sistem',
    NotificationType.info => 'Informasi',
  };

  static NotificationType parse(String? raw) {
    final value = (raw ?? '').toLowerCase().trim();
    return switch (value) {
      'order' => NotificationType.order,
      'catalog' => NotificationType.catalog,
      'system' => NotificationType.system,
      _ => NotificationType.info,
    };
  }
}

/// Representasi satu baris tabel `notifications`.
///
/// Nama sengaja `AppNotification` agar tidak bentrok dengan class [Notification]
/// bawaan Flutter.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.body,
    required this.read,
    required this.createdAt,
  });

  final String id;
  final String? userId;
  final NotificationType type;
  final String title;
  final String body;
  final bool read;
  final DateTime? createdAt;

  /// True bila notifikasi ditujukan untuk semua pembeli (user_id null).
  bool get isBroadcast => userId == null;

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: (map['id'] ?? '').toString(),
      userId: map['user_id']?.toString(),
      type: NotificationType.parse(map['type']?.toString()),
      title: (map['title'] ?? 'Notifikasi').toString(),
      body: (map['body'] ?? '').toString(),
      read: map['read'] == true,
      createdAt: DateTime.tryParse(map['created_at']?.toString() ?? ''),
    );
  }

  Map<String, dynamic> toInsertMap({required String userId}) {
    return {
      'user_id': userId,
      'type': type.code,
      'title': title,
      'body': body,
      'read': read,
    };
  }

  AppNotification copyWith({bool? read}) {
    return AppNotification(
      id: id,
      userId: userId,
      type: type,
      title: title,
      body: body,
      read: read ?? this.read,
      createdAt: createdAt,
    );
  }

  /// Label waktu relatif, mis. "15 mnt lalu" atau "3/12/2026".
  String get relativeTime {
    final date = createdAt;
    if (date == null) return 'Baru saja';
    final local = date.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 1) return 'Baru saja';
    if (diff.inMinutes < 60) return '${diff.inMinutes} mnt lalu';
    if (diff.inHours < 24) return '${diff.inHours} jam lalu';
    if (diff.inDays < 7) return '${diff.inDays} hari lalu';
    return '${local.day}/${local.month}/${local.year}';
  }
}
