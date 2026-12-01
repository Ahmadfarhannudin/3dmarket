import 'package:_3dmarket/services/supabase_service.dart';

/// Satu entri model 3D yang dibaca dari tabel `assets` Supabase.
///
/// Katalog produk sepenuhnya memakai data database; model bawaan lokal
/// (manifest asset seperti grumman f-14) tidak lagi dicampur ke daftar.
class CatalogAsset {
  const CatalogAsset({
    required this.assetKey,
    this.databaseId,
    required this.fileName,
    required this.title,
    required this.category,
    required this.format,
    required this.isFree,
    required this.price,
    required this.rating,
    required this.downloads,
    this.creator = 'Studio 3DMarket',
    this.description = '',
    this.sizeLabel = '—',
    this.quads = '',
    this.dcc = '',
    this.texture = '',
    this.tags = const [],
    this.isUploaded = false,
    this.previewUrl = '',
  });

  /// URL model 3D permanen (kolom `model_url`, hasil unggah ke Supabase
  /// Storage). Jatuh ke id baris bila URL kosong, agar entri tetap unik.
  final String assetKey;

  /// UUID baris `assets`, dipakai sebagai foreign key wishlist/order.
  final String? databaseId;

  /// Nama file tanpa path, mis. `grumman_f-14_tomcat_fighter_jet.glb`.
  final String fileName;

  /// Judul dari database.
  final String title;

  /// Kategori dari database.
  final String category;

  /// Ekstensi file termasuk titik, mis. `.glb`.
  final String format;

  final bool isFree;
  final String price;
  final String rating;
  final String downloads;

  /// Nama studio/kreator yang tampil di halaman detail pembeli.
  final String creator;

  /// Deskripsi editorial dari formulir unggah admin (boleh kosong).
  final String description;

  /// Ukuran berkas hasil unggah, mis. `32.4 MB`.
  final String sizeLabel;

  /// Jumlah geometri dari database, mis. `24.500 quads`.
  final String quads;

  /// DCC / versi Blender dari database.
  final String dcc;

  /// Resolusi tekstur dari database.
  final String texture;

  /// Tag aset dari database.
  final List<String> tags;

  /// True bila entri berasal dari unggahan admin pada sesi ini.
  final bool isUploaded;

  /// Foto preview (kolom `image_url`) yang diunggah admin ke storage.
  /// Dipakai kartu saat preview 3D tidak tersedia.
  final String previewUrl;

  String get subtitle =>
      '$category • ${format.replaceAll('.', '').toUpperCase()}';

  /// URL model hanya valid bila berupa URL jaringan permanen,
  /// bukan id baris database.
  bool get hasModelUrl =>
      assetKey.startsWith('http://') ||
      assetKey.startsWith('https://') ||
      assetKey.startsWith('blob:');

  /// Preview 3D hanya tersedia untuk berkas `.glb` yang punya URL model.
  bool get hasModelPreview =>
      hasModelUrl && fileName.toLowerCase().endsWith('.glb');

  /// URL model 3D untuk [ModelViewer]/download, null bila tidak ada.
  String? get modelSource => hasModelUrl ? assetKey : null;
}

/// Membaca daftar produk **hanya** dari tabel `assets` Supabase.
class AssetCatalog {
  AssetCatalog._();

  static Future<List<CatalogAsset>> load() async {
    List<CatalogAsset> remote = [];
    try {
      final dbAssets = await SupabaseService.instance.getAssets();
      remote = dbAssets.map((row) {
        final priceVal = (row['price'] as num?)?.toInt() ?? 0;
        final isFree = row['is_free'] == true || priceVal == 0;
        final modelUrl = row['model_url']?.toString() ?? '';
        final imgUrl = row['image_url']?.toString() ?? '';
        return CatalogAsset(
          assetKey: modelUrl.isNotEmpty
              ? modelUrl
              : (row['id']?.toString() ?? ''),
          databaseId: row['id']?.toString(),
          fileName: row['file_name']?.toString() ?? '',
          title: row['title']?.toString() ?? 'Tanpa Judul',
          category: row['category']?.toString() ?? 'Umum',
          format: row['format']?.toString() ?? '.glb',
          isFree: isFree,
          price: isFree ? 'GRATIS' : 'Rp ${priceVal ~/ 1000}.000',
          rating: (row['rating'] as num?)?.toStringAsFixed(1) ?? '4.9',
          downloads: row['downloads']?.toString() ?? '0',
          creator: row['creator']?.toString() ?? 'Studio 3DMarket',
          description: row['description']?.toString() ?? '',
          sizeLabel: row['size_label']?.toString() ?? '—',
          quads: row['quads']?.toString() ?? '',
          dcc: row['dcc']?.toString() ?? '',
          texture: row['texture']?.toString() ?? '',
          tags: List<String>.from(row['tags'] ?? const []),
          isUploaded: false,
          previewUrl: imgUrl,
        );
      }).toList();
    } catch (_) {
      // Supabase offline or error
    }
    return remote;
  }
}
