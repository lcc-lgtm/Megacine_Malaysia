import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'checkout_screen.dart';

class SeatMapScreen extends StatefulWidget {
  final ShowtimeModel showtime;
  final SeatMapModel? initialSeatMap;

  const SeatMapScreen({
    super.key,
    required this.showtime,
    this.initialSeatMap,
  });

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
    if (widget.initialSeatMap != null) {
      _seatMap = widget.initialSeatMap;
      _loading = false;
    } else {
      _loadSeats();
    }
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

  void _toggleSeat(ShowtimeSeatModel seat) {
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
                  const Text('Party Size (1â€“6):', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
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
              '${widget.showtime.cinemaName} â€¢ ${widget.showtime.auditoriumName}',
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
                _buildScreenIndicator(),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.vertical,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                        child: _buildOrthogonalSeatGrid(),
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

  Widget _buildScreenIndicator() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12),
      color: AppTheme.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 280,
            height: 6,
            decoration: BoxDecoration(
              color: AppTheme.emerald,
              borderRadius: BorderRadius.circular(3),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.emerald.withOpacity(0.4),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'S C R E E N',
            style: TextStyle(
              color: AppTheme.inkMuted,
              fontSize: 11,
              letterSpacing: 4,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrthogonalSeatGrid() {
    // Group seats by row
    final byRow = <String, List<ShowtimeSeatModel>>{};
    for (final s in _seatMap!.seats) {
      byRow.putIfAbsent(s.rowLabel, () => []).add(s);
    }

    final rowKeys = byRow.keys.toList()..sort();
    final hallName = widget.showtime.auditoriumName.toUpperCase();

    // Determine layout style based on hall name
    // Style B: Cross double aisle for Duplex / Indulge
    // Style A: Two aisles 3-section (default 12+ cols)
    // Style C: Continental single block (Infinity)
    // Style D: Compact 8 cols (Beanie)
    bool isCrossAisle = hallName.contains('DUPLEX') || hallName.contains('INDULGE');
    bool isContinental = hallName.contains('INFINITY') || hallName.contains('CONTINENTAL') || hallName.contains('BOUTIQUE');

    List<Widget> rowWidgets = [];

    for (int rIdx = 0; rIdx < rowKeys.length; rIdx++) {
      final rKey = rowKeys[rIdx];
      final seatsInRow = byRow[rKey]!
        ..sort((a, b) => a.seatNumber.compareTo(b.seatNumber));

      // Check if we need a horizontal walkway between Row C and Row D (index 2 and 3)
      bool insertHorizontalWalkway = isCrossAisle && rIdx == 3;

      if (insertHorizontalWalkway) {
        rowWidgets.add(
          Container(
            margin: const EdgeInsets.symmetric(vertical: 10),
            height: 20,
            alignment: Alignment.center,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(width: 60, height: 1, color: AppTheme.borderSubtle),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    'MAIN WALKWAY / AISLE',
                    style: TextStyle(color: AppTheme.inkMuted, fontSize: 9, letterSpacing: 2, fontWeight: FontWeight.w700),
                  ),
                ),
                Container(width: 60, height: 1, color: AppTheme.borderSubtle),
              ],
            ),
          ),
        );
      }

      rowWidgets.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Left Row Label
              SizedBox(
                width: 28,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    rKey,
                    style: const TextStyle(color: AppTheme.inkMuted, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Seats and Vertical Aisles
              ..._buildRowSeats(seatsInRow, isCrossAisle, isContinental),
              const SizedBox(width: 12),
              // Right Row Label
              SizedBox(
                width: 28,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    rKey,
                    style: const TextStyle(color: AppTheme.inkMuted, fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: rowWidgets,
    );
  }

  List<Widget> _buildRowSeats(List<ShowtimeSeatModel> seatsInRow, bool isCrossAisle, bool isContinental) {
    final n = seatsInRow.length;
    List<Widget> children = [];

    if (isContinental || n <= 8 && !isCrossAisle) {
      // Continental style or compact 8-col: 2 groups with 1 center aisle
      final half = (n / 2).ceil();
      final leftSeats = seatsInRow.sublist(0, half);
      final rightSeats = seatsInRow.sublist(half);

      children.addAll(leftSeats.map(_buildSeatTile));
      children.add(const SizedBox(width: 24)); // Vertical Aisle
      children.addAll(rightSeats.map(_buildSeatTile));
    } else if (isCrossAisle) {
      // Cross aisle / Duplex: 2 equal halves with central aisle
      final half = (n / 2).ceil();
      final leftSeats = seatsInRow.sublist(0, half);
      final rightSeats = seatsInRow.sublist(half);

      children.addAll(leftSeats.map(_buildSeatTile));
      children.add(const SizedBox(width: 28)); // Central aisle
      children.addAll(rightSeats.map(_buildSeatTile));
    } else {
      // Standard Style A: 3 sections (3 left, center, 3 right)
      final leftCount = n >= 12 ? 3 : (n > 6 ? 2 : 1);
      final rightCount = n >= 12 ? 3 : (n > 6 ? 2 : 1);
      final centerCount = n - leftCount - rightCount;

      final leftSeats = seatsInRow.sublist(0, leftCount);
      final centerSeats = seatsInRow.sublist(leftCount, leftCount + centerCount);
      final rightSeats = seatsInRow.sublist(leftCount + centerCount);

      children.addAll(leftSeats.map(_buildSeatTile));
      children.add(const SizedBox(width: 22));
      children.addAll(centerSeats.map(_buildSeatTile));
      children.add(const SizedBox(width: 22));
      children.addAll(rightSeats.map(_buildSeatTile));
    }

    return children;
  }

  Widget _buildSeatTile(ShowtimeSeatModel seat) {
    final isSelected = _selectedIds.contains(seat.showtimeSeatId);
    final isAvailable = seat.status.trim().toUpperCase() == 'AVAILABLE' && !_submitting;
    final isVip = seat.seatZone.trim().toUpperCase() == 'VIP';

    Color seatBg = const Color(0xFF0F172A);
    Color seatBorder = const Color(0xFF334155);
    Color textCol = const Color(0xFF94A3B8);

    if (isSelected) {
      seatBg = AppTheme.emerald;
      seatBorder = AppTheme.emeraldHover;
      textCol = AppTheme.obsidianInk;
    } else if (isAvailable) {
      seatBg = const Color(0xFF131E35);
      seatBorder = isVip ? AppTheme.emerald : const Color(0xFF475569);
      textCol = isVip ? AppTheme.emerald : const Color(0xFFCBD5E1);
    } else if (seat.status.trim().toUpperCase() == 'HELD') {
      seatBg = AppTheme.amberTint;
      seatBorder = AppTheme.amber;
      textCol = AppTheme.amber;
    } else if (seat.status.trim().toUpperCase() == 'SOLD') {
      seatBg = const Color(0xFF0D1424);
      seatBorder = const Color(0xFF1E293B);
      textCol = const Color(0xFF334155);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: MouseRegion(
        cursor: isAvailable ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: isAvailable ? () => _toggleSeat(seat) : null,
          child: Container(
            width: 36,
            height: 34,
            decoration: BoxDecoration(
              color: seatBg,
              border: Border.all(color: seatBorder, width: (isVip && isAvailable && !isSelected) ? 1.5 : 1.0),
              borderRadius: BorderRadius.circular(6),
              boxShadow: isSelected
                  ? [BoxShadow(color: AppTheme.emerald.withOpacity(0.3), blurRadius: 6, spreadRadius: 1)]
                  : null,
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Seat Backrest indicator at bottom
                Positioned(
                  bottom: 2,
                  left: 4,
                  right: 4,
                  child: Container(
                    height: 3,
                    decoration: BoxDecoration(
                      color: seatBorder.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
                Text(
                  '${seat.seatNumber}',
                  style: AppTheme.monoTabular(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: textCol,
                  ),
                ),
              ],
            ),
          ),
        ),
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
                    'RM ${_totalPrice.toStringAsFixed(2)}',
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.canvas,
        border: Border.all(color: border, width: 1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(color: AppTheme.inkSecondary, fontSize: 11, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
