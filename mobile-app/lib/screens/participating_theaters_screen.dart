import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'cinema_movies_screen.dart';

class ParticipatingTheatersScreen extends StatelessWidget {
  final bool embeddedInShell;
  final VoidCallback? onSwitchTab;

  const ParticipatingTheatersScreen({
    super.key,
    this.embeddedInShell = false,
    this.onSwitchTab,
  });

  @override
  Widget build(BuildContext context) {
    final content = FutureBuilder<List<CinemaModel>>(
      future: ApiClient.instance.getCinemas(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.emerald));
        }
        if (snap.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                'Error: ${snap.error}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.coral),
              ),
            ),
          );
        }
        final cinemas = snap.data ?? [];
        if (cinemas.isEmpty) {
          return const Center(
            child: Text(
              'No participating theaters found.',
              style: TextStyle(color: AppTheme.inkSecondary),
            ),
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
          itemCount: cinemas.length + 1,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (_, i) {
            if (i == 0) {
              return Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('VENUES // MALAYSIA NETWORK', style: AppTheme.eyebrow(color: AppTheme.emerald)),
                  Text('${cinemas.length} locations', style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkMuted)),
                ],
              );
            }
            final c = cinemas[i - 1];
            final hallsCount = c.auditoriums.length;
            final isCurrentLocation = c.city == ApiClient.instance.selectedLocation;

            return InkWell(
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => CinemaMoviesScreen(cinema: c)),
              ),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppTheme.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(
                    color: isCurrentLocation ? AppTheme.emerald : AppTheme.border,
                    width: isCurrentLocation ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.emeraldTint,
                      borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                      border: Border.all(color: AppTheme.emeraldBorder),
                    ),
                    child: const Icon(Icons.theaters_outlined, color: AppTheme.emerald, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'Inter',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.inkPrimary,
                                ),
                              ),
                            ),
                            if (isCurrentLocation)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppTheme.emeraldTint,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: AppTheme.emeraldBorder),
                                ),
                                child: Text('ACTIVE', style: AppTheme.monoTabular(fontSize: 9, fontWeight: FontWeight.w700, color: AppTheme.emerald)),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${c.address}, ${c.city}, ${c.state}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: 'Inter', fontSize: 12, color: AppTheme.inkSecondary, height: 1.35),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppTheme.surfaceAlt,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppTheme.border),
                              ),
                              child: Text('$hallsCount Auditoriums', style: AppTheme.monoTabular(fontSize: 10, color: AppTheme.inkSecondary)),
                            ),
                            ...c.auditoriums.take(3).map((a) => Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppTheme.emeraldTint,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: AppTheme.emeraldBorder),
                              ),
                              child: Text(a.name, style: AppTheme.monoTabular(fontSize: 10, fontWeight: FontWeight.w700, color: AppTheme.emerald)),
                            )),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Icon(Icons.chevron_right, color: AppTheme.inkMuted),
                  ),
                ],
              ),
            ),
            );
          },
        );
      },
    );

    if (embeddedInShell) {
      return content;
    }

    return Scaffold(
      backgroundColor: AppTheme.canvas,
      appBar: AppBar(
        title: Text('Participating Theaters', style: AppTheme.eyebrow(color: AppTheme.inkPrimary)),
        backgroundColor: AppTheme.glassSurface,
      ),
      body: content,
    );
  }
}
