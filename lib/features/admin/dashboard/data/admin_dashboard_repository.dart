import 'package:_3dmarket/core/data/purchase_store.dart';
import 'package:_3dmarket/features/admin/orders/data/admin_orders_repository.dart';

/// Metrik agregat untuk satu rentang periode dashboard.
class AdminPeriodMetrics {
  const AdminPeriodMetrics({
    required this.revenue,
    required this.revenueDelta,
    required this.downloads,
    required this.paid,
    required this.free,
    required this.orders,
    required this.conversion,
    required this.chartTotal,
    required this.bars,
    required this.barLabels,
  });

  final String revenue;
  final String revenueDelta;
  final String downloads;
  final String paid;
  final String free;
  final String orders;
  final String conversion;
  final String chartTotal;
  final List<double> bars;
  final List<String> barLabels;

  factory AdminPeriodMetrics.fromOrders(
    List<AdminOrder> allOrders,
    String period,
  ) {
    final now = DateTime.now();
    final days = switch (period) {
      '7 Hari' => 7,
      'Tahun Ini' => 365,
      _ => 30,
    };
    final start = period == 'Tahun Ini'
        ? DateTime(now.year, 1, 1)
        : now.subtract(Duration(days: days));

    final inPeriod = allOrders
        .where((o) => !o.createdAt.isBefore(start))
        .toList();
    final paidOrders = inPeriod
        .where((o) => o.status == AdminOrderStatus.paid)
        .toList();

    var totalRevenue = 0;
    var paidDownloads = 0;
    var freeDownloads = 0;
    for (final o in paidOrders) {
      totalRevenue += o.totalAmount;
      if (o.totalAmount > 0) {
        paidDownloads++;
      } else {
        freeDownloads++;
      }
    }

    final totalDownloads = paidOrders.length;
    final totalTx = inPeriod.length;
    final conv = totalTx == 0
        ? '0%'
        : '${((paidOrders.length / totalTx) * 100).toStringAsFixed(1)}%';

    // 4-bucket chart dalam rentang periode
    final rawSpanMs = now.difference(start).inMilliseconds;
    final totalSpanMs = rawSpanMs < 1 ? 1 : rawSpanMs;
    final buckets = List<int>.filled(4, 0);
    for (final o in paidOrders) {
      final elapsedMs = o.createdAt.difference(start).inMilliseconds;
      final rawIdx = ((elapsedMs * 4) / totalSpanMs).floor();
      final idx = rawIdx < 0 ? 0 : (rawIdx > 3 ? 3 : rawIdx);
      buckets[idx] += o.totalAmount;
    }

    final maxBucket = buckets.reduce((a, b) => a > b ? a : b);
    final bars = [
      for (final b in buckets)
        maxBucket == 0
            ? 0.08
            : (b / maxBucket) < 0.08
            ? 0.08
            : (b / maxBucket) > 1.0
            ? 1.0
            : (b / maxBucket),
    ];
    final barLabels = [for (final b in buckets) _compactRupiah(b)];

    return AdminPeriodMetrics(
      revenue: _formatRevenue(totalRevenue),
      revenueDelta: totalTx == 0 ? '0%' : '$paidDownloads lunas',
      downloads: '$totalDownloads',
      paid: '$paidDownloads',
      free: '$freeDownloads',
      orders: '${paidOrders.length}',
      conversion: conv,
      chartTotal: _formatRevenue(totalRevenue),
      bars: bars,
      barLabels: barLabels,
    );
  }

  static String _formatRevenue(int value) {
    if (value >= 1000000) {
      final jt = (value / 1000000).toStringAsFixed(2).replaceAll('.', ',');
      return 'Rp $jt Jt';
    }
    return formatRupiah(value);
  }

  static String _compactRupiah(int value) {
    if (value == 0) return '0';
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}jt';
    }
    if (value >= 1000) {
      return '${(value / 1000).round()}rb';
    }
    return '$value';
  }
}

/// Data metrik dashboard per periode.
const adminPeriodData = <String, AdminPeriodMetrics>{
  '7 Hari': AdminPeriodMetrics(
    revenue: 'Rp 3,42 Jt',
    revenueDelta: '+6.1%',
    downloads: '286',
    paid: '192',
    free: '94',
    orders: '38',
    conversion: '3.1%',
    chartTotal: 'Rp 3,42 M',
    bars: [0.62, 0.74, 0.88, 1.0],
    barLabels: ['0.7jt', '0.8jt', '1.0jt', '1.1jt'],
  ),
  '30 Hari (Aktif)': AdminPeriodMetrics(
    revenue: 'Rp 14,85 Jt',
    revenueDelta: '+18.4%',
    downloads: '1.240',
    paid: '842',
    free: '398',
    orders: '162',
    conversion: '4.2%',
    chartTotal: 'Rp 14,85 M',
    bars: [0.53, 0.84, 0.91, 1.0],
    barLabels: ['2.4jt', '3.8jt', '4.1jt', '4.5jt'],
  ),
  'Tahun Ini': AdminPeriodMetrics(
    revenue: 'Rp 186,4 Jt',
    revenueDelta: '+34.7%',
    downloads: '14.820',
    paid: '9.612',
    free: '5.208',
    orders: '1.842',
    conversion: '5.4%',
    chartTotal: 'Rp 186,4 M',
    bars: [0.41, 0.66, 0.82, 1.0],
    barLabels: ['38jt', '61jt', '76jt', '93jt'],
  ),
};
