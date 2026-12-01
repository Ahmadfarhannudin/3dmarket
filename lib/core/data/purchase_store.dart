import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:_3dmarket/core/data/asset_catalog.dart';
import 'package:_3dmarket/services/supabase_service.dart';

/// Satu transaksi pembelian aset yang tercatat selama aplikasi berjalan.
///
/// Seluruh isinya diturunkan dari metadata model yang benar-benar dibeli
/// (judul, format, ukuran, deskripsi, kreator) sehingga halaman status
/// pembayaran dan "Aset Saya" menampilkan data yang sama.
class PurchaseRecord {
  PurchaseRecord({
    required this.orderId,
    required this.licenseKey,
    required this.title,
    required this.category,
    required this.format,
    required this.sizeLabel,
    required this.creator,
    required this.description,
    required this.modelUrl,
    this.imageUrl = '',
    this.assetId,
    this.latestModelUrl = '',
    this.latestTitle = '',
    this.latestCategory = '',
    this.latestFormat = '',
    this.latestSizeLabel = '',
    this.latestCreator = '',
    this.latestDescription = '',
    this.latestImageUrl = '',
    this.hasUpdate = false,
    required this.itemPrice,
    required this.serviceFee,
    required this.total,
    required this.paymentMethod,
    required this.purchasedAt,
  });

  final String orderId;
  final String licenseKey;
  final String title;
  final String category;
  final String format;
  final String sizeLabel;
  final String creator;
  final String description;

  /// Sumber pratinjau 3D (`blob:` untuk unggahan admin, key aset untuk model
  /// bawaan).
  final String modelUrl;
  final String imageUrl;

  /// ID aset di tabel `assets`, dipakai untuk mencocokkan pembaruan versi.
  final String? assetId;

  /// Snapshot versi terbaru di katalog. Data ini baru dipakai setelah
  /// pembeli menekan "Update ke Terbaru".
  final String latestModelUrl;
  final String latestTitle;
  final String latestCategory;
  final String latestFormat;
  final String latestSizeLabel;
  final String latestCreator;
  final String latestDescription;
  final String latestImageUrl;

  /// True bila ada versi baru yang belum dipilih pembeli.
  final bool hasUpdate;

  PurchaseRecord copyWith({
    String? title,
    String? category,
    String? format,
    String? sizeLabel,
    String? creator,
    String? description,
    String? modelUrl,
    String? imageUrl,
    String? latestModelUrl,
    bool? hasUpdate,
  }) {
    return PurchaseRecord(
      orderId: orderId,
      licenseKey: licenseKey,
      title: title ?? this.title,
      category: category ?? this.category,
      format: format ?? this.format,
      sizeLabel: sizeLabel ?? this.sizeLabel,
      creator: creator ?? this.creator,
      description: description ?? this.description,
      modelUrl: modelUrl ?? this.modelUrl,
      imageUrl: imageUrl ?? this.imageUrl,
      assetId: assetId,
      latestModelUrl: latestModelUrl ?? this.latestModelUrl,
      latestTitle: latestTitle,
      latestCategory: latestCategory,
      latestFormat: latestFormat,
      latestSizeLabel: latestSizeLabel,
      latestCreator: latestCreator,
      latestDescription: latestDescription,
      latestImageUrl: latestImageUrl,
      hasUpdate: hasUpdate ?? this.hasUpdate,
      itemPrice: itemPrice,
      serviceFee: serviceFee,
      total: total,
      paymentMethod: paymentMethod,
      purchasedAt: purchasedAt,
    );
  }

  final int itemPrice;
  final int serviceFee;
  final int total;
  final String paymentMethod;
  final DateTime purchasedAt;

  String get totalLabel => formatRupiah(total);
  String get itemPriceLabel =>
      itemPrice == 0 ? 'Gratis' : formatRupiah(itemPrice);
  String get purchasedAtLabel => formatPurchaseDate(purchasedAt);
}

/// Penyimpanan sementara hasil pembelian pembeli.
///
/// Data hanya hidup di memori: begitu project ditutup atau halaman di-reload,
/// daftar kembali kosong dan "Aset Saya" tampil seperti awal.
class PurchaseStore extends ChangeNotifier {
  PurchaseStore._();

  static final PurchaseStore instance = PurchaseStore._();

  static const int serviceFee = 2000;

  final List<PurchaseRecord> _items = <PurchaseRecord>[];

  List<PurchaseRecord> get items => List<PurchaseRecord>.unmodifiable(_items);

  /// True bila aset dengan [assetId] sudah dibeli/diunduh pengguna aktif.
  bool ownsAsset(String? assetId) {
    if (assetId == null || assetId.isEmpty) return false;
    return _items.any((item) => item.assetId == assetId);
  }

  bool get isEmpty => _items.isEmpty;

  PurchaseRecord? get latest => _items.isEmpty ? null : _items.first;

  /// Membuat objek PurchaseRecord tanpa langsung menyimpannya ke daftar lunas.
  PurchaseRecord buildRecord({
    required CatalogAsset? asset,
    required String paymentMethod,
    DateTime? purchasedAt,
  }) {
    final now = purchasedAt ?? DateTime.now();
    final stamp = now.microsecondsSinceEpoch;
    final itemPrice = priceValue(asset?.price ?? '');
    return PurchaseRecord(
      orderId:
          'ORD-${now.year}${_two(now.month)}${_two(now.day)}-${stamp % 100000}',
      licenseKey: _licenseKey(stamp),
      title: asset?.title ?? 'Aset 3D Tanpa Judul',
      category: asset?.category ?? 'Umum',
      format: asset?.format ?? '.glb',
      sizeLabel: asset?.sizeLabel ?? '—',
      creator: asset?.creator ?? 'Studio 3DMarket',
      description: asset?.description ?? '',
      modelUrl: asset?.modelSource ?? '',
      imageUrl: asset?.previewUrl ?? '',
      assetId: asset?.databaseId,
      latestModelUrl: asset?.modelSource ?? '',
      latestTitle: asset?.title ?? 'Aset 3D Tanpa Judul',
      latestCategory: asset?.category ?? 'Umum',
      latestFormat: asset?.format ?? '.glb',
      latestSizeLabel: asset?.sizeLabel ?? '—',
      latestCreator: asset?.creator ?? 'Studio 3DMarket',
      latestDescription: asset?.description ?? '',
      latestImageUrl: asset?.previewUrl ?? '',
      itemPrice: itemPrice,
      serviceFee: itemPrice == 0 ? 0 : serviceFee,
      total: itemPrice == 0 ? 0 : itemPrice + serviceFee,
      paymentMethod: paymentMethod,
      purchasedAt: now,
    );
  }

  /// Menambahkan transaksi yang sudah terkonfirmasi lunas ke memori.
  void addConfirmed(PurchaseRecord record) {
    _items.removeWhere((item) => item.orderId == record.orderId);
    _items.insert(0, record);
    notifyListeners();
    unawaited(_notifyPaid(record));
  }

  /// Simpan notifikasi pembayaran lunas ke database (best-effort).
  Future<void> _notifyPaid(PurchaseRecord record) async {
    if (!SupabaseService.instance.isLoggedIn) return;
    try {
      await SupabaseService.instance.notifyCurrentUser(
        type: 'order',
        title: 'Pembayaran berhasil — #${record.orderId}',
        body:
            'Lisensi ${record.title} telah aktif. Kunci lisensi '
            '${record.licenseKey} tersedia di Aset Saya.',
      );
    } catch (_) {
      // Offline / RLS tidak boleh mengganggu status pembayaran.
    }
  }

  /// Mencatat pembelian dari aset yang dipilih di halaman detail.
  PurchaseRecord record({
    required CatalogAsset? asset,
    required String paymentMethod,
    DateTime? purchasedAt,
  }) {
    final record = buildRecord(
      asset: asset,
      paymentMethod: paymentMethod,
      purchasedAt: purchasedAt,
    );
    _items.insert(0, record);
    notifyListeners();
    unawaited(_persist(record));
    return record;
  }

  /// Kirim order ke Supabase di background. Gagal (offline) ditelan:
  /// catatan in-memory tetap jadi fallback.
  Future<void> _persist(PurchaseRecord record) async {
    if (!SupabaseService.instance.isLoggedIn) return;
    final modelUrl = record.modelUrl;
    try {
      await SupabaseService.instance.createOrder(
        orderId: record.orderId,
        paymentMethod: record.paymentMethod,
        total: record.total,
        serviceFee: record.serviceFee,
        items: [
          {
            'asset_id': record.assetId,
            'title': record.title,
            'price': record.itemPrice,
            'license': 'Standard',
            'format': record.format,
            'creator': record.creator,
            'size_label': record.sizeLabel,
            'description': record.description,
            'model_url': modelUrl,
          },
        ],
      );

      // Pembelian/unduhan gratis langsung tercatat sebagai notifikasi order.
      await SupabaseService.instance.notifyCurrentUser(
        type: 'order',
        title: 'Pembelian berhasil — #${record.orderId}',
        body:
            'Lisensi ${record.title} telah aktif. Kunci lisensi '
            '${record.licenseKey} tersedia di Aset Saya.',
      );
    } catch (_) {
      // Sinkronisasi gagal (offline / FK) tidak boleh mengganggu alur lokal.
    }
  }
  /// Muat riwayat pembelian dari Supabase ke memori.
  ///
  /// Data aset versi lama tetap dipakai sampai pembeli memilih update. Saat
  /// admin merilis versi baru, `hasUpdate` diisi dan snapshot terbaru
  /// disimpan untuk dipakai ketika pembeli menekan "Update ke Terbaru".
  /// Gagal (offline) ditelan.
  static Future<void> hydrate() async {
    if (!SupabaseService.instance.isLoggedIn) return;
    List<Map<String, dynamic>> rows;
    try {
      rows = await SupabaseService.instance.getMyPurchases();
    } catch (_) {
      return;
    }

    final store = PurchaseStore.instance;
    Map<String, Map<String, dynamic>> choices = const {};
    try {
      choices = await SupabaseService.instance.getAssetUpdateChoices();
    } catch (_) {
      // Tabel pilihan update belum ada: prompt tetap tampil tanpa persist.
    }

    var changed = false;
    for (final row in rows) {
      final orders = row['orders'];
      final order = orders is Map ? Map<String, dynamic>.from(orders) : null;
      final orderId = order?['order_id']?.toString() ?? '';
      if (orderId.isEmpty) continue;

      final createdAt =
          DateTime.tryParse(order?['created_at']?.toString() ?? '') ??
          DateTime.now();
      final itemPrice = (row['price'] as num?)?.toInt() ?? 0;
      final total = (order?['total'] as num?)?.toInt() ?? itemPrice;

      final assetRel = row['assets'];
      final assetMap = assetRel is Map
          ? Map<String, dynamic>.from(assetRel)
          : null;

      String pick(String key, String fallback) {
        final value = assetMap?[key]?.toString();
        return value == null || value.isEmpty ? fallback : value;
      }

      final assetId =
          row['asset_id']?.toString() ?? assetMap?['id']?.toString();
      final itemModelUrl = row['model_url']?.toString() ?? '';
      final latestModelUrl = pick('model_url', itemModelUrl);

      // Snapshot lama (saat dibeli) dan snapshot terbaru di katalog.
      final oldTitle = row['title']?.toString() ?? 'Aset 3D Tanpa Judul';
      final oldFormat = row['format']?.toString() ?? '.glb';
      final oldSize = row['size_label']?.toString() ?? '—';
      final oldCreator = row['creator']?.toString() ?? 'Studio 3DMarket';
      final oldDescription = row['description']?.toString() ?? '';

      final latestTitle = pick('title', oldTitle);
      final latestCategory = pick('category', 'Umum');
      final latestFormat = pick('format', oldFormat);
      final latestSize = pick('size_label', oldSize);
      final latestCreator = pick('creator', oldCreator);
      final latestDescription = pick('description', oldDescription);
      final latestImageUrl = pick('image_url', '');

      final modelDiffers =
          itemModelUrl.isNotEmpty &&
          latestModelUrl.isNotEmpty &&
          latestModelUrl != itemModelUrl;

      // Data yang tampil sekarang: versi lama sampai pembeli memilih update.
      var useLatest = !modelDiffers;
      var hasUpdate = modelDiffers;

      if (modelDiffers && assetId != null) {
        final choice = choices[assetId];
        final chosen = choice?['chosen_model_url']?.toString();
        if (chosen == latestModelUrl) {
          // Pembeli sudah menentukan pilihan untuk versi terbaru ini.
          useLatest = choice?['adopt'] == true;
          hasUpdate = false;
        }
      }

      final record = PurchaseRecord(
        orderId: orderId,
        licenseKey: row['license']?.toString() ?? 'Standard',
        title: useLatest ? latestTitle : oldTitle,
        category: useLatest ? latestCategory : 'Umum',
        format: useLatest ? latestFormat : oldFormat,
        sizeLabel: useLatest ? latestSize : oldSize,
        creator: useLatest ? latestCreator : oldCreator,
        description: useLatest ? latestDescription : oldDescription,
        modelUrl: useLatest ? latestModelUrl : itemModelUrl,
        imageUrl: latestImageUrl,
        assetId: assetId,
        latestModelUrl: latestModelUrl,
        latestTitle: latestTitle,
        latestCategory: latestCategory,
        latestFormat: latestFormat,
        latestSizeLabel: latestSize,
        latestCreator: latestCreator,
        latestDescription: latestDescription,
        latestImageUrl: latestImageUrl,
        hasUpdate: hasUpdate,
        itemPrice: itemPrice,
        serviceFee: total > itemPrice ? total - itemPrice : 0,
        total: total,
        paymentMethod: order?['payment_method']?.toString() ?? '',
        purchasedAt: createdAt,
      );

      final index = store._items.indexWhere((item) => item.orderId == orderId);
      if (index >= 0) {
        store._items[index] = record;
      } else {
        store._items.add(record);
      }
      changed = true;
    }
    if (changed) store.notifyListeners();
  }

  /// Pembeli memilih memakai model versi terbaru.
  Future<void> applyAssetUpdate(String orderId) async {
    final index = _items.indexWhere((item) => item.orderId == orderId);
    if (index < 0) return;
    final record = _items[index];
    if (record.latestModelUrl.isEmpty) return;

    _items[index] = record.copyWith(
      title: record.latestTitle.isEmpty ? null : record.latestTitle,
      category: record.latestCategory.isEmpty ? null : record.latestCategory,
      format: record.latestFormat.isEmpty ? null : record.latestFormat,
      sizeLabel: record.latestSizeLabel.isEmpty
          ? null
          : record.latestSizeLabel,
      creator: record.latestCreator.isEmpty ? null : record.latestCreator,
      description: record.latestDescription,
      modelUrl: record.latestModelUrl,
      imageUrl: record.latestImageUrl,
      hasUpdate: false,
    );
    notifyListeners();
    await _saveUpdateChoice(record, adopt: true);
  }

  /// Pembeli memilih tetap memakai model yang sudah dimiliki.
  Future<void> keepAssetVersion(String orderId) async {
    final index = _items.indexWhere((item) => item.orderId == orderId);
    if (index < 0) return;
    final record = _items[index];

    _items[index] = record.copyWith(hasUpdate: false);
    notifyListeners();
    await _saveUpdateChoice(record, adopt: false);
  }

  Future<void> _saveUpdateChoice(
    PurchaseRecord record, {
    required bool adopt,
  }) async {
    final assetId = record.assetId;
    final latest = record.latestModelUrl;
    if (!SupabaseService.instance.isLoggedIn ||
        assetId == null ||
        latest.isEmpty) {
      return;
    }
    try {
      await SupabaseService.instance.saveAssetUpdateChoice(
        assetId: assetId,
        chosenModelUrl: latest,
        adopt: adopt,
      );
    } catch (_) {
      // Offline: pilihan tetap berlaku di sesi ini.
    }
  }

  void remove(String orderId) {
    final before = _items.length;
    _items.removeWhere((item) => item.orderId == orderId);
    if (_items.length != before) notifyListeners();
  }

  void clear() {
    if (_items.isEmpty) return;
    _items.clear();
    notifyListeners();
  }

  static String _two(int value) => value.toString().padLeft(2, '0');

  static String _licenseKey(int seed) {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final raw = seed.abs().toString().padLeft(8, '7');
    final buffer = StringBuffer('PLY-COMM-');
    for (var i = 0; i < 4; i++) {
      buffer.write(alphabet[int.parse(raw[i]) % alphabet.length]);
    }
    buffer.write('-');
    buffer.write(raw.substring(4, 8));
    return buffer.toString();
  }
}

/// Mengubah label harga (`Rp 89.000`, `GRATIS`) menjadi nilai rupiah.
int priceValue(String price) {
  final digits = price.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0;
  return int.tryParse(digits) ?? 0;
}

/// Format rupiah tanpa desimal: `Rp 91.000`.
String formatRupiah(int value) {
  final text = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < text.length; i++) {
    if (i > 0 && (text.length - i) % 3 == 0) buffer.write('.');
    buffer.write(text[i]);
  }
  return 'Rp $buffer';
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'Mei',
  'Jun',
  'Jul',
  'Agu',
  'Sep',
  'Okt',
  'Nov',
  'Des',
];

/// Format waktu transaksi gaya Indonesia: `10 Nov 2026, 14:32 WIB`.
String formatPurchaseDate(DateTime time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '${time.day} ${_months[time.month - 1]} ${time.year}, $hour:$minute WIB';
}
