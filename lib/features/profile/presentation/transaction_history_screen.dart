import 'dart:convert';

import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/data/asset_catalog.dart';
import 'package:_3dmarket/core/data/invoice_pdf_generator.dart';
import 'package:_3dmarket/core/data/license_pdf_generator.dart';
import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/core/utils/model_source.dart';
import 'package:_3dmarket/features/checkout/presentation/payment_webview_screen.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class TransactionHistoryScreen extends StatefulWidget {
  const TransactionHistoryScreen({super.key});

  @override
  State<TransactionHistoryScreen> createState() =>
      _TransactionHistoryScreenState();
}

class _TransactionHistoryScreenState extends State<TransactionHistoryScreen> {
  String _query = '';
  String _filter = 'Semua Status';
  List<_Transaction> _orders = [];
  bool _loading = true;
  String? _resumingOrderId;

  @override
  void initState() {
    super.initState();
    PurchaseStore.instance.addListener(_onStoreChanged);
    _loadOrders();
  }

  @override
  void dispose() {
    PurchaseStore.instance.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadOrders() async {
    if (mounted) setState(() => _loading = true);
    try {
      await PurchaseStore.hydrate();
      if (SupabaseService.instance.isLoggedIn) {
        final results = await Future.wait([
          SupabaseService.instance.getMyOrders(),
          AssetCatalog.load(),
        ]);
        final rows = results[0] as List<Map<String, dynamic>>;
        final catalog = results[1] as List<CatalogAsset>;
        final parsed = rows
            .map((r) => _Transaction.fromOrderRow(r, catalog: catalog))
            .toList();
        if (mounted) {
          setState(() {
            _orders = parsed;
            _loading = false;
          });
        }
        return;
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _orders = [
          for (final record in PurchaseStore.instance.items)
            _Transaction.fromRecord(record),
        ];
        _loading = false;
      });
    }
  }

  List<_Transaction> get _all {
    if (_orders.isNotEmpty) return _orders;
    return [
      for (final record in PurchaseStore.instance.items)
        _Transaction.fromRecord(record),
    ];
  }

  List<_Transaction> get _filtered => _all.where((item) {
    final q = _query.toLowerCase();
    final matchesQuery =
        item.title.toLowerCase().contains(q) ||
        item.id.toLowerCase().contains(q);
    final matchesFilter =
        _filter == 'Semua Status' || item.status == _filter;
    return matchesQuery && matchesFilter;
  }).toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface.withValues(alpha: 0.94),
        elevation: 0,
        leading: IconButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go(AppRouter.profile);
            }
          },
          icon: const Icon(Icons.arrow_back_ios_new, size: 22),
        ),
        title: const Text(
          'Riwayat Transaksi',
          style: TextStyle(
            fontFamily: 'Noto Serif',
            fontVariations: [FontVariation('wght', 700)],
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () => _snack('Tautan riwayat transaksi disalin.'),
            icon: const Icon(Icons.share_outlined),
          ),
          Container(
            margin: const EdgeInsets.only(right: 14),
            width: 32,
            height: 32,
            decoration: const BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.person, size: 17, color: AppColors.primary),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  onChanged: (value) => setState(() => _query = value),
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Cari ID pesanan, nama aset 3D...',
                    hintStyle: const TextStyle(
                      fontSize: 13,
                      color: AppColors.secondary,
                    ),
                    prefixIcon: const Icon(Icons.search, size: 21),
                    filled: true,
                    fillColor: AppColors.surfaceContainerLowest,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              _filterButton(),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _statusChip('Semua Status', '${_all.length}'),
                _statusChip(
                  'Berhasil',
                  '${_all.where((item) => item.status == 'Berhasil').length}',
                ),
                _statusChip(
                  'Menunggu',
                  '${_all.where((item) => item.status == 'Menunggu').length}',
                ),
                _statusChip(
                  'Dibatalkan',
                  '${_all.where((item) => item.status == 'Dibatalkan').length}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_filtered.isEmpty)
            const _EmptyTransactions()
          else
            for (final item in _filtered) ...[
              _transactionCard(item),
              const SizedBox(height: 16),
            ],
          const SizedBox(height: 14),
          _vaultNotice(),
        ],
      ),
    );
  }

  Widget _filterButton() {
    return SizedBox(
      width: 52,
      height: 52,
      child: TextButton(
        onPressed: () => _snack('Filter lanjutan siap digunakan.'),
        style: TextButton.styleFrom(
          backgroundColor: AppColors.surfaceContainerLowest,
          foregroundColor: AppColors.onSurface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Icon(Icons.tune, size: 22),
      ),
    );
  }

  Widget _statusChip(String label, String count) {
    final selected = _filter == label;
    return Padding(
      padding: const EdgeInsets.only(right: 9),
      child: GestureDetector(
        onTap: () => setState(() => _filter = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(999),
          ),
          alignment: Alignment.center,
          child: RichText(
            text: TextSpan(
              text: label,
              style: TextStyle(
                fontFamily: 'Public Sans',
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? AppColors.onPrimary : AppColors.onSurface,
              ),
              children: [
                if (label != 'Semua Status')
                  TextSpan(
                    text: '  $count',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? AppColors.tertiaryFixed
                          : AppColors.tertiary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _transactionCard(_Transaction item) {
    final isPaid = item.status == 'Berhasil';
    final isPending = item.status == 'Menunggu';
    final isResuming = _resumingOrderId == item.rawOrderId;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.id,
                      style: const TextStyle(
                        fontFamily: 'Public Sans',
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.date,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              _statusBadge(item.status),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _thumbnail(item.image, item.modelUrl),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Noto Serif',
                        fontVariations: [FontVariation('wght', 600)],
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        Icon(
                          isPending ? Icons.timer_outlined : Icons.qr_code_2,
                          size: 15,
                          color: isPending
                              ? AppColors.error
                              : AppColors.secondary,
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            isPending && item.deadlineLabel.isNotEmpty
                                ? item.deadlineLabel
                                : item.payment,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isPending
                                  ? AppColors.error
                                  : AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text(
                    'TOTAL',
                    style: TextStyle(
                      fontFamily: 'Public Sans',
                      fontSize: 10,
                      letterSpacing: 1,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.amount,
                    style: const TextStyle(
                      fontFamily: 'Noto Serif',
                      fontVariations: [FontVariation('wght', 700)],
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 18),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 10,
            runSpacing: 8,
            children: [
              TextButton.icon(
                onPressed: () => _openDetail(item),
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.surfaceContainerLow,
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                icon: const Icon(Icons.description_outlined, size: 16),
                label: const Text(
                  'Detail',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                ),
              ),
              if (isPaid)
                OutlinedButton.icon(
                  onPressed: () =>
                      InvoicePdfGenerator.showPreview(context, item.toRecord()),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.4),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_outlined, size: 16),
                  label: const Text(
                    'Unduh Faktur',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else if (isPending)
                TextButton.icon(
                  onPressed: isResuming ? null : () => _resumePayment(item),
                  style: TextButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.onPrimary,
                    padding: const EdgeInsets.symmetric(horizontal: 13),
                    minimumSize: const Size(0, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                  icon: isResuming
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.onPrimary,
                          ),
                        )
                      : const Icon(Icons.arrow_forward, size: 16),
                  label: Text(
                    isResuming ? 'Memeriksa...' : 'Lanjutkan Pembayaran',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _resumePayment(_Transaction item) async {
    setState(() => _resumingOrderId = item.rawOrderId);
    try {
      final latestStatus = await SupabaseService.instance.verifyMidtransPayment(
        item.rawOrderId,
      );
      if (!mounted) return;

      if (latestStatus == 'paid') {
        _snack('Pembayaran sudah berhasil dikonfirmasi!');
        await _loadOrders();
        return;
      }
      if (latestStatus == 'cancelled') {
        _snack('Batas waktu pembayaran sudah habis.');
        await _loadOrders();
        return;
      }

      if (item.snapToken.isEmpty && item.redirectUrl.isEmpty) {
        _snack(
          'Sesi pembayaran lama tidak memiliki token. Silakan buat pesanan baru.',
        );
        return;
      }

      await context.push(
        AppRouter.paymentWebView,
        extra: PaymentWebViewArgs(
          record: item.toRecord(),
          redirectUrl: item.redirectUrl,
          snapToken: item.snapToken,
        ),
      );
      if (mounted) await _loadOrders();
    } catch (e) {
      if (mounted) _snack('Gagal melanjutkan pembayaran: $e');
    } finally {
      if (mounted) setState(() => _resumingOrderId = null);
    }
  }

  Widget _thumbnail(String image, String modelUrl) {
    Widget fallback() {
      if (modelUrl.isNotEmpty) {
        return IgnorePointer(
          child: ModelViewer(
            src: resolveModelSource(modelUrl),
            backgroundColor: AppColors.surfaceContainerHigh,
            autoRotate: false,
            cameraControls: false,
            disableZoom: true,
            disablePan: true,
            loading: Loading.eager,
            debugLogging: false,
            relatedCss: 'model-viewer{--poster-color:transparent;}',
          ),
        );
      }
      return Container(
        color: AppColors.surfaceContainerHigh,
        child: const Icon(Icons.view_in_ar, color: AppColors.outline),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 84,
        height: 84,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image.isEmpty)
              fallback()
            else
              Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback(),
              ),
            Positioned(
              right: 5,
              bottom: 5,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                color: Colors.black.withValues(alpha: 0.58),
                child: const Text(
                  '3D',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final isPaid = status == 'Berhasil';
    final isCancelled = status == 'Dibatalkan';
    final bgColor = isPaid
        ? const Color(0xFFE8FAF1)
        : isCancelled
        ? const Color(0xFFFDECEC)
        : const Color(0xFFFFF7E1);
    final dotColor = isPaid
        ? const Color(0xFF009B68)
        : isCancelled
        ? AppColors.error
        : const Color(0xFFD17A00);
    final textColor = isPaid
        ? const Color(0xFF006C4A)
        : isCancelled
        ? AppColors.error
        : const Color(0xFF8A5300);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status,
            style: TextStyle(
              fontFamily: 'Public Sans',
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vaultNotice() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: AppColors.tertiary,
              size: 21,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Semua transaksi dilindungi enkripsi SSL 256-Bit dan\ndiverifikasi otomatis.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '3DMARKET DIGITAL VAULT • 2026',
            style: TextStyle(
              fontFamily: 'Public Sans',
              fontSize: 10.5,
              letterSpacing: 1.2,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: AppColors.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(12),
    boxShadow: [
      BoxShadow(
        color: AppColors.onSurface.withValues(alpha: 0.045),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );

  void _openDetail(_Transaction item) {
    context.push(AppRouter.transactionDetail, extra: item.toRecord());
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _Transaction {
  const _Transaction({
    required this.id,
    required this.rawOrderId,
    required this.date,
    required this.title,
    required this.subtitle,
    required this.payment,
    required this.amount,
    required this.image,
    required this.status,
    this.modelUrl = '',
    this.snapToken = '',
    this.redirectUrl = '',
    this.deadlineLabel = '',
    this.format = '.glb',
    this.category = 'Umum',
    this.sizeLabel = '—',
    this.creator = 'Studio 3DMarket',
    this.record,
  });

  static String _lookupImageUrl(
    String modelUrl,
    String title,
    List<CatalogAsset> catalog,
  ) {
    for (final asset in catalog) {
      if ((modelUrl.isNotEmpty && asset.modelSource == modelUrl) ||
          asset.title == title) {
        if (asset.previewUrl.isNotEmpty) return asset.previewUrl;
      }
    }
    return '';
  }

  /// Membentuk baris riwayat dari baris tabel `orders` Supabase (termasuk pending).
  factory _Transaction.fromOrderRow(
    Map<String, dynamic> order, {
    List<CatalogAsset> catalog = const [],
  }) {
    final orderId = order['order_id']?.toString() ?? '';
    final rawStatus = order['status']?.toString() ?? 'pending';
    final status = switch (rawStatus) {
      'paid' => 'Berhasil',
      'cancelled' => 'Dibatalkan',
      _ => 'Menunggu',
    };

    final itemsRaw = order['order_items'];
    final itemsList = itemsRaw is List ? itemsRaw : const [];
    final firstItem = itemsList.isNotEmpty && itemsList.first is Map
        ? Map<String, dynamic>.from(itemsList.first as Map)
        : <String, dynamic>{};

    final title = firstItem['title']?.toString() ?? 'Aset 3D';
    final format = firstItem['format']?.toString() ?? '.glb';
    final sizeLabel = firstItem['size_label']?.toString() ?? '—';
    final creator = firstItem['creator']?.toString() ?? 'Studio 3DMarket';
    final modelUrl = firstItem['model_url']?.toString() ?? '';
    final itemPrice = (firstItem['price'] as num?)?.toInt() ?? 0;
    final total = (order['total'] as num?)?.toInt() ?? itemPrice;
    final serviceFee = (order['service_fee'] as num?)?.toInt() ??
        (total > itemPrice ? total - itemPrice : 0);

    final assetRel = firstItem['assets'];
    final assetMap = assetRel is Map ? Map<String, dynamic>.from(assetRel) : null;
    var imageUrl = assetMap?['image_url']?.toString() ?? '';
    if (imageUrl.isEmpty) {
      imageUrl = _lookupImageUrl(modelUrl, title, catalog);
    }

    String snapToken = '';
    String redirectUrl = '';
    final note = order['note']?.toString() ?? '';
    if (note.startsWith('{')) {
      try {
        final parsed = jsonDecode(note);
        if (parsed is Map) {
          snapToken = parsed['token']?.toString() ?? '';
          redirectUrl = parsed['redirect_url']?.toString() ?? '';
        }
      } catch (_) {}
    }

    final createdAt =
        DateTime.tryParse(order['created_at']?.toString() ?? '')?.toLocal() ??
        DateTime.now();
    final deadline = createdAt.add(const Duration(hours: 24));
    final deadlineLabel =
        'Bayar sebelum ${formatPurchaseDate(deadline)}';

    final record = PurchaseRecord(
      orderId: orderId,
      licenseKey: firstItem['license']?.toString() ?? 'Standard',
      title: title,
      category: 'Umum',
      format: format,
      sizeLabel: sizeLabel,
      creator: creator,
      description: firstItem['description']?.toString() ?? '',
      modelUrl: modelUrl,
      imageUrl: imageUrl,
      itemPrice: itemPrice,
      serviceFee: serviceFee,
      total: total,
      paymentMethod: order['payment_method']?.toString() ?? '',
      purchasedAt: createdAt,
    );

    return _Transaction(
      id: '#$orderId',
      rawOrderId: orderId,
      date: formatPurchaseDate(createdAt),
      title: title,
      subtitle: '1 Aset 3D ($format) · $sizeLabel',
      payment: order['payment_method']?.toString() ?? '',
      amount: formatRupiah(total),
      image: imageUrl,
      modelUrl: modelUrl,
      status: status,
      snapToken: snapToken,
      redirectUrl: redirectUrl,
      deadlineLabel: deadlineLabel,
      format: format,
      category: 'Umum',
      sizeLabel: sizeLabel,
      creator: creator,
      record: record,
    );
  }

  /// Membentuk baris riwayat dari pembelian yang benar-benar terjadi.
  factory _Transaction.fromRecord(PurchaseRecord record) {
    return _Transaction(
      id: '#${record.orderId}',
      rawOrderId: record.orderId,
      date: record.purchasedAtLabel,
      title: record.title,
      subtitle: '1 Aset 3D (${record.format}) · ${record.sizeLabel}',
      payment: record.paymentMethod,
      amount: record.totalLabel,
      image: record.imageUrl,
      modelUrl: record.modelUrl,
      status: 'Berhasil',
      format: record.format,
      category: record.category,
      sizeLabel: record.sizeLabel,
      creator: record.creator,
      record: record,
    );
  }

  final String id;
  final String rawOrderId;
  final String date;
  final String title;
  final String subtitle;
  final String payment;
  final String amount;
  final String image;
  final String modelUrl;
  final String status;
  final String snapToken;
  final String redirectUrl;
  final String deadlineLabel;
  final String format;
  final String category;
  final String sizeLabel;
  final String creator;

  /// Transaksi asli dari [PurchaseStore]; `null` untuk data contoh.
  final PurchaseRecord? record;

  /// Data faktur untuk baris ini. Isinya selalu mengikuti metadata aset yang
  /// tercantum pada kartu, sehingga dokumen dan tampilan tidak berbeda.
  PurchaseRecord toRecord() {
    final existing = record;
    if (existing != null) return existing;

    final total = priceValue(amount);
    final fee = total == 0 ? 0 : PurchaseStore.serviceFee;
    return PurchaseRecord(
      orderId: id.replaceFirst('#', ''),
      licenseKey: extractLicenseKey(id),
      title: title,
      category: category,
      format: format,
      sizeLabel: sizeLabel,
      creator: creator,
      description: subtitle,
      modelUrl: '',
      itemPrice: total > fee ? total - fee : total,
      serviceFee: total > fee ? fee : 0,
      total: total,
      paymentMethod: payment,
      purchasedAt: _parseDate(date),
    );
  }

  static DateTime _parseDate(String label) {
    const months = {
      'Jan': 1,
      'Feb': 2,
      'Mar': 3,
      'Apr': 4,
      'Mei': 5,
      'Jun': 6,
      'Jul': 7,
      'Agu': 8,
      'Sep': 9,
      'Okt': 10,
      'Nov': 11,
      'Des': 12,
    };
    final match = RegExp(r'(\d{1,2}) (\w{3}) (\d{4}), (\d{2}):(\d{2})')
        .firstMatch(label);
    if (match == null) return DateTime.now();
    return DateTime(
      int.parse(match.group(3)!),
      months[match.group(2)!] ?? 1,
      int.parse(match.group(1)!),
      int.parse(match.group(4)!),
      int.parse(match.group(5)!),
    );
  }
}

class _EmptyTransactions extends StatelessWidget {
  const _EmptyTransactions();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 40),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        children: [
          Icon(Icons.search_off, size: 32, color: AppColors.outline),
          SizedBox(height: 8),
          Text(
            'Transaksi tidak ditemukan.',
            style: TextStyle(color: AppColors.secondary),
          ),
        ],
      ),
    );
  }
}
