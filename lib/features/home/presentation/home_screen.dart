import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/navigation/main_tab.dart';
import 'package:_3dmarket/core/data/asset_catalog.dart';
import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/core/data/uploaded_assets.dart';
import 'package:_3dmarket/core/utils/model_source.dart';
import 'package:_3dmarket/core/widgets/asset_card.dart';
import 'package:_3dmarket/core/widgets/buyer_app_bar.dart';
import 'package:_3dmarket/core/widgets/favorite_button.dart';
import 'package:_3dmarket/core/widgets/horizontal_drag_scroll.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:_3dmarket/features/admin/categories/data/admin_categories_repository.dart';
import 'package:_3dmarket/features/admin/banners/data/admin_banners_repository.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  List<CatalogAsset> _assets = const [];
  bool _loadingAssets = true;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
    UploadedAssets.instance.addListener(_onUploadsChanged);
    AdminCategories.instance.addListener(_onStoreChanged);
    AdminBanners.instance.addListener(_onStoreChanged);
    AdminBanners.instance.load();
    // Muat kepemilikan agar tombol "Beli" berganti ke "Lihat Aset Saya".
    PurchaseStore.hydrate();
  }

  void _onUploadsChanged() => _loadCatalog();
  void _onStoreChanged() => setState(() {});

  Future<void> _loadCatalog() async {
    final items = await AssetCatalog.load();
    if (mounted) {
      setState(() {
        _assets = items;
        _loadingAssets = false;
      });
    }
  }

  @override
  void dispose() {
    UploadedAssets.instance.removeListener(_onUploadsChanged);
    AdminCategories.instance.removeListener(_onStoreChanged);
    AdminBanners.instance.removeListener(_onStoreChanged);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const BuyerAppBar(section: 'BERANDA'),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildIntroduction(context),
            _buildPromoBanner(context),
            _buildCategories(context),
            _buildFeaturedCarousel(context),
            _buildLatestAssets(context),
            _buildCreatorBanner(context),
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildIntroduction(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: AppColors.tertiary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'EDISI KHUSUS 2026',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.tertiary,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Kurasi Aset 3D Terbaik untuk Blender',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Koleksi model berpresisi tinggi, siap pakai untuk rendering Cycles & EEVEE dengan standar editorial Alexandria.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoBanner(BuildContext context) {
    final banners = AdminBanners.instance.active
        .where((b) => b.target == 'Beranda')
        .toList();
    if (banners.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 220,
      child: PageView.builder(
        itemCount: banners.length,
        itemBuilder: (context, index) {
          final banner = banners[index];
          return _HoverCard(
            child: Container(
              margin: const EdgeInsets.all(20),
              height: 220,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                image: banner.imageUrl != null
                    ? DecorationImage(
                        image: NetworkImage(banner.imageUrl!),
                        fit: BoxFit.cover,
                      )
                    : null,
                color: banner.imageUrl == null ? AppColors.primary : null,
              ),
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          AppColors.onPrimaryFixed.withValues(alpha: 0.95),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    left: 14,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.tertiaryFixed,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome,
                            size: 14,
                            color: AppColors.onTertiaryFixed,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            banner.dateRange.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.onTertiaryFixed,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 14,
                    left: 14,
                    right: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'SPOTLIGHT KURATOR',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryFixed,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          banner.title,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        if (banner.note.isNotEmpty)
                          Text(
                            banner.note,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white70,
                            ),
                          ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              banner.target,
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white54,
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () => context.push(AppRouter.detail),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                              child: const Text('Lihat Aset'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildCategories(BuildContext context) {
    final categories = AdminCategories.instance.active;
    final totalModels = categories.fold<int>(
      0,
      (sum, category) => sum + category.modelCount,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 12, 12),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 14,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'KATEGORI ARSIP',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: AppColors.secondary,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () => context.go(AppRouter.explore),
                borderRadius: BorderRadius.circular(999),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Row(
                    children: [
                      Text(
                        'Indeks Penuh',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_ios,
                        size: 10,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        HorizontalDragScroll(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              _ArchiveChip(
                icon: Icons.grid_view_rounded,
                label: 'Semua',
                count: totalModels,
                selected: true,
                onTap: () => context.go(AppRouter.explore),
              ),
              for (final category in categories) ...[
                const SizedBox(width: 10),
                _ArchiveChip(
                  icon: category.icon,
                  label: category.name,
                  count: category.modelCount,
                  selected: false,
                  onTap: () => context.go(AppRouter.explore),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _buildFeaturedCarousel(BuildContext context) {
    // Data diambil dari katalog aset (isi folder assets/models/characters).
    final featured = _assets.take(6).toList();
    final kuratorAssets = featured
        .map(
          (asset) => AssetCard(
            title: asset.title,
            price: asset.price,
            imageUrl: asset.previewUrl,
            rating: asset.rating,
            downloads: asset.downloads,
            format: asset.format,
            isFree: asset.isFree,
            modelPath: asset.modelSource,
            category: asset.subtitle,
            asset: asset,
            onTap: () => context.push(AppRouter.detail, extra: asset),
          ),
        )
        .toList();

    void scrollBy(double offset) {
      _scrollController.animateTo(
        (_scrollController.offset + offset).clamp(
          0.0,
          _scrollController.position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pilihan Kurator Utama',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Model pilihan dengan topologi bersih dan material Cycles.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                children: [
                  _scrollBtn(Icons.chevron_left, () => scrollBy(-296)),
                  const SizedBox(width: 6),
                  _scrollBtn(Icons.chevron_right, () => scrollBy(296)),
                  const SizedBox(width: 10),
                  const Icon(
                    Icons.verified,
                    color: AppColors.tertiary,
                    size: 20,
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(
          height: 340,
          child: _dragCarousel(
            _scrollController,
            kuratorAssets.map<Widget>((a) => _HoverCard(child: a)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _scrollBtn(IconData icon, VoidCallback onTap) {
    return Material(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(icon, size: 18, color: AppColors.onSurface),
        ),
      ),
    );
  }

  Widget _dragCarousel(ScrollController controller, List<Widget> items) {
    double pointerStart = 0;
    double scrollStart = 0;
    return MouseRegion(
      cursor: SystemMouseCursors.grab,
      child: Listener(
        onPointerDown: (event) {
          if (event.kind == PointerDeviceKind.mouse &&
              event.buttons == kPrimaryButton) {
            pointerStart = event.position.dx;
            scrollStart = controller.offset;
          }
        },
        onPointerMove: (event) {
          if (event.kind == PointerDeviceKind.mouse &&
              event.buttons == kPrimaryButton) {
            final max = controller.position.maxScrollExtent;
            controller.jumpTo(
              (scrollStart - (event.position.dx - pointerStart)).clamp(
                0.0,
                max,
              ),
            );
          }
        },
        child: SingleChildScrollView(
          controller: controller,
          scrollDirection: Axis.horizontal,
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              for (int i = 0; i < items.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                items[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLatestAssets(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Aset Rilis Terbaru',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Ditambahkan minggu ini untuk kebutuhan produksi terkini.',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => MainTab.open(context, MainTab.explore),
                child: const Row(
                  children: [
                    Text(
                      'Lihat Semua',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loadingAssets)
            const Center(child: CircularProgressIndicator())
          else if (_assets.isEmpty)
            const Center(child: Text('Tidak ada aset ditemukan.'))
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _assets.length > 4 ? 4 : _assets.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.72,
              ),
              itemBuilder: (context, index) {
                final asset = _assets[index];
                return _HoverCard(child: _buildSmallCard(asset));
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSmallCard(CatalogAsset asset) {
    final title = asset.title;
    final price = asset.price;
    final isFree = asset.isFree;
    final format = asset.format;
    return GestureDetector(
      onTap: () => context.push(AppRouter.detail, extra: asset),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 4,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(12),
                    ),
                    child: asset.hasModelPreview
                        ? IgnorePointer(
                            child: ModelViewer(
                              src: resolveModelSource(asset.assetKey),
                              backgroundColor: AppColors.surfaceContainerLow,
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
                        : asset.previewUrl.isNotEmpty
                        ? Image.network(
                            asset.previewUrl,
                            height: double.infinity,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppColors.surfaceContainerLow,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.image,
                                size: 34,
                                color: AppColors.outline,
                              ),
                            ),
                          )
                        : Image.asset(
                            'assets/images/onboarding_hero.png',
                            height: double.infinity,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppColors.surfaceContainerLow,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.view_in_ar,
                                size: 34,
                                color: AppColors.outline,
                              ),
                            ),
                          ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: FavoriteButton(asset: asset, size: 30),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: AppColors.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        price,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: isFree
                              ? AppColors.tertiary
                              : AppColors.primary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          format,
                          style: const TextStyle(
                            fontSize: 9,
                            color: AppColors.secondary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreatorBanner(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: AppColors.primaryFixed,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.verified, color: AppColors.primary),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Gabung Studio Kreator',
                  style: TextStyle(
                    fontFamily: 'Noto Serif',
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Jual aset Blender Anda ke ribuan artist 3D global.',
                  style: TextStyle(fontSize: 11, color: AppColors.secondary),
                ),
              ],
            ),
          ),
          ElevatedButton(
            onPressed: () => context.push(AppRouter.admin),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.onSurface,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              minimumSize: const Size(0, 36),
            ),
            child: const Text('Studio', style: TextStyle(fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

class _HoverCard extends StatefulWidget {
  const _HoverCard({required this.child});
  final Widget child;

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

/// Badge kategori arsip: ikon berwarna, nama kategori, dan jumlah model.
/// Versi terpilih memakai gradien biru dengan bayangan lembut.
class _ArchiveChip extends StatelessWidget {
  const _ArchiveChip({
    required this.icon,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.onPrimary : AppColors.onSurface;
    final secondary = selected ? Colors.white70 : AppColors.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.fromLTRB(10, 9, 16, 9),
        decoration: BoxDecoration(
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.primary, Color(0xFF2259BF)],
                )
              : null,
          color: selected ? null : AppColors.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? Colors.white.withValues(alpha: 0.14)
                : AppColors.outline.withValues(alpha: 0.16),
          ),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? AppColors.primary.withValues(alpha: 0.28)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: selected ? 14 : 6,
              offset: Offset(0, selected ? 6 : 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.16)
                    : AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected ? AppColors.onPrimary : AppColors.primary,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    height: 1.15,
                    color: foreground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '$count model',
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    height: 1.15,
                    color: secondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HoverCardState extends State<_HoverCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered ? 1.02 : 1.0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}
