import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'checkout_screen.dart';

class _PerforatedTicketPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    double startY = 24.0;
    const notchRadius = 12.0;
    final leftX = 0.0;
    final rightX = size.width;
    final centerY = size.height * 0.62;

    // Draw vertical dashed line for perforation
    while (startY < size.height - 24) {
      canvas.drawLine(
        Offset(size.width * 0.72, startY),
        Offset(size.width * 0.72, startY + dashWidth),
        paint,
      );
      startY += dashWidth + dashSpace;
    }

    // Draw side notch cutouts on the perforation line
    final cutoutPaint = Paint()
      ..color = AppTheme.canvas
      ..style = PaintingStyle.fill;

    final borderCutoutPaint = Paint()
      ..color = AppTheme.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    // Left notch
    canvas.drawCircle(Offset(leftX, centerY), notchRadius, cutoutPaint);
    canvas.drawCircle(Offset(leftX, centerY), notchRadius, borderCutoutPaint);

    // Right notch
    canvas.drawCircle(Offset(rightX, centerY), notchRadius, cutoutPaint);
    canvas.drawCircle(Offset(rightX, centerY), notchRadius, borderCutoutPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class OrderDetailScreen extends StatefulWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late Future<OrderModel> _future;
  bool _refunding = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    setState(() {
      _future = ApiClient.instance.getOrderDetail(widget.orderId);
    });
  }

  Future<void> _requestRefund() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => BackdropFilter(
        filter: ColorFilter.mode(Colors.black.withValues(alpha: 0.6), BlendMode.darken),
        child: AlertDialog(
          backgroundColor: AppTheme.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            side: const BorderSide(color: AppTheme.border, width: 1),
          ),
          title: Text(
            'REQUEST FULL REFUND',
            style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.coral, letterSpacing: 1.5),
          ),
          content: const Text(
            'Are you sure you want to request a full refund? Seats will be released immediately. Allowed up to 60 minutes before showtime.',
            style: TextStyle(color: AppTheme.inkSecondary, height: 1.4, fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.inkSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.coral.withValues(alpha: 0.15),
                foregroundColor: AppTheme.coral,
                side: const BorderSide(color: AppTheme.coral),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirm Refund', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
    if (confirm != true) return;

    if (!mounted) return;
    setState(() => _refunding = true);
    try {
      await ApiClient.instance.refundOrder(widget.orderId, 'Customer requested refund via Flutter App');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order successfully refunded and seats released.'),
          backgroundColor: AppTheme.surfaceAlt,
        ),
      );
      _reload();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.coral,
        ),
      );
    } finally {
      if (mounted) setState(() => _refunding = false);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'CONFIRMED':
        return AppTheme.emerald;
      case 'PENDING_PAYMENT':
        return AppTheme.amber;
      case 'REFUNDED':
      case 'CANCELLED':
      case 'EXPIRED':
        return AppTheme.inkMuted;
      default:
        return AppTheme.coral;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Text('TICKET // MANIFEST', style: AppTheme.eyebrow(fontSize: 14, color: AppTheme.inkPrimary)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, size: 20, color: AppTheme.inkPrimary),
            tooltip: 'Refresh Order',
            onPressed: _reload,
          ),
        ],
      ),
      body: FutureBuilder<OrderModel>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppTheme.emerald));
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 48, color: AppTheme.coral),
                    const SizedBox(height: 12),
                    Text('Failed to load order: ${snap.error}', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.inkSecondary)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                        foregroundColor: AppTheme.obsidianInk,
                      ),
                      onPressed: _reload,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final order = snap.data!;
          final seatsSummary = order.items.map((e) => e.label).join(', ');
          final statusCol = _statusColor(order.status);
          final isConfirmed = order.status == 'CONFIRMED';
          final isPending = order.status == 'PENDING_PAYMENT';
          final isInactive = order.status == 'REFUNDED' || order.status == 'CANCELLED' || order.status == 'EXPIRED';

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Eyebrow Header
              Text('ORDER & PASS VERIFICATION', style: AppTheme.eyebrow(color: AppTheme.emerald)),
              const SizedBox(height: 8),

              // Summary Card (Dark-First PulseGate L1 Surface)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(color: AppTheme.borderCrisp, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Order #${order.orderNo}',
                            style: AppTheme.monoTabular(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.inkPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusCol.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: statusCol.withValues(alpha: 0.3)),
                          ),
                          child: Text(
                            order.status,
                            style: AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.w700, color: statusCol),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24, color: AppTheme.borderSubtle),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Seats Booked', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
                        Expanded(
                          child: Text(
                            seatsSummary.isEmpty ? 'General Admission' : seatsSummary,
                            textAlign: TextAlign.end,
                            style: AppTheme.monoTabular(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.inkPrimary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Amount', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
                        Text(
                          'MYR ${order.totalAmount.toStringAsFixed(2)}',
                          style: AppTheme.monoTabular(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.emerald),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Booked At', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
                        Text(
                          formatMYT(order.createdAt),
                          style: AppTheme.monoTabular(fontSize: 12, color: AppTheme.inkPrimary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // Perforated Electronic Ticket Cards (Paired items with tickets if available)
              if (order.items.isNotEmpty) ...[
                Text('PASS // QR VERIFICATION', style: AppTheme.eyebrow(color: AppTheme.inkMuted)),
                const SizedBox(height: 8),
                ...List.generate(order.items.length, (idx) {
                  final item = order.items[idx];
                  final ticket = order.tickets.length > idx ? order.tickets[idx] : null;
                  final qrData = ticket?.qrPayload.isNotEmpty == true
                      ? ticket!.qrPayload
                      : 'MEGA-TICKET-${order.orderNo}-${item.label}';
                  final ticketCode = ticket?.ticketCode.isNotEmpty == true
                      ? ticket!.ticketCode
                      : 'TICK-${order.orderNo}-${item.label}';
                  final ticketStatus = ticket?.status ?? order.status;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    height: 220,
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(color: AppTheme.borderCrisp, width: 1),
                    ),
                    child: Stack(
                      children: [
                        CustomPaint(
                          size: const Size(double.infinity, 220),
                          painter: _PerforatedTicketPainter(),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              // Left Info Side
                              Expanded(
                                flex: 7,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: AppTheme.emerald.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(color: AppTheme.emerald.withValues(alpha: 0.3)),
                                      ),
                                      child: Text(item.seatZone, style: AppTheme.monoTabular(fontSize: 10, color: AppTheme.emerald, fontWeight: FontWeight.w700)),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Seat: ${item.label}',
                                      style: AppTheme.monoTabular(fontSize: 18, fontWeight: FontWeight.w800, color: AppTheme.inkPrimary),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Ticket Code:',
                                      style: AppTheme.monoTabular(fontSize: 10, color: AppTheme.inkMuted),
                                    ),
                                    Text(
                                      ticketCode,
                                      style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkSecondary),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Icon(Icons.verified_outlined, size: 14, color: isConfirmed ? AppTheme.emerald : AppTheme.inkMuted),
                                        const SizedBox(width: 4),
                                        Text(
                                          ticketStatus,
                                          style: AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.w700, color: isConfirmed ? AppTheme.emerald : AppTheme.inkMuted),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 16),
                              // Right QR Code Side (Cold White Pad for 100% optical scanner reliability)
                              Expanded(
                                flex: 5,
                                child: Center(
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC), // Cold white padding
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: QrImageView(
                                          data: qrData,
                                          version: QrVersions.auto,
                                          size: 115.0,
                                          dataModuleStyle: const QrDataModuleStyle(
                                            dataModuleShape: QrDataModuleShape.square,
                                            color: Color(0xFF020617), // Deep obsidian black dots
                                          ),
                                          eyeStyle: const QrEyeStyle(
                                            eyeShape: QrEyeShape.square,
                                            color: Color(0xFF020617),
                                          ),
                                        ),
                                      ),
                                      if (isInactive)
                                        Container(
                                          width: 135,
                                          height: 135,
                                          decoration: BoxDecoration(
                                            color: const Color(0xD6020617), // Dark mask overlay
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: Center(
                                            child: Text(
                                              order.status,
                                              style: AppTheme.monoTabular(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.coral),
                                              textAlign: TextAlign.center,
                                            ),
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
                  );
                }),
              ],

              const SizedBox(height: 12),

              // Action Bar / Refund Notice / Primary CTA
              if (isPending) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.amberTint,
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                    border: Border.all(color: AppTheme.amber, width: 1),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.timer_outlined, color: AppTheme.amber, size: 22),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Hold active. Complete payment before expiration.',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.inkPrimary),
                        ),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.emerald,
                          foregroundColor: AppTheme.obsidianInk,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => CheckoutScreen(order: order)),
                          ).then((_) => _reload());
                        },
                        child: const Text('Pay Now', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ],
                  ),
                ),
              ] else if (isConfirmed) ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.coral,
                          side: const BorderSide(color: AppTheme.coral),
                          backgroundColor: AppTheme.coral.withValues(alpha: 0.08),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusCard)),
                        ),
                        onPressed: _refunding ? null : _requestRefund,
                        icon: _refunding
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.coral))
                            : const Icon(Icons.undo_outlined, size: 18),
                        label: Text(_refunding ? 'Processing Refund...' : 'Request Full Refund', style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'Full refund allowed up to 60 minutes prior to showtime. Seats released immediately.',
                  style: TextStyle(fontSize: 11, color: AppTheme.inkMuted),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
