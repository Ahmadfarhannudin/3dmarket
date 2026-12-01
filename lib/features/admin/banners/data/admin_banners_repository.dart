import 'package:flutter/material.dart';
import 'package:_3dmarket/services/supabase_service.dart';

/// Banner promosi carousel pada beranda pembeli.
class AdminBanner {
  AdminBanner({
    this.id,
    required this.title,
    required this.target,
    required this.dateRange,
    this.imageUrl,
    this.active = true,
    this.scheduled = false,
    this.impressions = 0,
    this.clicks = 0,
    this.note = '',
  });

  String? id;
  String title;
  String target;
  String dateRange;
  String? imageUrl;
  bool active;
  bool scheduled;
  int impressions;
  int clicks;
  String note;

  /// Rasio klik terhadap tayangan dalam persen.
  double get ctr => impressions == 0 ? 0 : clicks / impressions * 100;

  /// Build from Supabase row.
  factory AdminBanner.fromMap(Map<String, dynamic> row) => AdminBanner(
        id: row['id']?.toString(),
        title: row['title']?.toString() ?? 'Banner',
        target: row['target']?.toString() ?? '/',
        dateRange: row['date_range']?.toString() ?? '',
        imageUrl: row['image_url']?.toString(),
        active: row['active'] != false,
        scheduled: row['scheduled'] == true,
        impressions: (row['impressions'] as num?)?.toInt() ?? 0,
        clicks: (row['clicks'] as num?)?.toInt() ?? 0,
        note: row['note']?.toString() ?? '',
      );
}

/// Daftar banner awal kosong; seluruh data diambil dari database Supabase.
final demoAdminBanners = <AdminBanner>[];

/// Penyimpanan bersama banner admin — singleton agar perubahan di panel admin
/// langsung tercermin di carousel beranda pembeli.
class AdminBanners extends ChangeNotifier {
  AdminBanners._() : _items = <AdminBanner>[];

  static final AdminBanners instance = AdminBanners._();

  final List<AdminBanner> _items;

  /// Hydrate from Supabase. Demo items remain if DB empty or offline.
  Future<void> load() async {
    try {
      final rows = await SupabaseService.instance.getBanners(activeOnly: false);
      _items
        ..clear()
        ..addAll(rows.map((row) => AdminBanner.fromMap(row)));
      notifyListeners();
    } catch (_) {
      // offline — keep demo data
    }
  }

  List<AdminBanner> get items => List<AdminBanner>.unmodifiable(_items);

  List<AdminBanner> get active =>
      _items.where((b) => b.active).toList(growable: false);

  int get activeCount => active.length;

  int get scheduledCount =>
      _items.where((b) => !b.active && b.scheduled).length;

  int get totalClicks => _items.fold(0, (sum, b) => sum + b.clicks);

  Future<void> insertAt(int index, AdminBanner banner) async {
    final i = index.clamp(0, _items.length);
    _items.insert(i, banner);
    notifyListeners();
    try {
      final res = await SupabaseService.instance.createBanner({
        'title': banner.title,
        'target': banner.target,
        'date_range': banner.dateRange,
        'image_url': banner.imageUrl ?? '',
        'active': banner.active,
        'scheduled': banner.scheduled,
        'impressions': banner.impressions,
        'clicks': banner.clicks,
        'note': banner.note,
        'sort_order': i,
      });
      final idx = _items.indexOf(banner);
      if (idx >= 0) {
        _items[idx] = AdminBanner.fromMap(res);
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> updateBanner(AdminBanner banner) async {
    notifyListeners();
    if (banner.id == null) return;
    try {
      await SupabaseService.instance.updateBanner(banner.id!, {
        'title': banner.title,
        'target': banner.target,
        'date_range': banner.dateRange,
        'image_url': banner.imageUrl ?? '',
        'active': banner.active,
        'scheduled': banner.scheduled,
        'note': banner.note,
      });
    } catch (_) {}
  }

  bool remove(AdminBanner banner) {
    final removed = _items.remove(banner);
    if (removed) {
      notifyListeners();
      if (banner.id != null) {
        SupabaseService.instance.deleteBanner(banner.id!).catchError((_) {});
      }
    }
    return removed;
  }

  void reorder(int oldIndex, int newIndex) {
    if (newIndex > oldIndex) newIndex -= 1;
    final item = _items.removeAt(oldIndex);
    _items.insert(newIndex, item);
    notifyListeners();
  }

  void notifyChanged() => notifyListeners();
}
