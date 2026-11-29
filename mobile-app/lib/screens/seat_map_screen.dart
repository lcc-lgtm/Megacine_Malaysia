import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'checkout_screen.dart';

class SeatMapScreen extends StatefulWidget {
  final ShowtimeModel showtime;
  const SeatMapScreen({super.key, required this.showtime});

  @override
  State<SeatMapScreen> createState() => _SeatMapScreenState();
}

class _SeatMapScreenState extends State<SeatMapScreen> {
  SeatMapModel? _seatMap;
  final Set<String> _selectedIds = {};
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadSeats();
  }

  Future<void> _loadSeats() async {
    setState(() => _loading = true);
    try {
      final map = await ApiClient.instance.getSeatMap(widget.showtime.id);
      if (mounted) {
        setState(() {
          _seatMap = map;
          _selectedIds.clear();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.coral),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  double get _totalPrice {
    if (_seatMap == null) return 0;
    return _seatMap!.seats
        .where((s) => _selectedIds.contains(s.showtimeSeatId))
        .fold(0.0, (sum, s) => sum + s.price);
  }

  Future<void> _lockSeatsAndCheckout() async {
    if (_selectedIds.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final order = await ApiClient.instance.createOrder(widget.showtime.id, _selectedIds.toList());
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => CheckoutScreen(order: order)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppTheme.coral,
        ),
      );
      await _loadSeats();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openAiSeatPicker() async {
    int partySize = 2;
    final prefCtrl = TextEditingController(text: 'Center back seats with best view');
    bool picking = false;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            side: const BorderSide(color: AppTheme.border, width: 1),
          ),
          title: Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppTheme.emerald, size: 20),
              const SizedBox(width: 8),
              Text('CineAI // SEAT CONCIERGE', style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.inkPrimary)),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Party Size (1–6):', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
                  DropdownButton<int>(
                    value: partySize,
                    dropdownColor: AppTheme.surface,
                    style: AppTheme.monoTabular(fontSize: 13, color: AppTheme.inkPrimary),
                    items: [1, 2, 3, 4, 5, 6]
                        .map((n) => DropdownMenuItem(value: n, child: Text('$n seat${n > 1 ? "s" : ""}')))
                        .toList(),
                    onChanged: picking ? null : (v) => setDlg(() { partySize = v ?? 2; }),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: prefCtrl,
                style: const TextStyle(color: AppTheme.inkPrimary, fontSize: 13),
                decoration: InputDecoration(
                  labelText: 'Preference prompt',
                  labelStyle: const TextStyle(color: AppTheme.inkMuted, fontSize: 12),
                  filled: true,
                  fillColor: AppTheme.canvas,
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                    borderSide: const BorderSide(color: AppTheme.border, width: 1),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                    borderSide: const BorderSide(color: AppTheme.emerald, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: picking ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.inkMuted)),
            ),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.emerald,
                foregroundColor: AppTheme.obsidianInk,
              ),
              icon: picking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.obsidianInk))
                  : const Icon(Icons.auto_awesome, size: 18),
              label: Text(picking ? 'CineAI is scanning hall seats...' : 'Pick Best Seats', style: const TextStyle(fontWeight: FontWeight.w700)),
              onPressed: picking
                  ? null
                  : () async {
                      setDlg(() { picking = true; });
                      try {
                        Map<String, dynamic> res;
                        final pref = prefCtrl.text.trim();
                        try {
                          res = await ApiClient.instance.aiPickSeats(
                            widget.showtime.id,
                            partySize,
                            pref,
                            model: 'gemini-4-hydrogen',
                          );
                        } catch (_) {
                          try {
                            res = await ApiClient.instance.aiPickSeats(
                              widget.showtime.id,
                              partySize,
                              pref,
                              model: 'gemini-3.5-flash',
                            );
                          } catch (_) {
                            res = await ApiClient.instance.aiPickSeats(
                              widget.showtime.id,
                              partySize,
                              pref,
                            );
                          }
                        }
                        final cfg = (res['config'] as Map<String, dynamic>?) ?? {};
                        final ids = List<String>.from(cfg['selected_seat_ids'] ?? []);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        setState(() {
                          _selectedIds
                            ..clear()
                            ..addAll(ids);
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('${res["reply"]}', style: AppTheme.monoTabular(color: AppTheme.obsidianInk)),
                            backgroundColor: AppTheme.emerald,
                          ),
                        );
                      } catch (e) {
                        setDlg(() { picking = false; });
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: AppTheme.coral),
                          );
                        }
                      }
                    },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.inkPrimary,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.showtime.movieTitle,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.inkPrimary),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${widget.showtime.cinemaName} • ${widget.showtime.auditoriumName}',
              style: const TextStyle(fontSize: 12, color: AppTheme.inkMuted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(
              foregroundColor: AppTheme.emerald,
              backgroundColor: AppTheme.emeraldTint,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            ),
            icon: const Icon(Icons.auto_awesome, size: 16),
            label: const Text('AI Pick', style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: (_loading || _seatMap == null) ? null : _openAiSeatPicker,
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.refresh, color: AppTheme.inkPrimary),
            onPressed: _loadSeats,
            tooltip: 'Refresh Seats',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading || _seatMap == null
          ? const Center(child: CircularProgressIndicator(color: AppTheme.emerald))
          : Column(
              children: [
                Expanded(
                  child: InteractiveViewer(
                    boundaryMargin: const EdgeInsets.all(40),
                    minScale: 0.5,
                    maxScale: 3.5,
                    child: Center(
                      child: SizedBox(
                        width: 1120,
                        height: 720,
                        child: CustomPaint(
                          painter: PolarSeatMapPainter(
                            seatMap: _seatMap!,
                            selectedIds: _selectedIds,
                            onSeatTap: (seat) {
                              setState(() {
                                final id = seat.showtimeSeatId;
                                if (_selectedIds.contains(id)) {
                                  _selectedIds.remove(id);
                                } else if (_selectedIds.length >= 6) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Maximum 6 seats per order limit reached.'),
                                      backgroundColor: AppTheme.obsidianInk,
                                    ),
                                  );
                                } else {
                                  _selectedIds.add(id);
                                }
                              });
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                _buildLegend(),
                _buildBottomBar(),
              ],
            ),
    );
  }

  Widget _buildLegend() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.borderSubtle, width: 1)),
      ),
      child: const Wrap(
        spacing: 14,
        runSpacing: 6,
        alignment: WrapAlignment.center,
        children: [
          _LegendItem(color: AppTheme.surfaceAlt, border: AppTheme.border, label: 'Standard'),
          _LegendItem(color: AppTheme.emeraldTint, border: AppTheme.emeraldBorder, label: 'VIP Seat'),
          _LegendItem(color: AppTheme.emerald, border: AppTheme.emeraldHover, label: 'Selected'),
          _LegendItem(color: AppTheme.amberTint, border: AppTheme.amber, label: 'Held'),
          _LegendItem(color: AppTheme.canvasMuted, border: AppTheme.borderSubtle, label: 'Sold'),
        ],
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
      decoration: const BoxDecoration(
        color: AppTheme.glassSurface,
        border: Border(top: BorderSide(color: AppTheme.borderGlass, width: 1)),
      ),
      child: SafeArea(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${_selectedIds.length} / 6 seats selected',
                    style: const TextStyle(color: AppTheme.inkMuted, fontSize: 12, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'MYR ${_totalPrice.toStringAsFixed(2)}',
                    style: AppTheme.monoTabular(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            ElevatedButton(
              onPressed: (_selectedIds.isEmpty || _submitting) ? null : _lockSeatsAndCheckout,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.emerald,
                foregroundColor: AppTheme.obsidianInk,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInner)),
              ),
              child: _submitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.obsidianInk),
                    )
                  : const Text('Lock Seats & Checkout', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    );
  }
}

class PolarSeatMapPainter extends CustomPainter {
  final SeatMapModel seatMap;
  final Set<String> selectedIds;
  final ValueChanged<ShowtimeSeatModel> onSeatTap;

  PolarSeatMapPainter({
    required this.seatMap,
    required this.selectedIds,
    required this.onSeatTap,
  });

  @override
  bool shouldRepaint(covariant PolarSeatMapPainter oldDelegate) {
    return oldDelegate.seatMap != seatMap || oldDelegate.selectedIds != selectedIds;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    const cy = -160.0;

    // Draw Screen Arc
    final screenPaint = Paint()
      ..color = const Color(0xFF34D399)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    final screenRect = Rect.fromCircle(center: Offset(cx, cy), radius: 330);
    canvas.drawArc(screenRect, math.pi * 0.73, math.pi * 0.54, false, screenPaint);

    // Screen text
    final textPainter = TextPainter(
      text: const TextSpan(
        text: 'S C R E E N',
        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, letterSpacing: 3, fontWeight: FontWeight.w700),
      ),
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();
    textPainter.paint(canvas, Offset(cx - textPainter.width / 2, cy + 345));

    // Group seats by row
    final byRow = <String, List<ShowtimeSeatModel>>{};
    for (final s in seatMap.seats) {
      byRow.putIfAbsent(s.rowLabel, () => []).add(s);
    }

    final rowKeys = byRow.keys.toList()..sort();
    for (int rIdx = 0; rIdx < rowKeys.length; rIdx++) {
      final rKey = rowKeys[rIdx];
      final seatsInRow = byRow[rKey]!
        ..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));
      final rVal = 445.0 + rIdx * 48.0;

      final n = seatsInRow.length;
      final leftCount = (n * 4 / 18).round().clamp(2, 6);
      final rightCount = (n * 4 / 18).round().clamp(2, 6);
      final centerCount = n - leftCount - rightCount;

      for (int sIdx = 0; sIdx < n; sIdx++) {
        final seat = seatsInRow[sIdx];
        double thetaDeg = 0.0;

        if (sIdx < leftCount) {
          // Left wing: -33 to -23.1
          final t = leftCount > 1 ? sIdx / (leftCount - 1) : 0.0;
          thetaDeg = -33.0 + t * 9.9;
        } else if (sIdx < leftCount + centerCount) {
          // Center: -17.5 to +17.5
          final cIdx = sIdx - leftCount;
          final t = centerCount > 1 ? cIdx / (centerCount - 1) : 0.5;
          thetaDeg = -17.5 + t * 35.0;
        } else {
          // Right wing: +23.1 to +33
          final rIdxIn = sIdx - leftCount - centerCount;
          final t = rightCount > 1 ? rIdxIn / (rightCount - 1) : 0.0;
          thetaDeg = 23.1 + t * 9.9;
        }

        final rad = thetaDeg * math.pi / 180.0;
        final x = cx + rVal * math.sin(rad);
        final y = cy + rVal * math.cos(rad);

        canvas.save();
        canvas.translate(x, y);
        canvas.rotate(-rad);

        final isSelected = selectedIds.contains(seat.showtimeSeatId);
        final isAvail = seat.status == 'AVAILABLE';
        final isVip = seat.seatZone == 'VIP';

        Color seatBg = const Color(0xFF0F172A);
        Color seatBorder = const Color(0xFF334155);
        Color textCol = const Color(0xFF94A3B8);

        if (isSelected) {
          seatBg = const Color(0xFF34D399);
          seatBorder = const Color(0xFF6EE7B7);
          textCol = const Color(0xFF020617);
        } else if (isAvail) {
          seatBg = const Color(0xFF131E35);
          seatBorder = isVip ? const Color(0xFF34D399) : const Color(0xFF475569);
          textCol = isVip ? const Color(0xFF34D399) : const Color(0xFFCBD5E1);
        } else if (seat.status == 'HELD') {
          seatBg = const Color(0x33F59E0B);
          seatBorder = const Color(0xFFF59E0B);
          textCol = const Color(0xFFF59E0B);
        } else if (seat.status == 'SOLD') {
          seatBg = const Color(0xFF0D1424);
          seatBorder = const Color(0xFF1E293B);
          textCol = const Color(0xFF334155);
        }

        final rect = Rect.fromCenter(center: Offset.zero, width: 26, height: 24);
        final rRect = RRect.fromRectAndRadius(rect, const Radius.circular(6));

        final paintBg = Paint()
          ..color = seatBg
          ..style = PaintingStyle.fill;
        final paintBorder = Paint()
          ..color = seatBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isVip && isAvail && !isSelected) ? 1.5 : 1.0;

        canvas.drawRRect(rRect, paintBg);
        canvas.drawRRect(rRect, paintBorder);

        // Seat Number Text
        final numPainter = TextPainter(
          text: TextSpan(
            text: '${seat.seatNumber}',
            style: TextStyle(color: textCol, fontSize: 10, fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        );
        numPainter.layout();
        numPainter.paint(canvas, Offset(-numPainter.width / 2, -numPainter.height / 2));

        canvas.restore();
      }

      // Row labels at outer ends
      for (final sign in [-1.0, 1.0]) {
        final edgeDeg = sign * 36.5;
        final edgeRad = edgeDeg * math.pi / 180.0;
        final ex = cx + rVal * math.sin(edgeRad);
        final ey = cy + rVal * math.cos(edgeRad);

        final rowPainter = TextPainter(
          text: TextSpan(
            text: rKey,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 11, fontWeight: FontWeight.w700),
          ),
          textDirection: TextDirection.ltr,
        );
        rowPainter.layout();
        rowPainter.paint(canvas, Offset(ex - rowPainter.width / 2, ey - rowPainter.height / 2));
      }
    }
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final Color border;
  final String label;

  const _LegendItem({required this.color, required this.border, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: border, width: 1),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: const TextStyle(color: AppTheme.inkMuted, fontSize: 11)),
      ],
    );
  }
}
