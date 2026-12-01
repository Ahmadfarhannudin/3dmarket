import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  SupabaseClient get _client => Supabase.instance.client;

  // Current user helpers
  String? get currentUserId => _client.auth.currentUser?.id;
  bool get isLoggedIn => _client.auth.currentUser != null;

  // ============ AUTH ============

  // Sign up with email/password, also set display name
  Future<AuthResponse> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    final res = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'name': name},
    );
    // After signup, update the profile name
    if (res.user != null) {
      await _client
          .from('profiles')
          .update({'name': name})
          .eq('id', res.user!.id);
    }
    return res;
  }

  // Sign in with email/password
  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return _client.auth.signInWithPassword(email: email, password: password);
  }

  // Used only to show a clear login error when authentication fails.
  Future<bool> emailExists(String email) async {
    final profile = await _client
        .from('profiles')
        .select('id')
        .eq('email', email)
        .maybeSingle();
    return profile != null;
  }

  // Sign out
  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  // Ganti sandi akun yang sedang masuk. Tersimpan di Supabase Auth,
  // bukan di tabel profiles.
  Future<void> updatePassword(String newPassword) async {
    if (currentUserId == null) {
      throw StateError('Pengguna belum login.');
    }
    await _client.auth.updateUser(UserAttributes(password: newPassword));
  }

  // Get current user's profile (role, name, etc)
  Future<Map<String, dynamic>?> getProfile() async {
    final uid = currentUserId;
    if (uid == null) return null;
    final data = await _client
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    return data;
  }

  // Update profile
  Future<void> updateProfile(Map<String, dynamic> updates) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client.from('profiles').update(updates).eq('id', uid);
  }

  /// Upload avatar ke bucket publik `avatars`, lalu simpan URL permanen
  /// pada profil pengguna aktif.
  Future<String> uploadAvatar({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    final uid = currentUserId;
    if (uid == null) throw StateError('Pengguna belum login.');
    final extension = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    final path =
        '$uid/avatar_${DateTime.now().millisecondsSinceEpoch}.$extension';
    await _client.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    final url = _client.storage.from('avatars').getPublicUrl(path);
    await updateProfile({'avatar_url': url});
    return url;
  }

  // ============ ASSETS (3D Models) ============

  // Fetch all active assets, ordered by created_at desc
  Future<List<Map<String, dynamic>>> getAssets({
    String? category,
    String? search,
    bool? isFree,
  }) async {
    var query = _client.from('assets').select().eq('active', true);
    if (category != null && category.isNotEmpty) {
      query = query.eq('category', category);
    }
    if (isFree != null) {
      query = query.eq('is_free', isFree);
    }
    if (search != null && search.isNotEmpty) {
      query = query.ilike('title', '%$search%');
    }
    final data = await query.order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  // Fetch single asset by id
  Future<Map<String, dynamic>?> getAsset(String id) async {
    return _client.from('assets').select().eq('id', id).maybeSingle();
  }

  // Admin: create asset
  Future<Map<String, dynamic>> createAsset(Map<String, dynamic> asset) async {
    final res = await _client.from('assets').insert(asset).select().single();
    return res;
  }

  // Admin: update asset
  Future<void> updateAsset(String id, Map<String, dynamic> updates) async {
    await _client.from('assets').update(updates).eq('id', id);
  }

  // Admin: delete asset
  Future<void> deleteAsset(String id) async {
    await _client.from('assets').delete().eq('id', id);
  }

  /// Upload berkas model 3D atau gambar preview ke bucket `assets` Supabase
  /// Storage dan kembalikan URL publik permanen.
  Future<String> uploadAssetFile({
    required Uint8List bytes,
    required String fileName,
    String bucket = 'assets',
    String folder = 'models',
    String contentType = 'model/gltf-binary',
  }) async {
    final cleanName = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}_$cleanName';
    await _client.storage
        .from(bucket)
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  // Admin: semua aset (termasuk yang nonaktif) untuk agregasi direktori pengguna.
  Future<List<Map<String, dynamic>>> getAllAssets() async {
    final data = await _client
        .from('assets')
        .select('creator, rating, sales, active, created_at')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  // ============ CATEGORIES ============

  Future<List<Map<String, dynamic>>> getCategories({
    bool activeOnly = true,
  }) async {
    var query = _client.from('categories').select();
    if (activeOnly) query = query.eq('active', true);
    final data = await query.order('sort_order');
    return List<Map<String, dynamic>>.from(data);
  }

  Future<Map<String, dynamic>> createCategory(Map<String, dynamic> cat) async {
    return _client.from('categories').insert(cat).select().single();
  }

  Future<void> updateCategory(String id, Map<String, dynamic> updates) async {
    await _client.from('categories').update(updates).eq('id', id);
  }

  Future<void> deleteCategory(String id) async {
    await _client.from('categories').delete().eq('id', id);
  }

  // ============ ORDERS ============

  // Create order with items
  Future<Map<String, dynamic>> createOrder({
    required String orderId,
    required String paymentMethod,
    required int total,
    required int serviceFee,
    required List<Map<String, dynamic>> items,
    String status = 'paid',
  }) async {
    final uid = currentUserId;
    final order = await _insertOrderWithRetry(
      orderId: orderId,
      paymentMethod: paymentMethod,
      total: total,
      serviceFee: serviceFee,
      status: status,
      userId: uid,
    );

    // Insert order items
    for (final item in items) {
      await _client.from('order_items').insert({
        ...item,
        'order_uuid': order['id'],
      });
    }
    return order;
  }

  /// Insert order lalu ambil row-nya. Kadang Supabase balas error "limit"
  /// karena row count belum konsisten. Retry sekali sebelum gagal.
  Future<Map<String, dynamic>> _insertOrderWithRetry({
    required String orderId,
    required String paymentMethod,
    required int total,
    required int serviceFee,
    required String status,
    required String? userId,
  }) async {
    Object? lastError;
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final data = await _client
            .from('orders')
            .insert({
              'order_id': orderId,
              'user_id': userId,
              'payment_method': paymentMethod,
              'total': total,
              'service_fee': serviceFee,
              'status': status,
            })
            .select()
            .maybeSingle();
        if (data != null) return data;
        // Row belum terlihat: coba baca langsung.
        final fetched = await _client
            .from('orders')
            .select()
            .eq('order_id', orderId)
            .maybeSingle();
        if (fetched != null) return fetched;
      } catch (e) {
        lastError = e;
        final existing = await _client
            .from('orders')
            .select()
            .eq('order_id', orderId)
            .maybeSingle();
        if (existing != null) return existing;

        final message = e.toString().toLowerCase();
        final isLimit = message.contains('limit');
        if (!isLimit || attempt == 1) rethrow;
      }
    }
    throw lastError ?? Exception('Gagal membuat pesanan.');
  }

  /// Simpan token & URL Midtrans ke kolom `note` agar "Lanjutkan Pembayaran"
  /// bisa dipakai ulang tanpa membuat transaksi baru.
  Future<void> savePaymentNote({
    required String orderId,
    required String snapToken,
    required String redirectUrl,
  }) async {
    final note = jsonEncode({
      'token': snapToken,
      'redirect_url': redirectUrl,
    });
    await _client
        .from('orders')
        .update({'note': note})
        .eq('order_id', orderId);
  }

  Future<Map<String, dynamic>> createMidtransTransaction({
    required String orderId,
    required int grossAmount,
    String? customerName,
    String? customerEmail,
    List<Map<String, dynamic>>? itemDetails,
    List<String>? enabledPayments,
  }) async {
    final user = _client.auth.currentUser;
    final res = await _client.functions.invoke(
      'create-transaction',
      body: {
        'order_id': orderId,
        'gross_amount': grossAmount,
        'customer_name':
            customerName ??
            user?.userMetadata?['name']?.toString() ??
            'Pembeli',
        'customer_email': customerEmail ?? user?.email ?? 'buyer@3dmarket.app',
        if (itemDetails != null) 'item_details': itemDetails,
        if (enabledPayments != null && enabledPayments.isNotEmpty)
          'enabled_payments': enabledPayments,
      },
    );
    final data = res.data;
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw Exception('Respon create-transaction tidak valid: $data');
  }

  Future<String?> getOrderStatus(String orderId) async {
    final data = await _client
        .from('orders')
        .select('status')
        .eq('order_id', orderId)
        .maybeSingle();
    return data?['status']?.toString();
  }

  Future<String?> verifyMidtransPayment(String orderId) async {
    final res = await _client.functions.invoke(
      'create-transaction',
      body: {'action': 'verify', 'order_id': orderId},
    );
    final data = res.data;
    if (data is Map) {
      return data['status']?.toString();
    }
    return null;
  }

  // Get user's orders
  Future<List<Map<String, dynamic>>> getMyOrders() async {
    final uid = currentUserId;
    if (uid == null) return [];
    final data = await _client
        .from('orders')
        .select('*, order_items(*, assets(image_url))')
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  // Admin: get all orders
  Future<List<Map<String, dynamic>>> getAllOrders() async {
    final data = await _client
        .from('orders')
        .select('*, order_items(*), profiles(name, email)')
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  // Admin: pesanan milik satu pengguna.
  Future<List<Map<String, dynamic>>> getOrdersForUser(String userId) async {
    final data = await _client
        .from('orders')
        .select('*, order_items(*)')
        .eq('user_id', userId)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  // Admin: update order status
  Future<void> updateOrderStatus(
    String id,
    String status, {
    String note = '',
  }) async {
    await _client
        .from('orders')
        .update({'status': status, 'note': note})
        .eq('id', id);
  }

  // ============ WISHLISTS ============

  Future<List<Map<String, dynamic>>> getWishlist() async {
    final uid = currentUserId;
    if (uid == null) return [];
    final data = await _client
        .from('wishlists')
        .select('*, assets(*)')
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<bool> isInWishlist(String assetId) async {
    final uid = currentUserId;
    if (uid == null) return false;
    final data = await _client
        .from('wishlists')
        .select('id')
        .eq('user_id', uid)
        .eq('asset_id', assetId)
        .maybeSingle();
    return data != null;
  }

  Future<void> addToWishlist(String assetId) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client.from('wishlists').upsert({
      'user_id': uid,
      'asset_id': assetId,
    });
  }

  Future<void> removeFromWishlist(String assetId) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client
        .from('wishlists')
        .delete()
        .eq('user_id', uid)
        .eq('asset_id', assetId);
  }

  Future<void> toggleWishlist(String assetId) async {
    if (await isInWishlist(assetId)) {
      await removeFromWishlist(assetId);
    } else {
      await addToWishlist(assetId);
    }
  }

  // Wishlist dengan snapshot (tetap tampil walau aset aslinya terhapus dari DB).
  Future<List<Map<String, dynamic>>> getWishlistSnapshots() async {
    final uid = currentUserId;
    if (uid == null) return [];
    final data = await _client
        .from('wishlists')
        .select('*')
        .eq('user_id', uid)
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> upsertWishlistSnapshot({
    required String assetId,
    String title = '',
    int price = 0,
    String imageUrl = '',
    String modelUrl = '',
    String fileName = '',
    bool isFree = false,
    String format = '.glb',
  }) async {
    final uid = currentUserId;
    if (uid == null) return;
    // Pakai select-then-insert/update karena constraint UNIQUE(user_id, asset_id)
    // tidak bisa dipakai sebagai target onConflict tunggal pada PostgREST.
    final existing = await _client
        .from('wishlists')
        .select('id')
        .eq('user_id', uid)
        .eq('asset_id', assetId)
        .maybeSingle();

    final payload = {
      'user_id': uid,
      'asset_id': assetId,
      'asset_title': title,
      'asset_price': price,
      'asset_image_url': imageUrl,
      'asset_model_url': modelUrl,
      'asset_file_name': fileName,
      'asset_free': isFree,
      'asset_format': format,
    };

    if (existing == null) {
      await _client.from('wishlists').insert(payload);
    } else {
      await _client.from('wishlists').update(payload).eq('id', existing['id']);
    }
  }

  Future<void> deleteWishlistSnapshot(String assetId) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client
        .from('wishlists')
        .delete()
        .eq('user_id', uid)
        .eq('asset_id', assetId);
  }

  // ============ BANNERS ============

  Future<List<Map<String, dynamic>>> getBanners({
    bool activeOnly = true,
  }) async {
    var query = _client.from('banners').select();
    if (activeOnly) query = query.eq('active', true);
    final data = await query.order('sort_order');
    return List<Map<String, dynamic>>.from(data);
  }

  Future<Map<String, dynamic>> createBanner(Map<String, dynamic> banner) async {
    return _client.from('banners').insert(banner).select().single();
  }

  Future<void> updateBanner(String id, Map<String, dynamic> updates) async {
    await _client.from('banners').update(updates).eq('id', id);
  }

  Future<void> deleteBanner(String id) async {
    await _client.from('banners').delete().eq('id', id);
  }

  // ============ ADMIN: USERS ============

  Future<List<Map<String, dynamic>>> getAllUsers() async {
    final data = await _client
        .from('profiles')
        .select()
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(data);
  }

  Future<void> updateUserRole(String userId, String role) async {
    await _client.from('profiles').update({'role': role}).eq('id', userId);
  }

  Future<void> blockUser(String userId, bool blocked) async {
    await _client
        .from('profiles')
        .update({'blocked': blocked})
        .eq('id', userId);
  }

  /// Ambil satu profil berdasarkan alamat email.
  Future<Map<String, dynamic>?> getProfileByEmail(String email) async {
    final data = await _client
        .from('profiles')
        .select()
        .eq('email', email)
        .maybeSingle();
    return data;
  }

  // ============ DASHBOARD STATS ============

  Future<Map<String, dynamic>> getDashboardStats() async {
    final assets = await _client
        .from('assets')
        .select('id')
        .count(CountOption.exact);
    final orders = await _client
        .from('orders')
        .select('id')
        .count(CountOption.exact);
    final users = await _client
        .from('profiles')
        .select('id')
        .count(CountOption.exact);
    // Revenue: sum of paid orders
    final paidOrders = await _client
        .from('orders')
        .select('total')
        .eq('status', 'paid');
    int revenue = 0;
    for (final o in paidOrders) {
      revenue += (o['total'] as num?)?.toInt() ?? 0;
    }
    return {
      'total_assets': assets.count,
      'total_orders': orders.count,
      'total_users': users.count,
      'total_revenue': revenue,
    };
  }

  // ============ PURCHASES / MY ASSETS ============

  // Riwayat pembelian user: gabung order + item, jadi daftar aset yang dibeli.
  Future<List<Map<String, dynamic>>> getMyPurchases() async {    final uid = currentUserId;
    if (uid == null) return [];

    // Ambil order milik user ini yang sudah lunas
    final userOrders = await _client
        .from('orders')
        .select('id')
        .eq('user_id', uid)
        .eq('status', 'paid');

    final orderUuids = userOrders.map((o) => o['id']).toList();
    if (orderUuids.isEmpty) return [];

    final data = await _client
        .from('order_items')
        .select(
          '*, assets(*), orders(order_id, status, payment_method, total, created_at)',
        )
        .inFilter('order_uuid', orderUuids);
    return List<Map<String, dynamic>>.from(data);
  }

  /// Daftar user unik yang sudah membeli/mengunduh [assetId] (order lunas).
  /// Dipakai admin untuk mengirim notifikasi pembaruan aset.
  Future<List<String>> getAssetOwnerIds(String assetId) async {
    final rows = await _client
        .from('order_items')
        .select('orders!inner(user_id, status)')
        .eq('asset_id', assetId);

    final owners = <String>{};
    for (final row in rows) {
      final rawOrder = row['orders'];
      final order = rawOrder is Map
          ? Map<String, dynamic>.from(rawOrder)
          : rawOrder is List && rawOrder.isNotEmpty && rawOrder.first is Map
          ? Map<String, dynamic>.from(rawOrder.first as Map)
          : null;
      if (order == null || order['status']?.toString() != 'paid') continue;
      final uid = order['user_id']?.toString();
      if (uid != null && uid.isNotEmpty) owners.add(uid);
    }
    return owners.toList();
  }

  /// Kirim notifikasi pembaruan aset hanya ke pembeli yang sudah memilikinya.
  /// Mengembalikan jumlah penerima.
  Future<int> notifyAssetOwners({
    required String assetId,
    required String assetTitle,
    bool modelReplaced = true,
  }) async {
    final owners = await getAssetOwnerIds(assetId);
    if (owners.isEmpty) return 0;
    await _client.from('notifications').insert(
      owners
          .map(
            (uid) => {
              'user_id': uid,
              'type': 'catalog',
              'title': modelReplaced
                  ? 'Update tersedia: $assetTitle'
                  : 'Aset diperbarui: $assetTitle',
              'body': modelReplaced
                  ? 'Versi terbaru $assetTitle kini tersedia. Buka Aset Saya, '
                        'lalu pilih "Update ke Terbaru" untuk memakainya. '
                        'Model yang Anda miliki tetap aman sampai Anda memilih.'
                  : 'Detail $assetTitle telah diperbarui admin. Buka Aset '
                        'Saya untuk melihat informasi terbaru.',
              'read': false,
            },
          )
          .toList(),
    );
    return owners.length;
  }

  /// Pilihan pembeli untuk setiap aset: memakai versi terbaru (`adopt` true)
  /// atau tetap memakai model lama (false).
  Future<Map<String, Map<String, dynamic>>> getAssetUpdateChoices() async {
    final uid = currentUserId;
    if (uid == null) return const {};
    try {
      final rows = await _client
          .from('asset_update_choices')
          .select()
          .eq('user_id', uid);
      return {
        for (final row in rows)
          if ((row['asset_id']?.toString() ?? '').isNotEmpty)
            row['asset_id'].toString(): Map<String, dynamic>.from(row),
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveAssetUpdateChoice({
    required String assetId,
    required String chosenModelUrl,
    required bool adopt,
  }) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client.from('asset_update_choices').upsert({
      'user_id': uid,
      'asset_id': assetId,
      'chosen_model_url': chosenModelUrl,
      'adopt': adopt,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id,asset_id');
  }

  // ============ NOTIFICATIONS ============

  /// Notifikasi milik pengguna aktif ditambah pengumuman broadcast
  /// (`user_id` null). Status baca broadcast disimpan per pengguna pada tabel
  /// `notification_reads`, sehingga satu pembeli menandai baca tidak
  /// memengaruhi pembeli lain.
  Future<List<Map<String, dynamic>>> getNotifications() async {
    final uid = currentUserId;
    if (uid == null) return const [];

    final data = await _client
        .from('notifications')
        .select()
        .or('user_id.eq.$uid,user_id.is.null')
        .order('created_at', ascending: false);
    final rows = List<Map<String, dynamic>>.from(data);

    final broadcastRead = await _broadcastNotificationReads(uid);
    for (final row in rows) {
      if (row['user_id'] != null) continue;
      row['read'] = broadcastRead.contains(row['id']?.toString());
    }
    return rows;
  }

  Future<Set<String>> _broadcastNotificationReads(String uid) async {
    try {
      final reads = await _client
          .from('notification_reads')
          .select('notification_id')
          .eq('user_id', uid);
      return reads
          .map((row) => row['notification_id']?.toString() ?? '')
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      // Tabel belum dibuat di database lama: anggap semua broadcast belum
      // dibaca tanpa menggagalkan daftar notifikasi.
      return const <String>{};
    }
  }

  Future<Map<String, dynamic>> createNotification(
    Map<String, dynamic> n,
  ) async {
    return _client.from('notifications').insert(n).select().single();
  }

  /// Membuat notifikasi untuk pengguna yang sedang login.
  ///
  /// Dipakai oleh alur pembelian agar setiap aktivitas pembeli tercatat
  /// permanen di database. Tidak melakukan apa pun jika belum login.
  Future<void> notifyCurrentUser({
    required String type,
    required String title,
    required String body,
  }) async {
    final uid = currentUserId;
    if (uid == null) return;
    await _client.from('notifications').insert({
      'user_id': uid,
      'type': type,
      'title': title,
      'body': body,
      'read': false,
    });
  }

  /// Pengumuman untuk seluruh pembeli (broadcast, `user_id` null).
  ///
  /// Hanya admin yang diizinkan oleh RLS untuk menulis baris broadcast.
  Future<void> broadcastNotification({
    required String type,
    required String title,
    required String body,
  }) async {
    await _client.from('notifications').insert({
      'user_id': null,
      'type': type,
      'title': title,
      'body': body,
      'read': false,
    });
  }

  Future<void> markNotificationRead(String id) async {    final uid = currentUserId;
    if (uid == null) return;

    final row = await _client
        .from('notifications')
        .select('user_id')
        .eq('id', id)
        .maybeSingle();
    if (row == null) return;

    if (row['user_id'] == null) {
      try {
        await _client.from('notification_reads').upsert({
          'notification_id': id,
          'user_id': uid,
        }, onConflict: 'notification_id,user_id');
      } catch (_) {
        // Tabel read belum ada: baca tetap diterapkan di state lokal.
      }
      return;
    }

    await _client
        .from('notifications')
        .update({'read': true})
        .eq('id', id)
        .eq('user_id', uid);
  }

  Future<void> markAllNotificationsRead() async {
    final uid = currentUserId;
    if (uid == null) return;

    await _client
        .from('notifications')
        .update({'read': true})
        .eq('user_id', uid)
        .eq('read', false);

    try {
      final broadcasts = await _client
          .from('notifications')
          .select('id')
          .isFilter('user_id', null);
      if (broadcasts.isEmpty) return;
      await _client
          .from('notification_reads')
          .upsert(
            broadcasts
                .map((row) => {'notification_id': row['id'], 'user_id': uid})
                .toList(),
            onConflict: 'notification_id,user_id',
          );
    } catch (_) {
      // Tabel read belum ada: notifikasi milik sendiri tetap tersimpan.
    }
  }
}
