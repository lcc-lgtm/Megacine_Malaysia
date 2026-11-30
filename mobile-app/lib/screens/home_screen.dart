import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../utils/password_helper.dart';
import '../widgets/floating_glass_dock.dart';
import '../widgets/spotlight_bento_hero.dart';
import 'ai_assistant_screen.dart';
import 'auth_screen.dart';
import 'film_detail_screen.dart';
import 'my_tickets_screen.dart';
import 'participating_theaters_screen.dart';

class HomeScreen extends StatefulWidget {
  final int initialTab;
  const HomeScreen({super.key, this.initialTab = 0});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin {
  late int _tabIndex;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _bookmarkedOnly = false;
  bool _loading = true;
  String _selectedGenre = 'All';
  String _selectedLang = 'All';

  List<MovieModel> _allMovies = [];
  RecommendationsModel? _recs;
  List<CinemaModel> _cinemas = [];
  List<OrderModel> _myOrders = [];
  Map<String, Set<String>> _cinemaMovieIds = {};

  late AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);
    _loadHomeData();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadHomeData() async {
    setState(() { _loading = true; });
    try {
      await ApiClient.instance.initPrefs();
      final moviesFuture = ApiClient.instance.getMovies();
      final recsFuture = ApiClient.instance.getRecommendations();
      final cinemasFuture = ApiClient.instance.getCinemas();
      final ordersFuture = ApiClient.instance.getMyOrders().catchError((_) => <OrderModel>[]);
      final showtimesFuture = ApiClient.instance.getShowtimes().catchError((_) => <ShowtimeModel>[]);

      final results = await Future.wait([
        moviesFuture,
        recsFuture,
        cinemasFuture,
        ordersFuture,
        showtimesFuture,
      ]);
      final showtimes = results[4] as List<ShowtimeModel>;
      final map = <String, Set<String>>{};
      for (final st in showtimes) {
        map.putIfAbsent(st.cinemaId, () => <String>{}).add(st.movieId);
      }
      if (mounted) {
        setState(() {
          _allMovies = results[0] as List<MovieModel>;
          _recs = results[1] as RecommendationsModel;
          _cinemas = results[2] as List<CinemaModel>;
          _myOrders = results[3] as List<OrderModel>;
          _cinemaMovieIds = map;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.coral),
        );
      }
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  Future<void> _pickLocation() async {
    final options = <String>{
      'All Locations',
      ..._cinemas.map((c) => c.name).where((n) => n.isNotEmpty),
      ..._cinemas.map((c) => c.city).where((c) => c.isNotEmpty),
    }.toList();
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: AppTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Text(
                'SELECT // MALAYSIA LOCATION',
                style: AppTheme.eyebrow(color: AppTheme.emerald),
              ),
            ),
            ...options.map((city) {
              final isSelected = city == ApiClient.instance.selectedLocation;
              return ListTile(
                leading: Icon(
                  isSelected ? Icons.check_circle : Icons.location_city_outlined,
                  color: isSelected ? AppTheme.emerald : AppTheme.inkSecondary,
                ),
                title: Text(
                  city,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? AppTheme.emerald : AppTheme.inkPrimary,
                  ),
                ),
                onTap: () => Navigator.pop(context, city),
              );
            }),
          ],
        ),
      ),
    );
    if (chosen != null) {
      await ApiClient.instance.saveLocation(chosen);
      if (mounted) setState(() {});
    }
  }

  Future<void> _toggleBookmark(MovieModel m) async {
    final isBm = _recs?.bookmarkedMovieIds.contains(m.id) ?? false;
    try {
      await ApiClient.instance.toggleBookmark(m.id, isBm);
      final updated = await ApiClient.instance.getRecommendations();
      if (mounted) setState(() { _recs = updated; });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString()), backgroundColor: AppTheme.coral),
        );
      }
    }
  }

  Future<void> _showSetPasswordDialog() async {
    final pwdCtrl = TextEditingController();
    String suggested = PasswordHelper.generateRandom12();
    bool saving = false;
    String? errMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlgState) => AlertDialog(
          backgroundColor: AppTheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            side: const BorderSide(color: AppTheme.border),
          ),
          title: const Text('Set / Update Login Password', style: TextStyle(color: AppTheme.inkPrimary, fontSize: 18, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Link a secure password to your account for dual Google & Email login capability.',
                style: TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppTheme.inkSecondary, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: pwdCtrl,
                maxLength: 12,
                style: AppTheme.monoTabular(fontSize: 13, color: AppTheme.inkPrimary),
                decoration: const InputDecoration(
                  labelText: 'Password (8–12 chars)',
                  labelStyle: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Suggested: $suggested',
                      style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.emerald),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setDlgState(() { pwdCtrl.text = suggested; }),
                    child: const Text('Apply', style: TextStyle(color: AppTheme.emerald)),
                  ),
                ],
              ),
              if (errMsg != null) ...[
                const SizedBox(height: 8),
                Text(errMsg!, style: const TextStyle(color: AppTheme.coral, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(ctx),
              child: const Text('Cancel', style: TextStyle(color: AppTheme.inkMuted)),
            ),
            ElevatedButton(
              style: AppTheme.emeraldPrimaryButtonStyle,
              onPressed: saving
                  ? null
                  : () async {
                      final p = pwdCtrl.text;
                      if (!PasswordHelper.isValid(p)) {
                        setDlgState(() { errMsg = 'Must be 8–12 chars using a-z, A-Z, 0-9, #, \$'; });
                        return;
                      }
                      setDlgState(() { saving = true; errMsg = null; });
                      try {
                        await ApiClient.instance.setLoginPassword(p);
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        if (!mounted) return;
                        setState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Password linked securely!')),
                        );
                      } catch (e) {
                        setDlgState(() {
                          saving = false;
                          errMsg = e.toString().replaceFirst('Exception: ', '');
                        });
                      }
                    },
              child: Text(saving ? 'Saving...' : 'Save Password'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasUnreadTickets = _myOrders.any((t) => t.status == 'PENDING_PAYMENT' || t.status == 'CONFIRMED');
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        backgroundColor: AppTheme.glassSurface,
        title: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: const BoxDecoration(
                color: AppTheme.emerald,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _tabIndex == 0
                    ? 'MEGACINE // MALAYSIA'
                    : _tabIndex == 1
                        ? 'SCHEDULE // HUB'
                        : _tabIndex == 2
                            ? 'MY TICKETS'
                            : 'CINEAI // CONCIERGE',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.inkPrimary),
              ),
            ),
          ],
        ),
        actions: [
          if (_tabIndex == 0)
            TextButton.icon(
              icon: const Icon(Icons.location_on_outlined, size: 16, color: AppTheme.emerald),
              label: Text(
                ApiClient.instance.selectedLocation,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppTheme.inkPrimary, fontWeight: FontWeight.w600),
              ),
              onPressed: _pickLocation,
            ),
          IconButton(
            tooltip: 'Refresh Data',
            icon: const Icon(Icons.refresh, size: 18, color: AppTheme.inkSecondary),
            onPressed: _loadHomeData,
          ),
          IconButton(
            tooltip: 'Account & Security',
            icon: const Icon(Icons.manage_accounts_outlined, size: 18, color: AppTheme.inkSecondary),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppTheme.surface,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                ),
                builder: (_) => SafeArea(child: _buildSettingsTab()),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppTheme.border),
        ),
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildExploreTab(),
          const ParticipatingTheatersScreen(),
          const MyTicketsScreen(),
          AiAssistantScreen(allMovies: _allMovies, bookmarkedIds: _recs?.bookmarkedMovieIds ?? {}),
        ],
      ),
      bottomNavigationBar: keyboardOpen
          ? null
          : FloatingGlassDock(
              currentIndex: _tabIndex,
              onTap: (idx) => setState(() { _tabIndex = idx; }),
              hasUnreadTickets: hasUnreadTickets,
            ),
    );
  }

  Widget _buildExploreTab() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: AppTheme.emerald));
    }
    final bmIds = _recs?.bookmarkedMovieIds ?? {};
    final q = _searchQuery.toLowerCase();

    final loc = ApiClient.instance.selectedLocation;
    Set<String>? allowedMovieIds;
    if (loc != 'All Locations' && _cinemaMovieIds.isNotEmpty) {
      final matchingCinemaIds = _cinemas
          .where((c) => c.name == loc || c.city == loc)
          .map((c) => c.id)
          .toSet();
      if (matchingCinemaIds.isNotEmpty) {
        allowedMovieIds = <String>{};
        for (final cid in matchingCinemaIds) {
          allowedMovieIds.addAll(_cinemaMovieIds[cid] ?? const <String>{});
        }
      }
    }

    final locationMovies = allowedMovieIds == null
        ? _allMovies
        : _allMovies.where((m) => allowedMovieIds!.contains(m.id)).toList();

    final genres = <String>{'All', ...locationMovies.map((m) => m.genre ?? '').where((g) => g.isNotEmpty)}.toList();

    final filtered = locationMovies.where((m) {
      if (_bookmarkedOnly && !bmIds.contains(m.id)) return false;
      if (_selectedGenre != 'All' && m.genre != _selectedGenre) return false;
      if (_selectedLang != 'All' && m.language != _selectedLang) return false;
      if (q.isEmpty) return true;
      return m.title.toLowerCase().contains(q) || (m.genre ?? '').toLowerCase().contains(q);
    }).toList();

    final spotlightMovie = locationMovies.isNotEmpty ? locationMovies.first : null;

    return RefreshIndicator(
      color: AppTheme.emerald,
      onRefresh: _loadHomeData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          // Search Bar & Bookmark Filter Toggle
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  style: const TextStyle(fontSize: 13, color: AppTheme.inkPrimary),
                  onChanged: (val) => setState(() { _searchQuery = val; }),
                  decoration: InputDecoration(
                    hintText: 'Search films, genres, cinemas...',
                    hintStyle: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
                    prefixIcon: const Icon(Icons.search, size: 18, color: AppTheme.inkMuted),
                    filled: true,
                    fillColor: AppTheme.surface,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                      borderSide: const BorderSide(color: AppTheme.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                      borderSide: const BorderSide(color: AppTheme.emerald),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Container(
                decoration: BoxDecoration(
                  color: _bookmarkedOnly ? AppTheme.emeraldTint : AppTheme.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                  border: Border.all(color: _bookmarkedOnly ? AppTheme.emerald : AppTheme.border),
                ),
                child: IconButton(
                  onPressed: () => setState(() { _bookmarkedOnly = !_bookmarkedOnly; }),
                  icon: Icon(
                    _bookmarkedOnly ? Icons.bookmark : Icons.bookmark_border,
                    color: _bookmarkedOnly ? AppTheme.emerald : AppTheme.inkSecondary,
                    size: 20,
                  ),
                  tooltip: 'Filter Bookmarked',
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Genre & Language Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ...genres.map((g) {
                  final sel = _selectedGenre == g;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: sel,
                      label: Text(g),
                      labelStyle: TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 12,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                        color: sel ? AppTheme.obsidianInk : AppTheme.inkSecondary,
                      ),
                      backgroundColor: AppTheme.surface,
                      selectedColor: AppTheme.emerald,
                      checkmarkColor: AppTheme.obsidianInk,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: BorderSide(color: sel ? AppTheme.emerald : AppTheme.border),
                      ),
                      onSelected: (_) => setState(() { _selectedGenre = g; }),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Spotlight Bento Hero Card (First Movie)
          if (spotlightMovie != null && _searchQuery.isEmpty && !_bookmarkedOnly && _selectedGenre == 'All') ...[
            SpotlightBentoHero(
              movie: spotlightMovie,
              isBookmarked: bmIds.contains(spotlightMovie.id),
              onBookmarkTap: () => _toggleBookmark(spotlightMovie),
              onBookTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => FilmDetailScreen(movie: spotlightMovie, initiallyBookmarked: bmIds.contains(spotlightMovie.id))),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('ALL SCREENINGS // CATALOGUE', style: AppTheme.eyebrow(color: AppTheme.emerald)),
                Text('${filtered.length} films', style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkMuted)),
              ],
            ),
            const SizedBox(height: 12),
          ],

          // Movie Grid (Asymmetric Bento / Grid Cards)
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              alignment: Alignment.center,
              child: Column(
                children: [
                  const Icon(Icons.movie_filter_outlined, size: 40, color: AppTheme.inkMuted),
                  const SizedBox(height: 12),
                  const Text('No movies matching criteria', style: TextStyle(color: AppTheme.inkSecondary, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => setState(() {
                      _searchCtrl.clear();
                      _searchQuery = '';
                      _bookmarkedOnly = false;
                      _selectedGenre = 'All';
                      _selectedLang = 'All';
                    }),
                    child: const Text('Reset Filters', style: TextStyle(color: AppTheme.emerald)),
                  ),
                ],
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 0.64,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
              ),
              itemCount: filtered.length,
              itemBuilder: (_, i) {
                final m = filtered[i];
                final isBm = bmIds.contains(m.id);
                return InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => FilmDetailScreen(movie: m, initiallyBookmarked: isBm)),
                  ),
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(color: AppTheme.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Poster & Bookmark
                        Expanded(
                          child: Stack(
                            children: [
                              ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                                child: SizedBox.expand(
                                  child: Image.network(
                                    m.posterUrl ?? '',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(color: AppTheme.canvasMuted),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 8,
                                right: 8,
                                child: InkWell(
                                  onTap: () => _toggleBookmark(m),
                                  borderRadius: BorderRadius.circular(20),
                                  child: Container(
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surface.withValues(alpha: 0.85),
                                      shape: BoxShape.circle,
                                      border: Border.all(color: AppTheme.border),
                                    ),
                                    child: Icon(
                                      isBm ? Icons.bookmark : Icons.bookmark_border,
                                      size: 16,
                                      color: isBm ? AppTheme.emerald : AppTheme.inkPrimary,
                                    ),
                                  ),
                                ),
                              ),
                              if ((m.rating ?? '').isNotEmpty)
                                Positioned(
                                  top: 8,
                                  left: 8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppTheme.surface.withValues(alpha: 0.85),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: AppTheme.border),
                                    ),
                                    child: Text(
                                      m.rating ?? '',
                                      style: AppTheme.monoTabular(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.emerald),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        // Details
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      m.genre ?? 'General',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontFamily: 'Inter',
                                        fontSize: 11,
                                        color: AppTheme.inkMuted,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${m.durationMinutes}m',
                                    style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkSecondary),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('ACCOUNT // SECURITY', style: AppTheme.eyebrow(color: AppTheme.emerald)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            border: Border.all(color: AppTheme.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Authentication Credentials',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppTheme.inkPrimary),
              ),
              const SizedBox(height: 6),
              const Text(
                'Manage your dual Google and Email login security credentials.',
                style: TextStyle(fontSize: 12, color: AppTheme.inkSecondary),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: AppTheme.emeraldPrimaryButtonStyle,
                onPressed: _showSetPasswordDialog,
                icon: const Icon(Icons.lock_reset, size: 16, color: AppTheme.obsidianInk),
                label: const Text('Set / Update Password'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTheme.coral,
                  side: const BorderSide(color: AppTheme.border),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                  ),
                ),
                onPressed: () {
                  ApiClient.instance.logout();
                  if (!context.mounted) return;
                  Navigator.of(context).pushAndRemoveUntil(
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                    (_) => false,
                  );
                },
                icon: const Icon(Icons.logout, size: 16),
                label: const Text('Log Out'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
