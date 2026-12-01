import 'package:flutter/material.dart';
import 'package:_3dmarket/services/supabase_service.dart';

/// Satu simpul kategori pada taksonomi katalog admin.
class AdminCategory {
  AdminCategory({
    this.id,
    required this.name,
    required this.slug,
    required this.icon,
    required this.modelCount,
    required this.tags,
    this.active = true,
  });

  String? id;
  String name;
  String slug;
  IconData icon;
  int modelCount;
  List<String> tags;
  bool active;

  /// Kategori nonaktif disembunyikan dari beranda pembeli.
  bool get draft => !active;

  /// Build from Supabase row.
  factory AdminCategory.fromMap(Map<String, dynamic> row) => AdminCategory(
        id: row['id']?.toString(),
        name: row['name']?.toString() ?? 'Kategori',
        slug: row['slug']?.toString() ?? '',
        icon: Icons.category_outlined,
        modelCount: (row['model_count'] as num?)?.toInt() ?? 0,
        tags: List<String>.from(row['tags'] ?? const []),
        active: row['active'] != false,
      );
}

/// Data awal kategori (selaras dengan layar Stitch).
final demoAdminCategories = <AdminCategory>[
  AdminCategory(
    name: 'Karakter & Rigging',
    slug: '/kategori/karakter-rig',
    icon: Icons.accessibility_new,
    modelCount: 842,
    tags: ['#humanoid', '#rigged', '#facial-rig', '#game-ready'],
  ),
  AdminCategory(
    name: 'Sci-Fi & Cyberpunk',
    slug: '/kategori/scifi-cyber',
    icon: Icons.smart_toy_outlined,
    modelCount: 620,
    tags: ['#hard-surface', '#neon', '#mecha'],
  ),
  AdminCategory(
    name: 'Arsitektur & Interior',
    slug: '/kategori/archviz',
    icon: Icons.apartment_outlined,
    modelCount: 915,
    tags: ['#archviz', '#interior', '#pbr'],
  ),
  AdminCategory(
    name: 'Senjata & Properti Game',
    slug: '/kategori/props-weapons',
    icon: Icons.sports_martial_arts,
    modelCount: 530,
    tags: ['#weapon', '#prop', '#lowpoly'],
  ),
  AdminCategory(
    name: 'Kendaraan & Transportasi',
    slug: '/kategori/vehicles',
    icon: Icons.directions_car_outlined,
    modelCount: 380,
    tags: ['#vehicle', '#hard-surface'],
  ),
  AdminCategory(
    name: 'Shader, Material & Nodes',
    slug: '/kategori/shaders',
    icon: Icons.blur_on,
    modelCount: 410,
    tags: ['#shader', '#procedural', '#nodes'],
  ),
  AdminCategory(
    name: 'Eksperimental & Low-Poly',
    slug: '/kategori/lowpoly',
    icon: Icons.category_outlined,
    modelCount: 145,
    tags: ['#lowpoly', '#stylized'],
    active: false,
  ),
];

/// Penyimpanan bersama kategori admin — singleton agar semua layar admin
/// dan pembeli melihat data yang sama secara real-time.
class AdminCategories extends ChangeNotifier {
  AdminCategories._() : _items = <AdminCategory>[];

  static final AdminCategories instance = AdminCategories._();

  final List<AdminCategory> _items;

  /// Hydrate from Supabase. Demo items remain if DB empty or offline.
  Future<void> load() async {
    try {
      final rows = await SupabaseService.instance.getCategories(activeOnly: false);
      _items
        ..clear()
        ..addAll(rows.map((row) => AdminCategory.fromMap(row)));
      notifyListeners();
    } catch (_) {
      // offline — keep demo data
    }
  }

  List<AdminCategory> get items => List<AdminCategory>.unmodifiable(_items);

  List<AdminCategory> get active =>
      _items.where((c) => c.active).toList(growable: false);

  int get activeCount => active.length;

  void add(AdminCategory category) {
    _items.add(category);
    notifyListeners();
  }

  /// Simpan kategori baru ke database lalu tampilkan di memori.
  /// Mengembalikan `true` bila berhasil tersimpan ke Supabase.
  Future<bool> create(AdminCategory category) async {
    var persisted = false;
    try {
      final row = await SupabaseService.instance.createCategory({
        'name': category.name,
        'slug': category.slug,
        'tags': category.tags,
        'active': category.active,
        'model_count': category.modelCount,
      });
      category.id = row['id']?.toString();
      persisted = category.id != null;
    } catch (_) {
      // Offline / RLS: tetap tampil di sesi ini.
    }
    _items.add(category);
    notifyListeners();
    return persisted;
  }

  /// Simpan perubahan kategori yang sudah ada ke database.
  /// Mengembalikan `true` bila berhasil tersimpan ke Supabase.
  Future<bool> update(AdminCategory category) async {
    var persisted = false;
    final id = category.id;
    if (id != null) {
      try {
        await SupabaseService.instance.updateCategory(id, {
          'name': category.name,
          'slug': category.slug,
          'tags': category.tags,
          'active': category.active,
        });
        persisted = true;
      } catch (_) {
        // Offline / RLS: perubahan tetap berlaku di sesi ini.
      }
    }
    notifyListeners();
    return persisted;
  }

  void insertAt(int index, AdminCategory category) {
    final i = index.clamp(0, _items.length);
    _items.insert(i, category);
    notifyListeners();
  }

  bool remove(AdminCategory category) {
    final removed = _items.remove(category);
    if (removed) notifyListeners();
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
