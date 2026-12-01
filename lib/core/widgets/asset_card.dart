import 'package:flutter/material.dart';
import 'package:model_viewer_plus/model_viewer_plus.dart';

import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/data/asset_catalog.dart';
import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/core/navigation/main_tab.dart';
import 'package:_3dmarket/core/utils/model_source.dart';
import 'package:_3dmarket/core/widgets/favorite_button.dart';

class AssetCard extends StatelessWidget {
  final String title;
  final String price;
  final String imageUrl;
  final String rating;
  final String downloads;
  final String format;
  final bool isFree;
  final VoidCallback? onTap;
  final bool isLocalImage;
  final bool isGlbModel;

  /// Jika diisi, kartu menampilkan preview 3D interaktif (file .glb)
  /// dari asset lokal, bukan gambar statis.
  final String? modelPath;

  /// Label kategori yang ditampilkan di bawah judul (opsional).
  final String? category;

  /// Bila diisi, kartu menampilkan tombol simpan ke wishlist.
  final CatalogAsset? asset;

  /// Kartu di dalam grid tidak boleh membawa lebar tetap.
  final bool expandWidth;

  const AssetCard({
    super.key,
    required this.title,
    required this.price,
    required this.imageUrl,
    required this.rating,
    required this.downloads,
    this.format = '.blend',
    this.isFree = false,
    this.onTap,
    this.isLocalImage = false,
    this.isGlbModel = false,
    this.modelPath,
    this.category,
    this.asset,
    this.expandWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: expandWidth ? double.infinity : 280,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxH = constraints.hasBoundedHeight && constraints.maxHeight > 0
              ? constraints.maxHeight
              : 340.0;
          final previewHeight = (maxH * 0.48).clamp(110.0, 160.0);
          return SizedBox(
            height: maxH,
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              elevation: 2,
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(16),
                        ),
                        child: _buildPreview(previewHeight),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildBadge(
                              format,
                              AppColors.primary,
                              Colors.white,
                            ),
                            if (isFree) ...[
                              const SizedBox(width: 4),
                              _buildBadge(
                                'GRATIS',
                                AppColors.tertiaryFixed,
                                AppColors.onTertiaryFixed,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (asset != null)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: FavoriteButton(asset: asset!),
                        ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.star,
                                    color: AppColors.tertiary,
                                    size: 13,
                                  ),
                                  const SizedBox(width: 2),
                                  Text(
                                    rating,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.tertiary,
                                    ),
                                  ),
                                ],
                              ),
                              Flexible(
                                child: Text(
                                  '$downloads downloads',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.onSurface,
                            ),
                          ),
                          if (category != null) ...[
                            const SizedBox(height: 1),
                            Text(
                              category!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.onSurfaceVariant,
                              ),
                            ),
                          ],
                          const Spacer(),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceContainerLow,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Text(
                                        'HARGA LISENSI',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 8.5,
                                          color: AppColors.secondary,
                                        ),
                                      ),
                                      Text(
                                        price,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: isFree
                                              ? AppColors.tertiary
                                              : AppColors.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                AnimatedBuilder(
                                  animation: PurchaseStore.instance,
                                  builder: (context, _) {
                                    final owned = PurchaseStore.instance
                                        .ownsAsset(asset?.databaseId);
                                    return ElevatedButton(
                                      onPressed: owned
                                          ? () => MainTab.open(
                                              context,
                                              MainTab.myAssets,
                                            )
                                          : onTap,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: owned || !isFree
                                            ? AppColors.primary
                                            : AppColors.surfaceContainerHighest,
                                        foregroundColor: owned || !isFree
                                            ? AppColors.onPrimary
                                            : AppColors.primary,
                                        elevation: 0,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        minimumSize: const Size(0, 26),
                                        maximumSize: const Size(80, 26),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                        ),
                                      ),
                                      child: Text(
                                        owned
                                            ? 'Aset Saya'
                                            : isFree
                                            ? 'Unduh'
                                            : 'Beli',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildPreview(double previewHeight) {
    // Prioritas tertinggi: preview 3D interaktif dari file GLB.
    if (modelPath != null && modelPath!.isNotEmpty) {
      return SizedBox(
        height: previewHeight,
        width: double.infinity,
        child: IgnorePointer(
          // Agar scroll halaman tidak terganggu oleh WebView di dalam kartu.
          child: ModelViewer(
            src: resolveModelSource(modelPath!),
            backgroundColor: AppColors.surfaceContainerLow,
            autoRotate: true,
            cameraControls: false,
            disableZoom: true,
            disablePan: true,
            loading: Loading.eager,
            debugLogging: false,
            relatedCss: 'model-viewer{--poster-color:transparent;}',
          ),
        ),
      );
    }

    // Foto dari database (kolom image_url Supabase Storage) bila preview
    // 3D tidak tersedia. Tetap pakai placeholder bila URL kosong/gagal.
    if (imageUrl.isNotEmpty) {
      return Image.network(
        imageUrl,
        height: previewHeight,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _AssetImageFallback(height: previewHeight),
      );
    }

    // Fallback terakhir: gambar bawaan aplikasi.
    return Image.asset(
      'assets/images/onboarding_hero.png',
      height: previewHeight,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _AssetImageFallback(height: previewHeight),
    );
  }

  Widget _buildBadge(String text, Color bgColor, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _AssetImageFallback extends StatelessWidget {
  const _AssetImageFallback({this.height = 160});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: double.infinity,
      color: AppColors.surfaceContainerLow,
      alignment: Alignment.center,
      child: const Icon(Icons.view_in_ar, size: 34, color: AppColors.outline),
    );
  }
}
