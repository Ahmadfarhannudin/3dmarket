import 'package:flutter/foundation.dart';

import 'package:_3dmarket/core/data/asset_catalog.dart';
import 'package:_3dmarket/services/supabase_service.dart';

/// Daftar aset favorit yang tersimpan selama aplikasi berjalan.
///
/// Seperti data pembelian, isinya hanya hidup di memori: reload halaman
/// mengembalikan wishlist ke kondisi kosong.
class WishlistStore extends ChangeNotifier {
  WishlistStore._();

  static final WishlistStore instance = WishlistStore._();

  /// Dipakai `LinkedHashMap` agar urutan simpan (terbaru di akhir) terjaga.
  final Map<String, CatalogAsset> _items = <String, CatalogAsset>{};
  String? _hydratedUserId;

  /// Aset tersimpan, terbaru lebih dulu.
  List<CatalogAsset> get items => _items.values.toList().reversed.toList();

  int get count => _items.length;

  bool get isEmpty => _items.isEmpty;

  bool contains(CatalogAsset asset) => _items.containsKey(_key(asset));

  /// Memuat wishlist akun aktif dan mencocokkannya dengan katalog saat ini.
  Future<void> hydrate() async {
    final uid = SupabaseService.instance.currentUserId;
    if (uid == null) {
      _hydratedUserId = null;
      clear();
      return;
    }

    var changed = false;
    if (_hydratedUserId != uid) {
      _hydratedUserId = uid;
      if (_items.isNotEmpty) {
        _items.clear();
        changed = true;
      }
    }

    try {
      final snapshots = await SupabaseService.instance.getWishlistSnapshots();
      final catalog = await AssetCatalog.load();
      final assetsById = <String, CatalogAsset>{
        for (final asset in catalog)
          if (asset.databaseId != null) asset.databaseId!: asset,
      };

      final nextItems = <String, CatalogAsset>{};
      for (final snapshot in snapshots) {
        final assetId = snapshot['asset_id']?.toString();
        if (assetId == null) continue;

        // Buat CatalogAsset dari data snapshot database atau dari katalog aktif
        final asset =
            assetsById[assetId] ??
            CatalogAsset(
              assetKey: snapshot['asset_model_url']?.toString() ?? '',
              databaseId: assetId,
              fileName: snapshot['asset_file_name']?.toString() ?? '',
              title: snapshot['asset_title']?.toString() ?? 'Aset 3D',
              category: 'Umum',
              format: snapshot['asset_format']?.toString() ?? '.glb',
              isFree: snapshot['asset_free'] == true,
              price: (snapshot['asset_price'] as num?)?.toInt() == 0
                  ? 'GRATIS'
                  : 'Rp ${((snapshot['asset_price'] as num?)?.toInt() ?? 0) ~/ 1000}.000',
              rating: '4.9',
              downloads: '0',
              previewUrl: snapshot['asset_image_url']?.toString() ?? '',
            );

        nextItems[assetId] = asset;
      }

      if (!mapEquals(_items, nextItems)) {
        _items
          ..clear()
          ..addAll(nextItems);
        changed = true;
      }

      if (changed) notifyListeners();
    } catch (_) {
      if (changed) notifyListeners();
    }
  }

  /// Menambah bila belum ada, menghapus bila sudah tersimpan.
  ///
  /// Mengembalikan `true` bila aset baru saja ditambahkan.
  bool toggle(CatalogAsset asset) {
    final key = _key(asset);
    final existed = _items.remove(key) != null;
    if (!existed) _items[key] = asset;
    notifyListeners();

    _persistToggle(asset, added: !existed);
    return !existed;
  }

  void remove(CatalogAsset asset) {
    final key = _key(asset);
    if (_items.remove(key) != null) {
      notifyListeners();
      _deleteSnapshot(asset.databaseId ?? key);
    }
  }

  void _persistToggle(CatalogAsset asset, {required bool added}) {
    if (!SupabaseService.instance.isLoggedIn || asset.databaseId == null)
      return;

    Future<void>(() async {
      try {
        if (added) {
          await SupabaseService.instance.upsertWishlistSnapshot(
            assetId: asset.databaseId!,
            title: asset.title,
            price: _priceValue(asset.price),
            imageUrl: asset.previewUrl.isNotEmpty
                ? asset.previewUrl
                : asset.assetKey,
            modelUrl: asset.assetKey,
            fileName: asset.fileName,
            isFree: asset.isFree,
            format: asset.format,
          );
        } else {
          await SupabaseService.instance.deleteWishlistSnapshot(
            asset.databaseId!,
          );
        }
      } catch (_) {
        // Supabase may be offline; local wishlist remains usable.
      }
    });
  }

  /// Identitas wishlist memakai UUID baris database bila tersedia,
  /// jatuh ke [CatalogAsset.assetKey] untuk aset non-database.
  static String _key(CatalogAsset asset) => asset.databaseId ?? asset.assetKey;

  void _deleteSnapshot(String assetId) {
    if (!SupabaseService.instance.isLoggedIn) return;

    Future<void>(() async {
      try {
        await SupabaseService.instance.deleteWishlistSnapshot(assetId);
      } catch (_) {
        // Supabase may be offline; local wishlist remains usable.
      }
    });
  }

  static int _priceValue(String price) {
    return int.tryParse(price.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  void clear() {
    _hydratedUserId = null;
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }
}
