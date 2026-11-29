import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'seat_map_screen.dart';

class ShowtimesScreen extends StatefulWidget {
  final MovieModel movie;
  const ShowtimesScreen({super.key, required this.movie});

  @override
  State<ShowtimesScreen> createState() => _ShowtimesScreenState();
}

class _ShowtimesScreenState extends State<ShowtimesScreen> {
  late Future<List<dynamic>> _future;
  bool _ignoreLocationFilter = false;
  String _selectedDate = 'All';

  @override
  void initState() {
    super.initState();
    _future = Future.wait([
      ApiClient.instance.getShowtimes(widget.movie.id),
      ApiClient.instance.getCinemas(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final loc = ApiClient.instance.selectedLocation;
    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        backgroundColor: AppTheme.surface,
        foregroundColor: AppTheme.inkPrimary,
        title: Text(
          'SCREENINGS // ${widget.movie.title.toUpperCase()}',
          style: AppTheme.eyebrow(fontSize: 12, color: AppTheme.inkPrimary),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppTheme.emerald),
            );
          }
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline, size: 40, color: AppTheme.coral),
                    const SizedBox(height: 12),
                    const Text('Failed to load screenings', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: AppTheme.inkPrimary)),
                    const SizedBox(height: 6),
                    Text('${snap.error}'.replaceFirst('Exception: ', ''),
                        textAlign: TextAlign.center, style: AppTheme.monoTabular(fontSize: 12, color: AppTheme.inkSecondary)),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      style: AppTheme.emeraldPrimaryButtonStyle,
                      onPressed: () {
                        setState(() {
                          _future = Future.wait([
                            ApiClient.instance.getShowtimes(widget.movie.id),
                            ApiClient.instance.getCinemas(),
                          ]);
                        });
                      },
                      child: const Text('Try Again'),
                    ),
                  ],
                ),
              ),
            );
          }

          final allShowtimes = snap.data![0] as List<ShowtimeModel>;
          final cinemas = snap.data![1] as List<CinemaModel>;
          final cinemaById = {for (final c in cinemas) c.id: c};

          final dates = <String>{
            'All',
            ...allShowtimes.map((st) => formatMYT(st.startTime).split(' ').first).where((d) => d.isNotEmpty),
          }.toList();

          final filtered = allShowtimes.where((st) {
            final dateStr = formatMYT(st.startTime).split(' ').first;
            if (_selectedDate != 'All' && dateStr != _selectedDate) return false;
            if (!_ignoreLocationFilter && loc != 'All Locations') {
              final c = cinemaById[st.cinemaId];
              if (c?.city != loc) return false;
            }
            return true;
          }).toList();

          return Column(
            children: [
              // SCHEDULE // SELECT DATE Eyebrow Bar & Location Filter Toggle
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppTheme.surface,
                  border: Border(bottom: BorderSide(color: AppTheme.border, width: 1)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 14, color: AppTheme.emerald),
                        const SizedBox(width: 6),
                        Text(
                          _ignoreLocationFilter ? 'All Locations' : loc,
                          style: AppTheme.monoTabular(fontSize: 12, color: AppTheme.inkPrimary),
                        ),
                      ],
                    ),
                    TextButton(
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 0)),
                      onPressed: () => setState(() { _ignoreLocationFilter = !_ignoreLocationFilter; }),
                      child: Text(
                        _ignoreLocationFilter ? 'Filter by $loc' : 'Show All Locations',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.emerald),
                      ),
                    ),
                  ],
                ),
              ),
              // Date Chips
              if (dates.length > 1)
                Container(
                  height: 52,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      ...dates.map((d) {
                        final sel = _selectedDate == d;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            onTap: () => setState(() { _selectedDate = d; }),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: sel ? AppTheme.emerald : AppTheme.surface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: sel ? AppTheme.emerald : AppTheme.border),
                              ),
                              child: Text(
                                d,
                                style: TextStyle(
                                  fontFamily: 'JetBrains Mono',
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: sel ? AppTheme.obsidianInk : AppTheme.inkSecondary,
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
              // Showtimes List
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.event_busy, size: 36, color: AppTheme.inkMuted),
                              const SizedBox(height: 10),
                              const Text('No screenings scheduled for this filter', style: TextStyle(color: AppTheme.inkSecondary, fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextButton(
                                onPressed: () => setState(() {
                                  _selectedDate = 'All';
                                  _ignoreLocationFilter = true;
                                }),
                                child: const Text('Show All Screenings', style: TextStyle(color: AppTheme.emerald)),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
                        itemCount: filtered.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (_, i) {
                          final st = filtered[i];
                          final c = cinemaById[st.cinemaId];
                          final cinemaName = c?.name ?? st.cinemaName;
                          final cinemaLocation = c != null ? '${c.city}, ${c.state}' : 'Malaysia';
                          final formattedTime = formatMYT(st.startTime);

                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        cinemaName,
                                        style: const TextStyle(
                                          fontFamily: 'Inter',
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.inkPrimary,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: AppTheme.emeraldTint,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppTheme.emeraldBorder),
                                      ),
                                      child: Text(
                                        st.auditoriumName.isNotEmpty ? st.auditoriumName : '2D Hall',
                                        style: AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.w700, color: AppTheme.emerald),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  cinemaLocation,
                                  style: const TextStyle(fontSize: 12, color: AppTheme.inkSecondary),
                                ),
                                const SizedBox(height: 12),
                                const Divider(color: AppTheme.borderSubtle, height: 1),
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formattedTime,
                                          style: AppTheme.monoTabular(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.inkPrimary),
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Text(
                                              'RM ',
                                              style: TextStyle(
                                                fontFamily: 'JetBrains Mono',
                                                fontSize: 11,
                                                fontWeight: FontWeight.w500,
                                                color: AppTheme.emerald,
                                              ),
                                            ),
                                            Text(
                                              st.basePrice.toStringAsFixed(2),
                                              style: AppTheme.monoTabular(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.emerald),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    ElevatedButton(
                                      style: AppTheme.emeraldPrimaryButtonStyle,
                                      onPressed: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => SeatMapScreen(showtime: st),
                                        ),
                                      ),
                                      child: const Text('Select Seats'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
