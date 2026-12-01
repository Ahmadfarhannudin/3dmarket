import 'package:flutter/material.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/features/notifications/domain/app_notification.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<AppNotification> _notifications = [];
  NotificationType? _selectedType;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final rows = await SupabaseService.instance.getNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = rows.map(AppNotification.fromMap).toList();
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal memuat notifikasi dari database.';
        _loading = false;
      });
    }
  }

  List<AppNotification> get _visible {
    final type = _selectedType;
    if (type == null) return _notifications;
    return _notifications.where((n) => n.type == type).toList();
  }

  int get _unreadCount => _notifications.where((n) => !n.read).length;

  int _countFor(NotificationType? type) {
    if (type == null) return _notifications.length;
    return _notifications.where((n) => n.type == type).length;
  }

  Future<void> _markAllRead() async {
    if (_unreadCount == 0) {
      _toast('Semua notifikasi sudah dibaca.');
      return;
    }
    try {
      await SupabaseService.instance.markAllNotificationsRead();
    } catch (_) {
      // Tetap perbarui state lokal walau jaringan bermasalah.
    }
    if (!mounted) return;
    setState(() {
      _notifications = _notifications
          .map((n) => n.read ? n : n.copyWith(read: true))
          .toList();
    });
    _toast('Semua notifikasi ditandai dibaca.');
  }

  Future<void> _markRead(AppNotification notification) async {
    if (notification.read) return;
    setState(() {
      _notifications = _notifications
          .map((n) => n.id == notification.id ? n.copyWith(read: true) : n)
          .toList();
    });
    try {
      await SupabaseService.instance.markNotificationRead(notification.id);
    } catch (_) {
      // Status baca lokal tetap dipakai; database dicoba lagi saat refresh.
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  /// Map notification type -> (icon, background color, label color).
  static ({IconData icon, Color bg, Color labelColor}) _typeStyle(
    NotificationType type,
  ) {
    switch (type) {
      case NotificationType.order:
        return (
          icon: Icons.verified_outlined,
          bg: AppColors.primaryFixed,
          labelColor: AppColors.secondary,
        );
      case NotificationType.catalog:
        return (
          icon: Icons.published_with_changes,
          bg: AppColors.primaryFixed,
          labelColor: AppColors.primary,
        );
      case NotificationType.system:
        return (
          icon: Icons.settings_outlined,
          bg: AppColors.surfaceContainerHighest,
          labelColor: AppColors.secondary,
        );
      case NotificationType.info:
        return (
          icon: Icons.auto_awesome_outlined,
          bg: AppColors.tertiaryFixed,
          labelColor: AppColors.tertiary,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface.withValues(alpha: 0.94),
        elevation: 0,
        scrolledUnderElevation: 0.5,
        leading: IconButton(
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
        ),
        title: const Text(
          'Notifikasi',
          style: TextStyle(
            fontFamily: 'Noto Serif',
            fontVariations: [FontVariation('wght', 700)],
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            onPressed: _loadNotifications,
            tooltip: 'Muat ulang',
            icon: const Icon(Icons.refresh, size: 20),
          ),
          Container(
            margin: const EdgeInsets.only(right: 12),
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
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return _messageState(
        icon: Icons.cloud_off_outlined,
        title: 'Notifikasi tidak dapat dimuat',
        message: _error!,
        actionLabel: 'Coba lagi',
        onAction: _loadNotifications,
      );
    }
    if (_notifications.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadNotifications,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.6,
              child: _messageState(
                icon: Icons.notifications_none,
                title: 'Belum ada notifikasi',
                message:
                    'Notifikasi akan muncul setelah ada aktivitas pembelian, '
                    'pembaruan aset, atau pengumuman dari 3DMARKET.',
                actionLabel: 'Muat ulang',
                onAction: _loadNotifications,
              ),
            ),
          ],
        ),
      );
    }

    final visible = _visible;
    return RefreshIndicator(
      onRefresh: _loadNotifications,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
        children: [
          _headerRow(),
          const SizedBox(height: 14),
          _filterChips(),
          const SizedBox(height: 18),
          _sectionHeader('NOTIFIKASI', '${visible.length} item'),
          const SizedBox(height: 12),
          if (visible.isEmpty)
            _emptyFilterState()
          else
            for (var i = 0; i < visible.length; i++) ...[
              _notificationCard(visible[i]),
              if (i < visible.length - 1) const SizedBox(height: 12),
            ],
          const SizedBox(height: 20),
          _readNotice(),
        ],
      ),
    );
  }

  Widget _headerRow() {
    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            color: AppColors.primary,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        const Text(
          'ARSIP AKTIVITAS',
          style: TextStyle(
            fontFamily: 'Public Sans',
            fontVariations: [FontVariation('wght', 700)],
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppColors.onSurface,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: _markAllRead,
          child: const Row(
            children: [
              Icon(Icons.done_all, size: 15, color: AppColors.primary),
              SizedBox(width: 4),
              Text(
                'Tandai Semua Dibaca',
                style: TextStyle(
                  fontFamily: 'Public Sans',
                  fontVariations: [FontVariation('wght', 600)],
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _filterChips() {
    const filters = <NotificationType?>[
      null,
      NotificationType.order,
      NotificationType.catalog,
      NotificationType.info,
      NotificationType.system,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final type in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => setState(() => _selectedType = type),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 140),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedType == type
                        ? AppColors.primary
                        : AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${type?.filterLabel ?? 'Semua'} ${_countFor(type)}',
                    style: TextStyle(
                      fontFamily: 'Public Sans',
                      fontSize: 11.5,
                      fontWeight: _selectedType == type
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: _selectedType == type
                          ? AppColors.onPrimary
                          : AppColors.onSurface,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _emptyFilterState() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: _cardBox(),
      child: const Column(
        children: [
          Icon(
            Icons.filter_alt_off_outlined,
            size: 32,
            color: AppColors.secondary,
          ),
          SizedBox(height: 10),
          Text(
            'Tidak ada notifikasi pada kategori ini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _messageState({
    required IconData icon,
    required String title,
    required String message,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: AppColors.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 26, color: AppColors.secondary),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Noto Serif',
                fontVariations: [FontVariation('wght', 600)],
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                color: AppColors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, String trailing) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'Public Sans',
            fontVariations: [FontVariation('wght', 700)],
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.2,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const Spacer(),
        Text(
          trailing,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _notificationCard(AppNotification n) {
    final style = _typeStyle(n.type);

    return GestureDetector(
      onTap: () => _markRead(n),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: _cardBox(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _iconBox(style.icon, unread: !n.read, bg: style.bg),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        n.isBroadcast
                            ? '${n.type.label} · PENGUMUMAN'
                            : n.type.label,
                        style: TextStyle(
                          fontFamily: 'Public Sans',
                          fontVariations: const [FontVariation('wght', 700)],
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2,
                          color: style.labelColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        n.title,
                        style: const TextStyle(
                          fontFamily: 'Noto Serif',
                          fontVariations: [FontVariation('wght', 600)],
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  n.relativeTime,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: AppColors.secondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              n.body,
              style: const TextStyle(
                fontSize: 12,
                height: 1.45,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _readNotice() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppColors.surfaceContainerHighest,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.chat_bubble_outline,
              size: 19,
              color: AppColors.secondary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _unreadCount == 0
                ? 'Semua Notifikasi Terbaca'
                : '$_unreadCount Notifikasi Belum Dibaca',
            style: const TextStyle(
              fontFamily: 'Noto Serif',
              fontVariations: [FontVariation('wght', 600)],
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Notifikasi tersimpan pada akun Anda dan tersinkron dengan '
            'database 3DMARKET.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.45,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBox(IconData icon, {bool unread = false, Color? bg}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: bg ?? AppColors.primaryFixed,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            size: 20,
            color: bg == AppColors.tertiaryFixed
                ? AppColors.onTertiaryFixed
                : AppColors.primary,
          ),
        ),
        if (unread)
          Positioned(
            top: -2,
            right: -2,
            child: Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.surface, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }

  BoxDecoration _cardBox() => BoxDecoration(
    color: AppColors.surfaceContainerLowest,
    borderRadius: BorderRadius.circular(14),
    boxShadow: [
      BoxShadow(
        color: AppColors.onSurface.withValues(alpha: 0.04),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );
}
