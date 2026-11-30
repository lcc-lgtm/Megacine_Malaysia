import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'film_detail_screen.dart';

class CinemaMoviesScreen extends StatefulWidget {
  final CinemaModel cinema;
  const CinemaMoviesScreen({super.key, required this.cinema});

  @override
  State<CinemaMoviesScreen> createState() => _CinemaMoviesScreenState();
}

class _CinemaMoviesScreenState extends State<CinemaMoviesScreen> {
  bool _loading = true;
  String? _error;
  List<MovieModel> _movies = [];
  Map<String, List<ShowtimeModel>> _showtimesByMovie = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ApiClient.instance.getMovies(),
        ApiClient.instance.getShowtimes(null, widget.cinema.id),
      ]);
      final allMovies = results[0] as List<MovieModel>;
      final showtimes = results[1] as List<ShowtimeModel>;

      final map = <String, List<ShowtimeModel>>{};
      for (final st in showtimes) {
        map.putIfAbsent(st.movieId, () => []).add(st);
      }

      final showingMovies = allMovies.where((m) => map.containsKey(m.id)).toList();

      if (mounted) {
        setState(() {
          _movies = showingMovies;
          _showtimesByMovie = map;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cinema;
    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppTheme.emerald))
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Error: $_error', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.coral)),
                          const SizedBox(height: 12),
                          ElevatedButton(onPressed: _loadData, child: const Text('Retry')),
                        ],
                      ),
                    ),
                  )
                : RefreshIndicator(
                    color: AppTheme.emerald,
                    onRefresh: _loadData,
                    child: ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      itemCount: _movies.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) {
                        if (i == 0) {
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
                                Text('${c.city.toUpperCase()} · ${c.state.toUpperCase()}', style: AppTheme.eyebrow(color: AppTheme.emerald)),
                                const SizedBox(height: 6),
                                Text(c.address, style: const TextStyle(fontSize: 13, color: AppTheme.inkSecondary)),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: c.auditoriums
                                      .map(
                                        (a) => Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppTheme.canvasMuted,
                                            borderRadius: BorderRadius.circular(6),
                                            border: Border.all(color: AppTheme.border),
                                          ),
                                          child: Text(
                                            a.name,
                                            style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkPrimary),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Showing ${_movies.length} exclusive titles at this venue',
                                  style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkMuted),
                                ),
                              ],
                            ),
                          );
                        }

                        final m = _movies[i - 1];
                        final sts = _showtimesByMovie[m.id] ?? [];
                        return InkWell(
                          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FilmDetailScreen(movie: m, initiallyBookmarked: false),
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                                  child: m.posterUrl != null && m.posterUrl!.isNotEmpty
                                      ? Image.network(
                                          m.posterUrl!,
                                          width: 72,
                                          height: 104,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, _, _) => Container(
                                            width: 72,
                                            height: 104,
                                            color: AppTheme.canvasMuted,
                                            child: const Icon(Icons.movie_outlined, color: AppTheme.inkMuted),
                                          ),
                                        )
                                      : Container(
                                          width: 72,
                                          height: 104,
                                          color: AppTheme.canvasMuted,
                                          child: const Icon(Icons.movie_outlined, color: AppTheme.inkMuted),
                                        ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        m.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${m.genre ?? 'Feature'} · ${m.durationMinutes} min · ${m.rating ?? 'NR'}',
                                        style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkMuted),
                                      ),
                                      if (m.director != null && m.director!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'Dir: ${m.director}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(fontSize: 12, color: AppTheme.inkSecondary),
                                        ),
                                      ],
                                      const SizedBox(height: 8),
                                      Text(
                                        '${sts.length} screenings available',
                                        style: AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.emerald),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right, color: AppTheme.inkMuted),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
      ),
    );
  }
}
