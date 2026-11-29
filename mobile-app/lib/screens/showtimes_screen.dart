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
          'Screenings // ${widget.movie.title}',
          style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.inkPrimary),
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
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.emerald,
                        foregroundColor: AppTheme.obsidianInk,
                      ),
                      onPressed: () {
                        setState(() {
                          _future = Future.wait([
                            ApiClient.instance.getShowtimes(widget.movie.id),
                            ApiClient.instance.getCinemas(),
                          ]);
                        });
                      },
                      child: const Text('Try Again', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ),
            );
          }

          final allShowtimes = snap.data![0] as List<ShowtimeModel>;
          final cinemas = snap.data![1] as List<CinemaModel>;
          final cinemaById = {for (final c in cinemas) c.id: c};

          final filtered = (_ignoreLocationFilter || loc == 'All Locations')
              ? allShowtimes
              : allShowtimes.where((st) => cinemaById[st.cinemaId]?.city == loc).toList();

          return Column(
            children: [
              // SCHEDULE // SELECT DATE Eyebrow Bar
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppTheme.canvasMuted,
                  border: Border(bottom: BorderSide(color: AppTheme.border, width: 1)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Icon(Icons.location_on, size: 16, color: AppTheme.emerald),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'SCHEDULE // LOCATION: ${_ignoreLocationFilter ? "All Locations" : loc}'.toUpperCase(),
                              style: AppTheme.eyebrow(fontSize: 11, color: AppTheme.inkSecondary),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (loc != 'All Locations')
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: AppTheme.emerald),
                        onPressed: () => setState(() { _ignoreLocationFilter = !_ignoreLocationFilter; }),
                        child: Text(_ignoreLocationFilter ? 'Filter by $loc' : 'Show All Cities', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.movie_outlined, size: 48, color: AppTheme.inkDim),
                              const SizedBox(height: 12),
                              Text('No screenings found in $loc.',
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppTheme.inkPrimary)),
                              if (allShowtimes.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                TextButton(
                                  style: TextButton.styleFrom(foregroundColor: AppTheme.emerald),
                                  onPressed: () => setState(() { _ignoreLocationFilter = true; }),
                                  child: const Text('View screenings in other locations'),
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final st = filtered[i];
                          final c = cinemaById[st.cinemaId];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 14),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              border: Border.all(color: AppTheme.border, width: 1),
                              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${st.cinemaName} — ${st.auditoriumName}',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 16,
                                                color: AppTheme.inkPrimary,
                                              ),
                                            ),
                                            if (c != null) ...[
                                              const SizedBox(height: 3),
                                              Text(
                                                '${c.address}, ${c.city}, ${c.state}',
                                                style: const TextStyle(color: AppTheme.inkSecondary, fontSize: 12),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: AppTheme.emeraldTint,
                                          border: Border.all(color: AppTheme.emeraldBorder, width: 1),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          'MYR ${st.basePrice.toStringAsFixed(2)}',
                                          style: AppTheme.monoTabular(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.emerald,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Divider(height: 1, color: AppTheme.borderSubtle),
                                  ),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          const Icon(Icons.access_time, size: 15, color: AppTheme.emerald),
                                          const SizedBox(width: 6),
                                          Text(
                                            formatMYT(st.startTime),
                                            style: AppTheme.monoTabular(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.inkPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                      ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: AppTheme.emerald,
                                          foregroundColor: AppTheme.obsidianInk,
                                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusInner)),
                                        ),
                                        onPressed: () => Navigator.of(context).push(
                                          MaterialPageRoute(builder: (_) => SeatMapScreen(showtime: st)),
                                        ),
                                        child: const Text('Select Seats', style: TextStyle(fontWeight: FontWeight.w700)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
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
