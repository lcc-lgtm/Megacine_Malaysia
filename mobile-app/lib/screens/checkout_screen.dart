import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'order_detail_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final OrderModel order;
  const CheckoutScreen({super.key, required this.order});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  Timer? _timer;
  Duration _remaining = Duration.zero;
  bool _paying = false;
  String? _lastError;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _updateRemaining());
  }

  void _updateRemaining() {
    final exp = DateTime.tryParse(widget.order.holdExpiresAt)?.toUtc();
    if (exp == null) return;
    final diff = exp.difference(DateTime.now().toUtc());
    if (mounted) {
      setState(() => _remaining = diff.isNegative ? Duration.zero : diff);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _pay(String scenario) async {
    setState(() {
      _paying = true;
      _lastError = null;
    });
    try {
      final res = await ApiClient.instance.payOrder(widget.order.id, scenario);
      if (!mounted) return;
      if (res['http_status'] == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment succeeded! E-Tickets issued.'), backgroundColor: AppTheme.emerald),
        );
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: widget.order.id)),
        );
      } else {
        final errMsg = res['message'] ?? 'Payment did not complete ($scenario)';
        setState(() => _lastError = errMsg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errMsg), backgroundColor: AppTheme.coral),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final errStr = e.toString().replaceFirst('Exception: ', '');
      setState(() => _lastError = errStr);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(errStr), backgroundColor: AppTheme.coral),
      );
    } finally {
      if (mounted) setState(() => _paying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expired = _remaining == Duration.zero;
    final seatsText = widget.order.items.map((e) => '${e.label} (${e.seatZone})').join(', ');
    final isUnder60s = _remaining.inSeconds > 0 && _remaining.inSeconds < 60;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.inkPrimary,
        title: Text('CHECKOUT // SETTLEMENT', style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.inkPrimary)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 5-Minute Hold Countdown Banner (Monospace Tabular Zero-Jitter)
            Container(
              decoration: BoxDecoration(
                color: expired
                    ? AppTheme.coralTint
                    : (isUnder60s ? AppTheme.coralTint : AppTheme.amberTint),
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                border: Border.all(
                  color: expired || isUnder60s ? AppTheme.coral : AppTheme.amber,
                  width: 1.5,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      expired
                          ? 'SEAT HOLD EXPIRED'
                          : (isUnder60s ? '⚠️ FINAL SECONDS — COMPLETE PAYMENT NOW' : 'SEATS HELD — COMPLETE PAYMENT IN'),
                      style: AppTheme.eyebrow(
                        fontSize: 11,
                        color: expired || isUnder60s ? AppTheme.coral : AppTheme.amber,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      expired
                          ? '00:00'
                          : '${_remaining.inMinutes.toString().padLeft(2, '0')}:${(_remaining.inSeconds % 60).toString().padLeft(2, '0')}',
                      style: AppTheme.monoTabular(
                        fontSize: 40,
                        fontWeight: FontWeight.w700,
                        color: expired || isUnder60s ? AppTheme.coral : AppTheme.inkPrimary,
                      ),
                    ),
                    if (expired) ...[
                      const SizedBox(height: 8),
                      const Text(
                        'Your seat reservation has expired. Please return to the seat map to select seats again.',
                        style: TextStyle(fontSize: 12, color: AppTheme.coral),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Error banner if last attempt failed or timed out
            if (_lastError != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppTheme.coralTint,
                  border: Border.all(color: AppTheme.coral, width: 1),
                  borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: AppTheme.coral, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _lastError!,
                        style: const TextStyle(color: AppTheme.coral, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],

            // Entity Ticket Stub Order Summary Card
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surface,
                border: Border.all(color: AppTheme.border, width: 1),
                borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'ORDER // #${widget.order.orderNo}',
                            style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.inkPrimary),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.canvasMuted,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: AppTheme.borderSubtle),
                          ),
                          child: Text(
                            widget.order.status,
                            style: AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.inkSecondary),
                          ),
                        ),
                      ],
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: AppTheme.borderSubtle),
                    ),
                    const Text('SELECTED SEATS', style: TextStyle(fontSize: 11, color: AppTheme.inkMuted, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      seatsText,
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.inkPrimary),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Total Payable:', style: TextStyle(fontSize: 14, color: AppTheme.inkSecondary)),
                        Text(
                          'MYR ${widget.order.totalAmount.toStringAsFixed(2)}',
                          style: AppTheme.monoTabular(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.emerald,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            // UAT Simulator Gateway Console
            Text(
              'GATEWAY // SIMULATION CONSOLE',
              style: AppTheme.eyebrow(fontSize: 12, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 10),

            // Primary Succeeded Pay Button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.emerald,
                foregroundColor: AppTheme.obsidianInk,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInner)),
              ),
              onPressed: (_paying || expired) ? null : () => _pay('SUCCEEDED'),
              child: _paying
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.obsidianInk),
                    )
                  : Text('Pay MYR ${widget.order.totalAmount.toStringAsFixed(2)} (SUCCEEDED)', style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 12),

            // Test Scenario Simulators (FAILED / TIMEOUT)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.inkPrimary,
                      side: const BorderSide(color: AppTheme.border, width: 1),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInner)),
                    ),
                    onPressed: (_paying || expired) ? null : () => _pay('FAILED'),
                    child: const Text('Simulate FAILED', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.inkPrimary,
                      side: const BorderSide(color: AppTheme.border, width: 1),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInner)),
                    ),
                    onPressed: (_paying || expired) ? null : () => _pay('TIMEOUT'),
                    child: const Text('Simulate TIMEOUT', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                  ),
                ),
              ],
            ),
            if (expired) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                style: OutlinedButton.styleFrom(foregroundColor: AppTheme.coral),
                onPressed: () => Navigator.pop(context),
                child: const Text('Return to Seat Map (Expired)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
