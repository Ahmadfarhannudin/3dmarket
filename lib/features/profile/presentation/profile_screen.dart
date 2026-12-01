import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/widgets/buyer_app_bar.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/features/auth/domain/auth_session.dart';
import 'package:_3dmarket/features/wishlist/domain/wishlist_state.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _autoExtract = true;

  bool _loading = true;
  String? _loadError;
  Map<String, dynamic>? _profile;
  List<Map<String, dynamic>> _orders = [];
  int _wishlistCount = 0;
  int _unreadNotifications = 0;
  int _ownedAssets = 0;
  int _investment = 0;

  bool _uploadingAvatar = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  /// Memuat profil pengguna dan seluruh statistiknya dari database.
  Future<void> _loadProfile() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final profile = await SupabaseService.instance.getProfile();
      final orders = await SupabaseService.instance.getMyOrders();
      final wishlist = await SupabaseService.instance.getWishlist();
      final notifications = await SupabaseService.instance.getNotifications();

      var ownedAssets = 0;
      var investment = 0;
      for (final order in orders) {
        if (order['status']?.toString() != 'paid') continue;
        final items = (order['order_items'] as List?) ?? const [];
        ownedAssets += items.length;
        investment += (order['total'] as num?)?.toInt() ?? 0;
      }

      if (!mounted) return;
      setState(() {
        _profile = profile;
        _orders = orders;
        _wishlistCount = wishlist.length;
        _unreadNotifications = notifications
            .where((n) => n['read'] != true)
            .length;
        _ownedAssets = ownedAssets;
        _investment = investment;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Gagal memuat profil dari database.';
        _loading = false;
      });
    }
  }

  Future<void> _pickAvatar() async {
    if (_uploadingAvatar) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (file == null) return;
    if (!mounted) return;
    setState(() => _uploadingAvatar = true);
    try {
      final bytes = await file.readAsBytes();
      final contentType = file.mimeType ?? 'image/jpeg';
      final url = await SupabaseService.instance.uploadAvatar(
        bytes: bytes,
        fileName: file.name,
        contentType: contentType,
      );
      if (!mounted) return;
      setState(() {
        if (_profile != null) _profile!['avatar_url'] = url;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Gagal mengubah foto profil: $e')));
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  String get _name => _profile?['name']?.toString().trim() ?? '';
  String get _email => _profile?['email']?.toString().trim() ?? '';
  String get _roleCode =>
      (_profile?['role']?.toString() ?? 'buyer').toLowerCase();
  String get _studio => _profile?['studio']?.toString().trim() ?? '';
  String get _avatarUrl => _profile?['avatar_url']?.toString().trim() ?? '';

  String get _roleLabel => switch (_roleCode) {
    'admin' => 'ADMIN',
    'creator' => 'KREATOR',
    _ => 'PEMBELI',
  };

  String get _roleDescription => switch (_roleCode) {
    'admin' => 'Administrator Studio',
    'creator' => 'Kreator Aset 3D',
    _ => 'Pembeli Lisensi',
  };

  String get _joinedLabel {
    final raw = _profile?['joined']?.toString() ?? '';
    final date =
        DateTime.tryParse(raw) ??
        DateTime.tryParse(_profile?['created_at']?.toString() ?? '');
    if (date == null) return _roleDescription;
    const months = [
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
    return '$_roleDescription · Anggota sejak '
        '${months[date.month - 1]} ${date.year}';
  }

  String get _initials {
    final source = _name.isEmpty ? _email : _name;
    final letters = source
        .replaceAll(RegExp(r'[^A-Za-z ]'), '')
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return letters.isEmpty ? '?' : letters;
  }

  static String _compactRupiah(int value) {
    if (value <= 0) return 'Rp 0';
    if (value >= 1000000000) {
      return 'Rp ${(value / 1000000000).toStringAsFixed(1).replaceAll('.', ',')} M';
    }
    if (value >= 1000000) {
      return 'Rp ${(value / 1000000).toStringAsFixed(1).replaceAll('.', ',')} Jt';
    }
    if (value >= 1000) {
      return 'Rp ${(value / 1000).toStringAsFixed(0)} Rb';
    }
    return 'Rp $value';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: const BuyerAppBar(section: 'PROFIL'),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_loadError != null || _profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.person_off_outlined,
                size: 42,
                color: AppColors.secondary,
              ),
              const SizedBox(height: 12),
              Text(
                _loadError ?? 'Profil pengguna tidak ditemukan.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadProfile,
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _loadProfile,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _heroCard(context),
          _sectionHeader('Aktivitas & Pembelian', 'Histori Arsip'),
          _activityCard(context),
          _sectionHeader('Preferensi Blender & Workflow', 'Pipeline'),
          _preferencesCard(context),
          _sectionHeader('Dukungan & Ketentuan Legal', 'Kurasi Etis'),
          _legalCard(context),
          _logoutButton(context),
          const SizedBox(height: 16),
          const _VersionNote(),
        ],
      ),
    );
  }

  Widget _heroCard(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Stack(
            children: [
              Positioned(
                right: -18,
                bottom: -30,
                child: IgnorePointer(
                  child: Icon(
                    Icons.view_in_ar,
                    size: 130,
                    color: AppColors.onSurface.withValues(alpha: 0.05),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: _pickAvatar,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        CircleAvatar(
                          radius: 36,
                          backgroundColor: AppColors.surfaceContainerHigh,
                          onBackgroundImageError: _avatarUrl.isEmpty
                              ? null
                              : (_, _) {},
                          backgroundImage: _avatarUrl.isEmpty
                              ? null
                              : NetworkImage(_avatarUrl),
                          child: _avatarUrl.isEmpty
                              ? Text(
                                  _initials,
                                  style: const TextStyle(
                                    fontFamily: 'Noto Serif',
                                    fontSize: 22,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                )
                              : null,
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.verified,
                              size: 13,
                              color: AppColors.onPrimary,
                            ),
                          ),
                        ),
                        Positioned(
                          left: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: AppColors.onSurface.withValues(alpha: 0.7),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              size: 13,
                              color: AppColors.onPrimary,
                            ),
                          ),
                        ),
                        if (_uploadingAvatar)
                          Positioned.fill(
                            child: ClipOval(
                              child: Container(
                                color: AppColors.onSurface.withValues(
                                  alpha: 0.35,
                                ),
                                alignment: Alignment.center,
                                child: const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                _name.isEmpty ? _email : _name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Noto Serif',
                                  fontVariations: [FontVariation('wght', 600)],
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  color: AppColors.onSurface,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.tertiaryFixed,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                _roleLabel,
                                style: const TextStyle(
                                  fontFamily: 'Public Sans',
                                  fontVariations: [FontVariation('wght', 700)],
                                  fontSize: 9,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1,
                                  height: 1.2,
                                  color: AppColors.onTertiaryFixed,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _studio.isEmpty
                              ? _joinedLabel
                              : '$_studio · $_joinedLabel',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            height: 1.4,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.mail_outline,
                              size: 14,
                              color: AppColors.secondary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                _email.isEmpty ? '—' : _email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.secondary,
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
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                _Metric('$_ownedAssets', 'Aset Koleksi', AppColors.primary),
                const _MetricDivider(),
                _Metric('${_orders.length}', 'Transaksi', AppColors.onSurface),
                const _MetricDivider(),
                _Metric(
                  _compactRupiah(_investment),
                  'Investasi',
                  AppColors.tertiary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, String trailing) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontFamily: 'Noto Serif',
                fontVariations: [FontVariation('wght', 600)],
                fontSize: 14,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                color: AppColors.onSurface,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            trailing.toUpperCase(),
            style: const TextStyle(
              fontFamily: 'Public Sans',
              fontVariations: [FontVariation('wght', 500)],
              fontSize: 10,
              fontWeight: FontWeight.w500,
              letterSpacing: 1,
              color: AppColors.secondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _card({required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: AppColors.onSurface.withValues(alpha: 0.05),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(children: children),
    );
  }

  Widget _activityCard(BuildContext context) {
    return _card(
      children: [
        _MenuRow(
          icon: Icons.receipt_long,
          title: 'Riwayat Transaksi',
          subtitle: 'Faktur & tanda terima digital',
          trailing: _Chip('${_orders.length} Pesanan'),
          onTap: () => context.go(AppRouter.profileTransactionHistory),
        ),
        _MenuRow(
          icon: Icons.update,
          title: 'Notifikasi & Update Model',
          subtitle: 'Pembaruan file mesh .blend',
          highlighted: true,
          trailing: _Chip(
            _unreadNotifications == 0
                ? 'Tidak ada baru'
                : '$_unreadNotifications Baru',
            emphasized: _unreadNotifications > 0,
          ),
          onTap: () {
            context.push(AppRouter.notifications).then((_) {
              if (mounted) _loadProfile();
            });
          },
        ),
        _MenuRow(
          icon: Icons.bookmark,
          iconColor: AppColors.tertiary,
          title: 'Koleksi Favorit & Wishlist',
          subtitle: 'Aset 3D siap diakuisisi',
          trailing: Text(
            '$_wishlistCount Disimpan',
            style: const TextStyle(
              fontFamily: 'Public Sans',
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: AppColors.secondary,
            ),
          ),
          onTap: () => context.go(AppRouter.profileWishlist),
        ),
      ],
    );
  }

  Widget _preferencesCard(BuildContext context) {
    return _card(
      children: [
        _MenuRow(
          icon: Icons.view_in_ar_outlined,
          muted: true,
          title: 'Target Versi Blender',
          subtitle: 'Kompatibilitas geometri & node',
          trailing: const _Chip('Blender 4.2 LTS'),
          showChevron: false,
          onTap: null,
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        ),
        _MenuRow(
          icon: Icons.wb_iridescent,
          muted: true,
          title: 'Render Engine Utama',
          subtitle: 'Shader PBR siap render',
          trailing: const _Chip('Cycles GPU & EEVEE Next'),
          showChevron: false,
          onTap: null,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              _IconBox(icon: Icons.folder_zip, muted: true),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ekstrak Otomatis File .ZIP',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: AppColors.onSurface,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Simpan langsung ke folder Library',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.3,
                        color: AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                value: _autoExtract,
                activeThumbColor: AppColors.onPrimary,
                activeTrackColor: AppColors.primary,
                inactiveThumbColor: AppColors.surfaceContainerLowest,
                inactiveTrackColor: AppColors.surfaceContainerHighest,
                onChanged: (v) => setState(() => _autoExtract = v),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _legalCard(BuildContext context) {
    void notify(String message) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    return _card(
      children: [
        _MenuRow(
          icon: Icons.gavel,
          muted: true,
          title: 'Panduan Lisensi Standard & Extended',
          trailing: const Icon(
            Icons.arrow_outward,
            size: 16,
            color: AppColors.outline,
          ),
          showChevron: false,
          onTap: () => notify('Membuka panduan lisensi Standard & Extended.'),
        ),
        _MenuRow(
          icon: Icons.forum,
          muted: true,
          title: 'Pusat Bantuan & Komunitas Discord 3DMARKET',
          trailing: const Icon(
            Icons.arrow_outward,
            size: 16,
            color: AppColors.outline,
          ),
          showChevron: false,
          onTap: () => notify('Membuka pusat bantuan & Discord 3DMARKET.'),
        ),
        _MenuRow(
          icon: Icons.flag,
          muted: true,
          title: 'Laporkan Masalah Topologi Aset (N-Gons / UV)',
          trailing: const Icon(
            Icons.chevron_right,
            size: 18,
            color: AppColors.outline,
          ),
          onTap: () => notify('Form laporan topologi aset dibuka.'),
        ),
      ],
    );
  }

  Widget _logoutButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
      child: SizedBox(
        height: 48,
        child: TextButton.icon(
          onPressed: () async {
            try {
              await SupabaseService.instance.signOut();
            } catch (_) {
              // Tetap akhiri sesi lokal walau jaringan bermasalah.
            }
            AuthSession.instance.signOut();
            WishlistStore.instance.clear();
            PurchaseStore.instance.clear();
            if (context.mounted) context.go(AppRouter.login);
          },
          style: TextButton.styleFrom(
            backgroundColor: AppColors.errorContainer.withValues(alpha: 0.40),
            foregroundColor: AppColors.error,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            overlayColor: AppColors.error.withValues(alpha: 0.10),
          ),
          icon: const Icon(Icons.logout, size: 18),
          label: const Text(
            'KELUAR AKUN (LOGOUT)',
            style: TextStyle(
              fontFamily: 'Public Sans',
              fontVariations: [FontVariation('wght', 600)],
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/* -------------------------------------------------------------------------- */

class _Metric extends StatelessWidget {
  const _Metric(this.value, this.label, this.color);

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontFamily: 'Noto Serif',
              fontVariations: const [FontVariation('wght', 700)],
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label.toUpperCase(),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Public Sans',
              fontSize: 9.5,
              letterSpacing: 0.8,
              color: AppColors.secondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricDivider extends StatelessWidget {
  const _MetricDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 28,
      color: AppColors.outline.withValues(alpha: 0.20),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({
    required this.icon,
    this.color = AppColors.primary,
    this.muted = false,
  });

  final IconData icon;
  final Color color;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(
        icon,
        size: 19,
        color: muted ? AppColors.onSurfaceVariant : color,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.emphasized = false});

  final String text;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: emphasized ? AppColors.primary : AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Public Sans',
          fontVariations: [FontVariation('wght', emphasized ? 600 : 500)],
          fontSize: emphasized ? 9.5 : 10.5,
          fontWeight: emphasized ? FontWeight.w600 : FontWeight.w500,
          height: 1.3,
          color: emphasized ? AppColors.onPrimary : AppColors.secondary,
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.iconColor = AppColors.primary,
    this.muted = false,
    this.highlighted = false,
    this.showChevron = true,
    this.padding = const EdgeInsets.all(14),
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final Color iconColor;
  final bool muted;
  final bool highlighted;
  final bool showChevron;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: highlighted ? AppColors.surfaceContainerLow : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: padding,
          child: Row(
            children: [
              _IconBox(icon: icon, color: iconColor, muted: muted),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        height: 1.35,
                        color: AppColors.onSurface,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (showChevron) ...[
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right,
                  size: 18,
                  color: AppColors.outline,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _VersionNote extends StatelessWidget {
  const _VersionNote();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: const [
        Text(
          '3DMARKET 3D Mobile v1.4.0 (Build 2026.11)',
          style: TextStyle(
            fontFamily: 'Noto Serif',
            fontStyle: FontStyle.italic,
            fontSize: 11,
            color: AppColors.secondary,
          ),
        ),
        SizedBox(height: 2),
        Text(
          'ALEXANDRIA EDITORIAL THEME',
          style: TextStyle(
            fontFamily: 'Public Sans',
            fontSize: 9.5,
            letterSpacing: 1.6,
            color: AppColors.outline,
          ),
        ),
      ],
    );
  }
}
