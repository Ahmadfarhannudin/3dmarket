import 'package:flutter/foundation.dart';

import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/features/admin/catalog/data/admin_catalog_repository.dart';
import 'package:_3dmarket/features/admin/orders/data/admin_orders_repository.dart';
import 'package:_3dmarket/services/supabase_service.dart';

/// Sumber data bersama untuk seluruh layar admin.
///
/// Singleton agar data tetap tersinkron meskipun admin dashboard
/// ditutup/dibuka kembali. Semua perubahan (aset, pesanan) tercermin
/// real-time di seluruh tab admin.
class AdminStore extends ChangeNotifier {
  AdminStore._()
      : assets = <AdminAsset>[],
        orders = <AdminOrder>[] {
    PurchaseStore.instance.addListener(_syncPurchasesToOrders);
  }

  static final AdminStore instance = AdminStore._();

  @override
  void dispose() {
    PurchaseStore.instance.removeListener(_syncPurchasesToOrders);
    super.dispose();
  }

  void _syncPurchasesToOrders() {
    final purchases = PurchaseStore.instance.items;
    if (purchases.isEmpty) return;

    // Ambil ID pesanan admin yang sudah ada agar tidak menduplikat.
    final existingIds = {for (final o in orders) o.id};
    final fresh = purchases
        .where((p) => !existingIds.contains(p.orderId))
        .toList();
    if (fresh.isEmpty) return;

    for (final p in fresh) {
      orders.add(AdminOrder(
        id: p.orderId,
        time: formatPurchaseDate(p.purchasedAt),
        title: p.title,
        payment: p.paymentMethod,
        amount: p.totalLabel,
        status: AdminOrderStatus.paid,
        note: 'Auto-Sync',
        assetFormat: p.format,
        creator: p.creator,
        sizeLabel: p.sizeLabel,
        description: p.description,
      ));
    }
    notifyListeners();
  }

  final List<AdminAsset> assets;
  final List<AdminOrder> orders;

  int _tab = 0;

  int get tab => _tab;

  set tab(int value) {
    if (_tab == value) return;
    _tab = value;
    notifyListeners();
  }

  // Muat aset dari Supabase & demo
  Future<void> loadAssets() async {
    try {
      final rows = await SupabaseService.instance.getAssets();
      if (rows.isNotEmpty) {
        assets.clear();
        for (final row in rows) {
          final priceVal = (row['price'] as num?)?.toInt() ?? 0;
          final isFree = row['is_free'] == true || priceVal == 0;
          assets.add(AdminAsset(
            id: row['id']?.toString(),
            title: row['title']?.toString() ?? '',
            sales: '${row['sales'] ?? 0}x terjual',
            rating: (row['rating'] as num?)?.toStringAsFixed(1) ?? '4.9',
            price: isFree ? 'Gratis' : 'Rp ${priceVal}',
            format: row['format']?.toString() ?? '.glb',
            meta: '${row['category'] ?? 'Umum'} · ${row['size_label'] ?? '—'} · ${row['quads'] ?? ''}',
            free: isFree,
            active: row['active'] == true,
            imageUrl: row['image_url']?.toString(),
            modelPath: row['model_url']?.toString(),
            description: row['description']?.toString() ?? '',
            quads: row['quads']?.toString() ?? '',
            dcc: row['dcc']?.toString() ?? '',
            texture: row['texture']?.toString() ?? '',
            tags: List<String>.from(row['tags'] ?? const []),
            sizeLabel: row['size_label']?.toString() ?? '',
            fileName: row['file_name']?.toString() ?? '',
          ));
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> addAsset(AdminAsset asset) async {
    try {
      final priceStr = asset.price.replaceAll(RegExp(r'[^0-9]'), '');
      final priceVal = int.tryParse(priceStr) ?? 0;
      final res = await SupabaseService.instance.createAsset({
        'title': asset.title,
        'description': asset.description,
        'price': priceVal,
        'is_free': asset.free,
        'category': asset.meta.split('·').first.trim(),
        'format': asset.format,
        'image_url': asset.imageUrl ?? '',
        'model_url': asset.modelPath ?? '',
        'file_name': asset.fileName.isNotEmpty
            ? asset.fileName
            : '${asset.title.toLowerCase().replaceAll(' ', '_')}${asset.format}',
        'size_label': asset.sizeLabel.isNotEmpty
            ? asset.sizeLabel
            : (asset.meta.contains('·')
                  ? asset.meta.split('·')[1].trim()
                  : '32.4 MB'),
        'creator': 'Studio 3DMarket',
        'quads': asset.quads.isNotEmpty
            ? asset.quads
            : asset.meta.split('·').last.trim(),
        'dcc': asset.dcc,
        'texture': asset.texture,
        'tags': asset.tags,
        'active': asset.active,
      });
      try {
        await SupabaseService.instance.broadcastNotification(
          type: 'catalog',
          title: 'Aset baru dipublikasikan: ${asset.title}',
          body:
              '${asset.title} kini tersedia di katalog 3DMARKET. '
              'Buka halaman Jelajah untuk melihat detail dan lisensinya.',
        );
      } catch (_) {
        // Notifikasi katalog bersifat pelengkap; aset tetap tersimpan.
      }
      final newAsset = AdminAsset(
        id: res['id']?.toString(),        title: asset.title,
        sales: asset.sales,
        rating: asset.rating,
        price: asset.price,
        format: asset.format,
        meta: asset.meta,
        free: asset.free,
        active: asset.active,
        imageUrl: asset.imageUrl,
        modelPath: asset.modelPath,
      );
      assets.insert(0, newAsset);
      notifyListeners();
    } catch (e) {
      assets.insert(0, asset);
      notifyListeners();
    }
  }

  Future<void> replaceAsset(AdminAsset previous, AdminAsset next) async {
    final index = assets.indexOf(previous);
    if (index < 0) return;
    assets[index] = next;
    notifyListeners();
    if (previous.id != null) {
      final modelChanged =
          (previous.modelPath ?? '') != (next.modelPath ?? '');
      try {
        final priceStr = next.price.replaceAll(RegExp(r'[^0-9]'), '');
        final priceVal = int.tryParse(priceStr) ?? 0;
        final updates = <String, dynamic>{
          'title': next.title,
          'description': next.description,
          'price': priceVal,
          'is_free': next.free,
          'category': next.meta.split('·').first.trim(),
          'format': next.format,
          'active': next.active,
          'image_url': next.imageUrl ?? '',
          'model_url': next.modelPath ?? '',
          'quads': next.quads.isNotEmpty
              ? next.quads
              : next.meta.split('·').last.trim(),
          'dcc': next.dcc,
          'texture': next.texture,
          'tags': next.tags,
          'file_name': next.fileName.isNotEmpty
              ? next.fileName
              : '${next.title.toLowerCase().replaceAll(' ', '_')}${next.format}',
        };
        // Ukuran hanya ikut berubah bila berkas model benar-benar diganti,
        // supaya edit metadata saja tidak menimpa ukuran asli.
        if (modelChanged && next.meta.contains('·')) {
          updates['size_label'] = next.meta.split('·')[1].trim();
        }
        await SupabaseService.instance.updateAsset(previous.id!, updates);
        // Beri tahu pembeli yang sudah memiliki aset bahwa modelnya diedit
        // atau diganti versi terbaru.
        await SupabaseService.instance.notifyAssetOwners(
          assetId: previous.id!,
          assetTitle: next.title,
          modelReplaced: modelChanged,
        );
      } catch (_) {}
    }
  }

  Future<void> removeAsset(AdminAsset asset) async {
    assets.remove(asset);
    notifyListeners();
    if (asset.id != null) {
      try {
        await SupabaseService.instance.deleteAsset(asset.id!);
      } catch (_) {}
    }
  }

  /// Dipakai saat properti aset diubah langsung (mis. toggle publikasi).
  void notifyAssetsChanged() => notifyListeners();

  void markOrderPaid(AdminOrder order) {
    order.status = AdminOrderStatus.paid;
    order.note = 'Auto-Sync';
    notifyListeners();
    _pushStatus(order);
  }

  /// Muat pesanan dari Supabase. Selalu sinkron dengan status terbaru di DB.
  Future<void> loadOrders() async {
    try {
      final rows = await SupabaseService.instance.getAllOrders();
      orders.clear();
      for (final row in rows) {
        final orderId = row['order_id']?.toString() ?? '';
        if (orderId.isEmpty) continue;
        final items = (row['order_items'] as List?) ?? const [];
        final first = items.isNotEmpty && items.first is Map
            ? Map<String, dynamic>.from(items.first as Map)
            : const <String, dynamic>{};
        final profileRaw = row['profiles'];
        final profile = profileRaw is Map
            ? Map<String, dynamic>.from(profileRaw)
            : const <String, dynamic>{};

        final statusStr = row['status']?.toString() ?? 'pending';
        final status = switch (statusStr) {
          'paid' => AdminOrderStatus.paid,
          'cancelled' => AdminOrderStatus.cancelled,
          _ => AdminOrderStatus.pending,
        };

        final created =
            DateTime.tryParse(row['created_at']?.toString() ?? '')?.toLocal() ??
            DateTime.now();
        final totalVal = (row['total'] as num?)?.toInt() ?? 0;

        var noteText = row['note']?.toString() ?? '';
        if (noteText.startsWith('{')) {
          noteText = switch (status) {
            AdminOrderStatus.paid => 'Auto-Sync Midtrans',
            AdminOrderStatus.cancelled => 'Kedaluwarsa / Dibatalkan',
            AdminOrderStatus.pending => 'Menunggu Pembayaran Midtrans',
          };
        }

        orders.add(AdminOrder(
          id: orderId,
          dbId: row['id']?.toString() ?? '',
          time: formatPurchaseDate(created),
          title: first['title']?.toString() ?? 'Pesanan',
          payment: row['payment_method']?.toString() ?? '',
          amount: formatRupiah(totalVal),
          totalAmount: totalVal,
          createdAt: created,
          status: status,
          note: noteText,
          buyerName: profile['name']?.toString() ?? '',
          assetFormat: first['format']?.toString() ?? '.glb',
          creator: first['creator']?.toString() ?? 'Studio 3DMarket',
          sizeLabel: first['size_label']?.toString() ?? '—',
          description: first['description']?.toString() ?? '',
        ));
      }
      notifyListeners();
    } catch (_) {
      // Offline: biarkan data yang sudah ada di memori.
    }
  }

  Future<void> _pushStatus(AdminOrder order) async {
    try {
      final targetId = order.dbId.isNotEmpty ? order.dbId : order.id;
      final statusStr = switch (order.status) {
        AdminOrderStatus.paid => 'paid',
        AdminOrderStatus.cancelled => 'cancelled',
        AdminOrderStatus.pending => 'pending',
      };
      await SupabaseService.instance.updateOrderStatus(
        targetId,
        statusStr,
        note: order.note,
      );
      await loadStats();
    } catch (_) {}
  }

  // Statistik live dari database (null bila belum dimuat / offline).
  Map<String, dynamic>? dbStats;

  Future<void> loadStats() async {
    try {
      dbStats = await SupabaseService.instance.getDashboardStats();
      notifyListeners();
    } catch (_) {}
  }
}
