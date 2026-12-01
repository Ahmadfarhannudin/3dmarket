import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/navigation/main_tab.dart';
import 'package:_3dmarket/core/data/asset_catalog.dart';
import 'package:_3dmarket/core/utils/model_source.dart';
import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/features/auth/domain/auth_session.dart';
import 'package:_3dmarket/features/wishlist/domain/wishlist_state.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class AssetDetailScreen extends StatefulWidget {
  const AssetDetailScreen({super.key, this.asset});

  /// Aset yang dipilih dari Beranda/Jelajah. Bila null, dipakai entri pertama
  /// katalog sebagai fallback.
  final CatalogAsset? asset;

  @override
  State<AssetDetailScreen> createState() => _AssetDetailScreenState();
}

class _AssetDetailScreenState extends State<AssetDetailScreen> {
  final ScrollController _similarScrollController = ScrollController();
  CatalogAsset? _asset;
  List<CatalogAsset> _catalog = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAsset();
    // Fire-and-forget: load persisted wishlist from Supabase into memory.
    WishlistStore.instance.hydrate();
    PurchaseStore.instance.addListener(_onPurchasesChanged);
    PurchaseStore.hydrate();
  }

  void _onPurchasesChanged() {
    if (mounted) setState(() {});
  }

  bool get _owned => PurchaseStore.instance.ownsAsset(_asset?.databaseId);

  Future<void> _loadAsset() async {
    final items = await AssetCatalog.load();
    if (mounted) {
      setState(() {
        _catalog = items;
        final base = widget.asset;
        CatalogAsset? resolved = base;
        if (base?.databaseId != null) {
          // Pakai baris database terbaru agar deskripsi & spesifikasi akurat,
          // meski aset dikirim dari snapshot lama (mis. wishlist).
          resolved = items.firstWhere(
            (a) => a.databaseId == base!.databaseId,
            orElse: () => base!,
          );
        } else if (base == null) {
          resolved = items.isNotEmpty ? items.first : null;
        }
        _asset = resolved;
        _loading = false;
      });
    }
  }

  @override
  void dispose() {
    PurchaseStore.instance.removeListener(_onPurchasesChanged);
    _similarScrollController.dispose();
    super.dispose();
  }

  void _toast(
    String message, {
    Duration duration = const Duration(seconds: 2),
  }) {
    ScaffoldMessenger.of(context)
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          duration: duration,
        ),
      );
  }

  void _toggleWishlist() {
    final asset = _asset;
    if (asset == null) return;
    if (!AuthSession.instance.isLoggedIn &&
        !SupabaseService.instance.isLoggedIn) {
      context.go(AppRouter.login);
      return;
    }
    final added = WishlistStore.instance.toggle(asset);
    _toast(
      added
          ? '${asset.title} ditambahkan ke wishlist.'
          : '${asset.title} dihapus dari wishlist.',
      duration: Duration(seconds: added ? 5 : 2),
    );
  }

  void _buy() {
    final asset = _asset;
    if (asset == null) return;

    // Aset yang sudah dibeli/diunduh tidak perlu dibayar lagi.
    if (_owned) {
      MainTab.open(context, MainTab.myAssets);
      return;
    }

    if (asset.isFree) {
      if (!AuthSession.instance.isLoggedIn) {
        context.go(AppRouter.login);
        return;
      }
      PurchaseStore.instance.record(
        asset: asset,
        paymentMethod: 'Unduhan Gratis',
      );
      _toast('${asset.title} masuk ke Aset Saya. Mengunduh...');
      context.go(AppRouter.myAssets);
      return;
    }

    if (!AuthSession.instance.isLoggedIn) {
      context.go(AppRouter.login);
      return;
    }
    context.push(AppRouter.checkout, extra: asset);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface.withValues(alpha: 0.90),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          onPressed: () => Navigator.maybePop(context),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(7),
              ),
              child: const Icon(
                Icons.view_in_ar,
                size: 16,
                color: AppColors.onPrimary,
              ),
            ),
            const SizedBox(width: 6),
            const Flexible(
              child: Text(
                'Detail Aset 3D',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'Noto Serif',
                  fontVariations: [FontVariation('wght', 600)],
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: AppColors.onSurface,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: () => _toast('Tautan aset disalin ke papan klip.'),
            icon: const Icon(
              Icons.share_outlined,
              size: 20,
              color: AppColors.onSurfaceVariant,
            ),
          ),
          Container(
            margin: const EdgeInsets.only(right: 12),
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surfaceContainerHigh),
            ),
            child: const Icon(Icons.person, size: 16, color: AppColors.primary),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _viewerStage(),
          _editorialHeader(),
          _priceCard(),
          _description(),
          _visualGallery(),
          _specs(),
          _similarAssets(),
        ],
      ),
      bottomNavigationBar: _purchaseBar(),
    );
  }

  /* --------------------------------- Viewer -------------------------------- */

  Widget _viewerStage() {
    final asset = _asset;
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Container(
        color: AppColors.surfaceContainerHighest,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (asset != null)
              ModelViewer(
                src: resolveModelSource(asset.modelSource ?? ""),
                backgroundColor: AppColors.surfaceContainerHighest,
                autoRotate: true,
                autoRotateDelay: 0,
                cameraControls: true,
                loading: Loading.eager,
                debugLogging: false,
                relatedCss: 'model-viewer{--poster-color:transparent;}',
              )
            else
              const Center(
                child: Icon(
                  Icons.view_in_ar,
                  size: 48,
                  color: AppColors.outline,
                ),
              ),
            Positioned(
              top: 14,
              left: 14,
              child: _glassChip(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.tertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      asset?.format.toUpperCase() ?? 'GLB',
                      style: const TextStyle(
                        fontFamily: 'Public Sans',
                        fontVariations: [FontVariation('wght', 600)],
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 14,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.onSurface.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.view_in_ar_outlined,
                      size: 13,
                      color: AppColors.onPrimary,
                    ),
                    SizedBox(width: 3),
                    Text(
                      '3D Interactive (.glb)',
                      style: TextStyle(
                        fontFamily: 'Public Sans',
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: Row(
                children: [
                  _glassChip(
                    const Text(
                      'Geser putar Â· cubit zoom',
                      style: TextStyle(
                        fontFamily: 'Public Sans',
                        fontVariations: [FontVariation('wght', 600)],
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: _openFullscreen,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLowest.withValues(
                          alpha: 0.92,
                        ),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.fullscreen, size: 15),
                          SizedBox(width: 4),
                          Text(
                            '3D Canvas',
                            style: TextStyle(
                              fontFamily: 'Public Sans',
                              fontVariations: [FontVariation('wght', 600)],
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _glassChip(Widget child) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest.withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 6),
        ],
      ),
      child: child,
    );
  }

  void _openFullscreen() {
    final asset = _asset;
    if (asset == null) return;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.85),
      builder: (dialogContext) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            ModelViewer(
              src: resolveModelSource(asset.modelSource ?? ""),
              backgroundColor: Colors.black,
              autoRotate: true,
              autoRotateDelay: 0,
              cameraControls: true,
              loading: Loading.eager,
              debugLogging: false,
              relatedCss: 'model-viewer{--poster-color:transparent;}',
            ),
            Positioned(
              top: 40,
              right: 16,
              child: IconButton(
                onPressed: () => Navigator.pop(dialogContext),
                icon: const Icon(Icons.close, color: Colors.white),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 40,
              child: Text(
                asset.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Public Sans',
                  fontSize: 12,
                  color: Colors.white70,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /* ----------------------------- Editorial copy ---------------------------- */

  Widget _editorialHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.tertiaryFixed,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.verified,
                      size: 12,
                      color: AppColors.onTertiaryFixed,
                    ),
                    SizedBox(width: 3),
                    Text(
                      'Verified ${_asset?.format ?? '.glb'}',
                      style: const TextStyle(
                        fontFamily: 'Public Sans',
                        fontVariations: [FontVariation('wght', 700)],
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onTertiaryFixed,
                      ),
                    ),
                  ],
                ),
              ),
              _badge(
                'Blender 4.0+',
                AppColors.secondaryContainer,
                AppColors.onSecondaryContainer,
              ),
              _badge(
                'Rigify IK/FK',
                AppColors.surfaceContainerHigh,
                AppColors.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _asset?.title ?? 'Aset 3D',
            style: const TextStyle(
              fontFamily: 'Noto Serif',
              fontVariations: [FontVariation('wght', 700)],
              fontSize: 24,
              fontWeight: FontWeight.w700,
              height: 1.15,
              letterSpacing: -0.6,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.star, size: 14, color: AppColors.tertiary),
              const SizedBox(width: 2),
              Text(
                _asset?.rating ?? '-',
                style: const TextStyle(
                  fontFamily: 'Public Sans',
                  fontVariations: [FontVariation('wght', 700)],
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.tertiary,
                ),
              ),
              _dot(),
              GestureDetector(
                onTap: () => _toast('86 ulasan kurator ditampilkan.'),
                child: const Text(
                  '86 review',
                  style: TextStyle(
                    fontSize: 11,
                    decoration: TextDecoration.underline,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              _dot(),
              Text(
                '${_asset?.downloads ?? '-'} unduhan',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              const Icon(
                Icons.workspace_premium_outlined,
                size: 14,
                color: AppColors.primary,
              ),
              const SizedBox(width: 3),
              const Text(
                'Royalty-Free',
                style: TextStyle(
                  fontFamily: 'Public Sans',
                  fontVariations: [FontVariation('wght', 600)],
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.onSurface,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _dot() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 6),
    child: Text(
      'Ã¢â‚¬Â¢',
      style: TextStyle(
        fontSize: 10,
        color: AppColors.outline.withValues(alpha: 0.6),
      ),
    ),
  );

  Widget _badge(String text, Color bg, Color fg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(4),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: 'Public Sans',
        fontSize: 10.5,
        fontWeight: FontWeight.w500,
        color: fg,
      ),
    ),
  );

  Widget _priceCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 6, 20, 4),
      padding: const EdgeInsets.all(14),
      decoration: _card(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LISENSI KOMERSIAL STANDAR',
                  style: TextStyle(
                    fontFamily: 'Public Sans',
                    fontVariations: [FontVariation('wght', 600)],
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.4,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
                SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _asset?.price ?? '-',
                      style: const TextStyle(
                        fontFamily: 'Noto Serif',
                        fontVariations: [FontVariation('wght', 700)],
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: AppColors.onSurface,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.primaryFixed,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Text(
              'Hemat 49%',
              style: TextStyle(
                fontFamily: 'Public Sans',
                fontVariations: [FontVariation('wght', 700)],
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: AppColors.onPrimaryFixed,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _description() {
    final description = _asset?.description.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Kurasi Desain & Karakteristik', style: _sectionTitle),
          const SizedBox(height: 8),
          Text(
            description.isNotEmpty
                ? description
                : 'Deskripsi aset belum ditambahkan oleh kreator.',
            style: _bodyMuted,
          ),
        ],
      ),
    );
  }

  Widget _visualGallery() {
    final asset = _asset;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _visualCard(
              preview: asset == null
                  ? null
                  : IgnorePointer(
                      child: ModelViewer(
                        src: resolveModelSource(asset.modelSource ?? ""),
                        backgroundColor: AppColors.surfaceContainer,
                        autoRotate: true,
                        cameraControls: false,
                        disableZoom: true,
                        disablePan: true,
                        loading: Loading.eager,
                        debugLogging: false,
                        relatedCss: 'model-viewer{--poster-color:transparent;}',
                      ),
                    ),
              title: asset?.fileName ?? 'File Model',
              subtitle: asset?.subtitle ?? 'Preview model 3D',
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _visualCard(
              preview: Container(
                color: AppColors.surfaceContainer,
                alignment: Alignment.center,
                child: const Icon(
                  Icons.view_in_ar,
                  size: 22,
                  color: AppColors.outline,
                ),
              ),
              title: 'Format ${asset?.format ?? '-'}',
              subtitle: 'Kategori ${asset?.category ?? '-'}',
            ),
          ),
        ],
      ),
    );
  }

  Widget _visualCard({
    required Widget? preview,
    required String title,
    required String subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: _card(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child:
                  preview ??
                  Container(
                    color: AppColors.surfaceContainer,
                    child: const Icon(
                      Icons.image_outlined,
                      size: 22,
                      color: AppColors.outline,
                    ),
                  ),
            ),
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Noto Serif',
                fontVariations: [FontVariation('wght', 600)],
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 1, 2, 2),
            child: Text(
              subtitle,
              maxLines: 2,
              style: const TextStyle(
                fontFamily: 'Public Sans',
                fontSize: 9.5,
                height: 1.35,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _specs() {
    final asset = _asset;
    String value(String raw) {
      final text = raw.trim();
      return text.isEmpty ? '—' : text;
    }

    final rows = <(String, String)>[
      ('Format File', value(asset?.format ?? '')),
      ('Geometri', value(asset?.quads ?? '')),
      ('Resolusi Tekstur', value(asset?.texture ?? '')),
      ('DCC / Versi', value(asset?.dcc ?? '')),
      ('Ukuran Arsip', value(asset?.sizeLabel ?? '')),
      ('Nama Berkas', value(asset?.fileName ?? '')),
      ('Kategori', value(asset?.category ?? '')),
      (
        'Lisensi',
        asset == null
            ? '—'
            : asset.isFree
            ? 'Gratis — pribadi & komersial'
            : 'Komersial & Pribadi Bebas Royalti',
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Spesifikasi Teknis', style: _sectionTitle)),
              GestureDetector(
                onTap: () => _toast('Inspeksi file dibuka di tab baru.'),
                child: const Row(
                  children: [
                    Icon(Icons.tune, size: 13, color: AppColors.primary),
                    SizedBox(width: 3),
                    Text(
                      'Inspeksi File',
                      style: TextStyle(
                        fontFamily: 'Public Sans',
                        fontVariations: [FontVariation('wght', 500)],
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: _card(),
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: i.isEven
                          ? AppColors.surfaceContainerLow.withValues(alpha: 0.6)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 108,
                          child: Text(
                            rows[i].$1,
                            style: const TextStyle(
                              fontFamily: 'Public Sans',
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            rows[i].$2,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              color: AppColors.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _similarAssets() {
    final current = _asset;
    if (current == null) return const SizedBox.shrink();
    final category = current.category.trim().toLowerCase();
    final items = _catalog
        .where(
          (a) =>
              a.databaseId != current.databaseId &&
              a.category.trim().toLowerCase() == category,
        )
        .toList();
    if (items.isEmpty) return const SizedBox.shrink();

    double pointerStart = 0;
    double scrollStart = 0;

    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Aset Serupa', style: _sectionTitle),
                      const SizedBox(height: 1),
                      Text(
                        'Kategori ${current.category}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Public Sans',
                          fontSize: 10.5,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => MainTab.open(context, MainTab.explore),
                  child: const Text(
                    'Lihat Semua',
                    style: TextStyle(
                      fontFamily: 'Public Sans',
                      fontVariations: [FontVariation('wght', 600)],
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          MouseRegion(
            cursor: SystemMouseCursors.grab,
            child: Listener(
              onPointerDown: (event) {
                if (event.kind == PointerDeviceKind.mouse &&
                    event.buttons == kPrimaryButton) {
                  pointerStart = event.position.dx;
                  scrollStart = _similarScrollController.offset;
                }
              },
              onPointerMove: (event) {
                if (event.kind == PointerDeviceKind.mouse &&
                    event.buttons == kPrimaryButton) {
                  final max = _similarScrollController.position.maxScrollExtent;
                  _similarScrollController.jumpTo(
                    (scrollStart - (event.position.dx - pointerStart)).clamp(
                      0.0,
                      max,
                    ),
                  );
                }
              },
              child: SizedBox(
                height: 220,
                child: ListView.separated(
                  controller: _similarScrollController,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (context, i) =>
                      _HoverCard(child: _similarCard(items[i])),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _similarCard(CatalogAsset item) {
    return SizedBox(
      width: 165,
      child: Material(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(AppRouter.detail, extra: item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (item.hasModelPreview)
                      IgnorePointer(
                        child: ModelViewer(
                          src: resolveModelSource(item.modelSource ?? ""),
                          backgroundColor: AppColors.surfaceContainer,
                          autoRotate: true,
                          cameraControls: false,
                          disableZoom: true,
                          disablePan: true,
                          loading: Loading.eager,
                          debugLogging: false,
                          relatedCss:
                              'model-viewer{--poster-color:transparent;}',
                        ),
                      )
                    else if (item.previewUrl.isNotEmpty)
                      Image.network(
                        item.previewUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppColors.surfaceContainer,
                          child: const Icon(
                            Icons.view_in_ar,
                            size: 22,
                            color: AppColors.outline,
                          ),
                        ),
                      )
                    else
                      Container(
                        color: AppColors.surfaceContainer,
                        child: const Icon(
                          Icons.view_in_ar,
                          size: 22,
                          color: AppColors.outline,
                        ),
                      ),
                    Positioned(
                      top: 7,
                      left: 7,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLowest.withValues(
                            alpha: 0.9,
                          ),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          item.format,
                          style: const TextStyle(
                            fontFamily: 'Public Sans',
                            fontVariations: [FontVariation('wght', 700)],
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 8, 9, 9),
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
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.onSurface,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Public Sans',
                        fontSize: 9.5,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow.withValues(
                          alpha: 0.7,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.price,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontFamily: 'Noto Serif',
                                fontVariations: [FontVariation('wght', 700)],
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.onSurface,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.star,
                            size: 10,
                            color: AppColors.tertiary,
                          ),
                          const SizedBox(width: 1),
                          Text(
                            item.rating,
                            style: const TextStyle(
                              fontFamily: 'Public Sans',
                              fontVariations: [FontVariation('wght', 700)],
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.tertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /* ------------------------------- Bottom bar ------------------------------ */

  Widget _purchaseBar() {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.94),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 9, 16, 9),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'TOTAL INVESTASI',
                    style: TextStyle(
                      fontFamily: 'Public Sans',
                      fontVariations: [FontVariation('wght', 600)],
                      fontSize: 8.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.3,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    _asset?.price ?? '-',
                    style: const TextStyle(
                      fontFamily: 'Noto Serif',
                      fontVariations: [FontVariation('wght', 700)],
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: AppColors.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              AnimatedBuilder(
                animation: WishlistStore.instance,
                builder: (context, _) {
                  final saved =
                      _asset != null &&
                      WishlistStore.instance.contains(_asset!);
                  return GestureDetector(
                    onTap: _toggleWishlist,
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        saved ? Icons.favorite : Icons.favorite_border,
                        size: 19,
                        color: saved ? AppColors.error : AppColors.onSurface,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SizedBox(
                  height: 42,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, Color(0xFF3A6FD8)],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _buy,
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _owned
                                    ? Icons.inventory_2_outlined
                                    : Icons.shopping_bag,
                                size: 17,
                                color: AppColors.onPrimary,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _owned
                                    ? 'Lihat Aset Saya'
                                    : _asset?.isFree == true
                                    ? 'Unduh Gratis'
                                    : 'Beli Sekarang (${_asset?.price ?? '-'})',
                                style: const TextStyle(
                                  fontFamily: 'Public Sans',
                                  fontVariations: [FontVariation('wght', 700)],
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /* --------------------------------- Styles -------------------------------- */

  static const _sectionTitle = TextStyle(
    fontFamily: 'Noto Serif',
    fontVariations: [FontVariation('wght', 700)],
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.3,
    color: AppColors.onSurface,
  );

  static const _bodyMuted = TextStyle(
    fontSize: 12.5,
    height: 1.55,
    color: AppColors.onSurfaceVariant,
  );

  BoxDecoration _card() => BoxDecoration(
    color: AppColors.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(12),
    boxShadow: [
      BoxShadow(
        color: AppColors.onSurface.withValues(alpha: 0.05),
        blurRadius: 10,
        offset: const Offset(0, 3),
      ),
    ],
  );
}

class _HoverCard extends StatefulWidget {
  const _HoverCard({required this.child});
  final Widget child;

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.03 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
