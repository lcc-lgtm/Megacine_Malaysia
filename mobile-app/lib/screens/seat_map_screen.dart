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
    String selectedModel = 'gemini-3.5-flash-lite';
    const models = ['gemini-3.5-flash-lite', 'gemini-3.8-flash', 'gemini-4-hydrogen'];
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
              Text('AI SEAT CONCIERGE', style: AppTheme.eyebrow(fontSize: 14, color: AppTheme.inkPrimary)),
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
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Gemini Model:', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
                  DropdownButton<String>(
                    value: selectedModel,
                    dropdownColor: AppTheme.surface,
                    style: AppTheme.monoTabular(fontSize: 12, color: AppTheme.inkPrimary),
                    items: models
                        .map((m) => DropdownMenuItem(value: m, child: Text(m, style: AppTheme.monoTabular(fontSize: 12, color: AppTheme.inkPrimary))))
                        .toList(),
                    onChanged: picking ? null : (v) => setDlg(() { selectedModel = v ?? selectedModel; }),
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
              label: Text(picking ? 'AI Analyzing...' : 'Pick Best Seats', style: const TextStyle(fontWeight: FontWeight.w700)),
              onPressed: picking
                  ? null
                  : () async {
                      setDlg(() { picking = true; });
                      try {
                        final res = await ApiClient.instance.aiPickSeats(
                          widget.showtime.id,
                          partySize,
                          prefCtrl.text.trim(),
                          model: selectedModel,
                        );
                        final cfg = (res['config'] as Map<String, dynamic>?) ?? {};
                        final ids = List<String>.from(cfg['selected_seat_ids'] ?? []);
                        final modelUsed = res['model_used'] ?? selectedModel;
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
                            content: Text('${res["reply"]} ($modelUsed)', style: AppTheme.monoTabular(color: AppTheme.obsidianInk)),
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
                // Micro-curve Cinema Screen Indicator & Stage Bottom Plate
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: AppTheme.slotRecessed,
                    border: Border.all(color: AppTheme.borderSubtle, width: 1),
                    borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 140,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AppTheme.emerald.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'SCREEN // FRONT STAGE',
                        style: AppTheme.eyebrow(fontSize: 11, color: AppTheme.inkMuted),
                      ),
                    ],
                  ),
                ),
                // Interactive Seat Map Grid
                Expanded(
                  child: InteractiveViewer(
                    boundaryMargin: const EdgeInsets.all(20),
                    minScale: 0.7,
                    maxScale: 2.2,
                    child: Center(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.vertical,
                          child: _buildGrid(_seatMap!),
                        ),
                      ),
                    ),
                  ),
                ),
                // 5-state Legend Bar
                _buildLegend(),
                // Bottom Floating Tray
                _buildBottomBar(),
              ],
            ),
    );
  }

  Widget _buildGrid(SeatMapModel map) {
    final byRow = <String, List<ShowtimeSeatModel>>{};
    for (final s in map.seats) {
      byRow.putIfAbsent(s.rowLabel, () => []).add(s);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: byRow.entries.map((entry) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 26,
                child: Text(
                  entry.key,
                  style: AppTheme.eyebrow(fontSize: 12, color: AppTheme.inkMuted),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(width: 4),
              ...entry.value.map((s) {
                final selected = _selectedIds.contains(s.showtimeSeatId);
                final isAvail = s.status == 'AVAILABLE';
                final isVip = s.seatZone == 'VIP';

                Color bg = AppTheme.surface;
                Color border = AppTheme.borderStrong;
                Color textColor = AppTheme.inkSecondary;

                if (selected) {
                  bg = AppTheme.emerald;
                  border = AppTheme.emeraldHover;
                  textColor = AppTheme.obsidianInk;
                } else if (isAvail) {
                  bg = AppTheme.surfaceAlt;
                  border = isVip ? AppTheme.emeraldBorder : AppTheme.border;
                  textColor = isVip ? AppTheme.emerald : AppTheme.inkPrimary;
                } else if (s.status == 'HELD') {
                  bg = AppTheme.amberTint;
                  border = AppTheme.amber.withValues(alpha: 0.35);
                  textColor = AppTheme.amber;
                } else if (s.status == 'SOLD') {
                  bg = AppTheme.canvasMuted;
                  border = AppTheme.borderSubtle;
                  textColor = AppTheme.inkDim;
                } else if (s.status == 'BLOCKED') {
                  bg = AppTheme.coralTint;
                  border = AppTheme.coral.withValues(alpha: 0.35);
                  textColor = AppTheme.coral.withValues(alpha: 0.8);
                }

                return GestureDetector(
                  onTap: !isAvail
                      ? null
                      : () {
                          setState(() {
                            if (selected) {
                              _selectedIds.remove(s.showtimeSeatId);
                            } else if (_selectedIds.length >= 6) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Maximum 6 seats per order limit reached.'),
                                  backgroundColor: AppTheme.obsidianInk,
                                ),
                              );
                            } else {
                              _selectedIds.add(s.showtimeSeatId);
                            }
                          });
                        },
                  child: Container(
                    width: 38,
                    height: 34,
                    margin: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 2),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: bg,
                      border: Border.all(
                        color: border,
                        width: isVip && isAvail && !selected ? 1.5 : 1,
                      ),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${s.seatNumber}',
                      style: AppTheme.monoTabular(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        );
      }).toList(),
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
