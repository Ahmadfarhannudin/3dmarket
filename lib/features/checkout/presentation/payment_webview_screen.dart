import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/features/checkout/data/midtrans_snap.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class PaymentWebViewArgs {
  const PaymentWebViewArgs({
    required this.record,
    required this.redirectUrl,
    this.snapToken = '',
  });

  final PurchaseRecord record;
  final String redirectUrl;
  final String snapToken;
}

class PaymentWebViewScreen extends StatefulWidget {
  const PaymentWebViewScreen({super.key, this.args});

  final PaymentWebViewArgs? args;

  @override
  State<PaymentWebViewScreen> createState() => _PaymentWebViewScreenState();
}

class _PaymentWebViewScreenState extends State<PaymentWebViewScreen> {
  WebViewController? _controller;
  Timer? _pollTimer;
  bool _loadingPage = true;
  bool _checkingStatus = false;
  bool _autoCheck = true;
  bool _navigated = false;
  bool _webTabOpened = false;
  DateTime? _lastCheckedAt;

  @override
  void initState() {
    super.initState();
    final args = widget.args;
    if (args == null) return;

    if (kIsWeb) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openExternal());
    } else {
      _controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageStarted: (_) {
              if (mounted) setState(() => _loadingPage = true);
            },
            onPageFinished: (url) {
              if (mounted) setState(() => _loadingPage = false);
              _handleRedirectUrl(url);
            },
            onNavigationRequest: (request) {
              _handleRedirectUrl(request.url);
              return NavigationDecision.navigate;
            },
          ),
        )
        ..loadRequest(Uri.parse(args.redirectUrl));
    }

    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) {
        if (_autoCheck) _checkOrderStatus(silent: true);
      },
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _handleRedirectUrl(String url) {
    if (_navigated) return;
    final uri = Uri.tryParse(url);
    final txStatus = uri?.queryParameters['transaction_status'];
    final statusCode = uri?.queryParameters['status_code'];

    if (txStatus == 'settlement' ||
        txStatus == 'capture' ||
        statusCode == '200') {
      _checkOrderStatus(silent: false);
    } else if (txStatus == 'deny' ||
        txStatus == 'cancel' ||
        txStatus == 'expire') {
      _onCancelled();
    }
  }

  Future<void> _openExternal() async {
    final args = widget.args;
    if (args == null) return;
    if (kIsWeb && args.snapToken.isNotEmpty) {
      if (mounted) setState(() => _webTabOpened = true);
      openMidtransSnap(
        snapToken: args.snapToken,
        onSuccess: () async {
          if (!mounted) return;
          try {
            await SupabaseService.instance.verifyMidtransPayment(
              args.record.orderId,
            );
          } catch (_) {}
          if (mounted) _onPaid(args.record);
        },
        onPending: () {
          if (!mounted) return;
          _checkOrderStatus(silent: true);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Pembayaran pending. Selesaikan pembayaran, status dicek otomatis tiap 3 detik.',
              ),
            ),
          );
        },
        onError: (msg) async {
          // Fallback ke tab baru jika Snap.js gagal dimuat
          final uri = Uri.parse(args.redirectUrl);
          await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg)),
            );
          }
        },
        onClose: () {
          if (mounted) _checkOrderStatus(silent: true);
        },
      );
      return;
    }

    if (args.redirectUrl.isEmpty) return;
    final uri = Uri.parse(args.redirectUrl);
    await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (mounted) setState(() => _webTabOpened = true);
  }

  Future<void> _checkOrderStatus({required bool silent}) async {
    final args = widget.args;
    if (args == null || _navigated || _checkingStatus) return;

    if (!silent && mounted) setState(() => _checkingStatus = true);
    try {
      var status = await SupabaseService.instance.getOrderStatus(
        args.record.orderId,
      );
      if (status != 'paid' && status != 'cancelled') {
        status =
            await SupabaseService.instance.verifyMidtransPayment(
              args.record.orderId,
            ) ??
            status;
      }
      if (!mounted || _navigated) return;
      setState(() => _lastCheckedAt = DateTime.now());

      if (status == 'paid') {
        _onPaid(args.record);
      } else if (status == 'cancelled') {
        _onCancelled();
      } else if (!silent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Pembayaran belum terkonfirmasi. Selesaikan pembayaran lalu coba lagi.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal cek status: $e')),
        );
      }
    } finally {
      if (!silent && mounted) setState(() => _checkingStatus = false);
    }
  }

  void _onPaid(PurchaseRecord record) {
    if (_navigated) return;
    _navigated = true;
    _pollTimer?.cancel();
    PurchaseStore.instance.addConfirmed(record);
    context.pushReplacement(AppRouter.paymentStatus);
  }

  void _onCancelled() {
    if (_navigated) return;
    _navigated = true;
    _pollTimer?.cancel();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Pembayaran dibatalkan atau kedaluwarsa.')),
    );
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final args = widget.args;
    if (args == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pembayaran')),
        body: const Center(child: Text('Data transaksi tidak ditemukan.')),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.onSurface),
          onPressed: () => context.pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pembayaran Midtrans',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.onSurface,
              ),
            ),
            Text(
              args.record.orderId,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _checkingStatus
                ? null
                : () => _checkOrderStatus(silent: false),
            child: _checkingStatus
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Cek Status'),
          ),
        ],
      ),
      body: kIsWeb
          ? _WebWaitingBody(
              record: args.record,
              webTabOpened: _webTabOpened,
              checkingStatus: _checkingStatus,
              autoCheck: _autoCheck,
              lastCheckedAt: _lastCheckedAt,
              onToggleAutoCheck: (val) {
                setState(() => _autoCheck = val);
                if (val) _checkOrderStatus(silent: true);
              },
              onOpenMidtrans: _openExternal,
              onCheckStatus: () => _checkOrderStatus(silent: false),
            )
          : Column(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      if (_controller != null)
                        WebViewWidget(controller: _controller!),
                      if (_loadingPage)
                        const LinearProgressIndicator(minHeight: 3),
                    ],
                  ),
                ),
                _MobileAutoCheckBar(
                  autoCheck: _autoCheck,
                  checkingStatus: _checkingStatus,
                  onToggleAutoCheck: (val) {
                    setState(() => _autoCheck = val);
                    if (val) _checkOrderStatus(silent: true);
                  },
                  onCheckStatus: () => _checkOrderStatus(silent: false),
                ),
              ],
            ),
    );
  }
}

class _MobileAutoCheckBar extends StatelessWidget {
  const _MobileAutoCheckBar({
    required this.autoCheck,
    required this.checkingStatus,
    required this.onToggleAutoCheck,
    required this.onCheckStatus,
  });

  final bool autoCheck;
  final bool checkingStatus;
  final ValueChanged<bool> onToggleAutoCheck;
  final VoidCallback onCheckStatus;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        8,
        16,
        8 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.surfaceContainerHigh)),
      ),
      child: Row(
        children: [
          Switch.adaptive(
            value: autoCheck,
            onChanged: onToggleAutoCheck,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              autoCheck
                  ? 'Cek otomatis aktif (3 dtk)'
                  : 'Cek otomatis nonaktif',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          OutlinedButton(
            onPressed: checkingStatus ? null : onCheckStatus,
            child: checkingStatus
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Cek Status'),
          ),
        ],
      ),
    );
  }
}

class _WebWaitingBody extends StatelessWidget {
  const _WebWaitingBody({
    required this.record,
    required this.webTabOpened,
    required this.checkingStatus,
    required this.autoCheck,
    required this.lastCheckedAt,
    required this.onToggleAutoCheck,
    required this.onOpenMidtrans,
    required this.onCheckStatus,
  });

  final PurchaseRecord record;
  final bool webTabOpened;
  final bool checkingStatus;
  final bool autoCheck;
  final DateTime? lastCheckedAt;
  final ValueChanged<bool> onToggleAutoCheck;
  final VoidCallback onOpenMidtrans;
  final VoidCallback onCheckStatus;

  String _formatTime(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    final s = t.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 12,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.payment_rounded,
                  size: 48,
                  color: AppColors.primary,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Menunggu Pembayaran',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  webTabOpened
                      ? 'Selesaikan pembayaran pada popup Midtrans. Order ${record.orderId} akan terverifikasi otomatis.'
                      : 'Klik tombol di bawah untuk membuka popup pembayaran Midtrans.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  record.totalLabel,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        autoCheck ? Icons.autorenew : Icons.pause_circle_outline,
                        size: 18,
                        color: autoCheck
                            ? AppColors.primary
                            : AppColors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              autoCheck
                                  ? 'Pengecekan otomatis aktif (tiap 3 dtk)'
                                  : 'Pengecekan otomatis dijeda',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.onSurface,
                              ),
                            ),
                            if (lastCheckedAt != null)
                              Text(
                                'Terakhir dicek: ${_formatTime(lastCheckedAt!)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: autoCheck,
                        onChanged: onToggleAutoCheck,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onOpenMidtrans,
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('Buka Pembayaran Midtrans'),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: checkingStatus ? null : onCheckStatus,
                    child: checkingStatus
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Cek Status Sekarang (Manual)'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
