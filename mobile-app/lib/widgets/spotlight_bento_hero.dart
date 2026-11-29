import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class SpotlightBentoHero extends StatelessWidget {
  final MovieModel movie;
  final VoidCallback onBookTap;
  final VoidCallback? onTrailerTap;
  final VoidCallback? onBookmarkTap;
  final bool isBookmarked;

  const SpotlightBentoHero({
    super.key,
    required this.movie,
    required this.onBookTap,
    this.onTrailerTap,
    this.onBookmarkTap,
    this.isBookmarked = false,
  });

  @override
  Widget build(BuildContext context) {
    final poster = movie.posterUrl ?? '';
    final rating = movie.rating ?? 'U';
    final synopsis = movie.synopsis ?? '';
    final hasTrailer = movie.trailerUrl != null && movie.trailerUrl!.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        border: Border.all(
          color: AppTheme.emerald.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.emerald.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
        child: Stack(
          children: [
            // Backdrop Gradient & Poster Vignette
            Positioned.fill(
              child: Opacity(
                opacity: 0.28,
                child: Image.network(
                  poster,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(color: AppTheme.canvasMuted),
                ),
              ),
            ),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      AppTheme.surface.withValues(alpha: 0.88),
                      AppTheme.surface,
                    ],
                  ),
                ),
              ),
            ),
            // Content
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Top Eyebrow & Bookmark
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppTheme.emeraldTint,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: AppTheme.emeraldBorder),
                        ),
                        child: Text(
                          'FEATURED PREMIERE // SELECTION',
                          style: AppTheme.eyebrow(fontSize: 10, color: AppTheme.emerald),
                        ),
                      ),
                      if (onBookmarkTap != null)
                        IconButton(
                          onPressed: onBookmarkTap,
                          icon: Icon(
                            isBookmarked ? Icons.bookmark : Icons.bookmark_border,
                            color: isBookmarked ? AppTheme.emerald : AppTheme.inkSecondary,
                            size: 20,
                          ),
                          tooltip: 'Toggle Bookmark',
                          constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // Title
                  Text(
                    movie.title,
                    style: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkPrimary,
                      letterSpacing: -0.6,
                      height: 1.15,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  // Malaysia Badges: LPF Rating, Language, Duration
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _buildBadge(rating, isRating: true),
                      if (movie.language.isNotEmpty) _buildBadge(movie.language),
                      _buildBadge('${movie.durationMinutes}m', isMono: true),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Synopsis
                  if (synopsis.isNotEmpty)
                    Text(
                      synopsis,
                      style: const TextStyle(
                        fontFamily: 'Inter',
                        fontSize: 13,
                        color: AppTheme.inkSecondary,
                        height: 1.45,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 20),
                  // Action CTAs
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: onBookTap,
                          style: AppTheme.emeraldPrimaryButtonStyle,
                          icon: const Icon(Icons.confirmation_number_outlined, size: 16, color: AppTheme.canvas),
                          label: const Text('Details & Showtimes'),
                        ),
                      ),
                      if (onTrailerTap != null && hasTrailer) ...[
                        const SizedBox(width: 10),
                        OutlinedButton.icon(
                          onPressed: onTrailerTap,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppTheme.inkPrimary,
                            side: const BorderSide(color: AppTheme.border),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppTheme.radiusInner),
                            ),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18, color: AppTheme.emerald),
                          label: const Text('Trailer'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(String text, {bool isRating = false, bool isMono = false}) {
    Color borderColor = AppTheme.border;
    Color textColor = AppTheme.inkSecondary;
    Color bgColor = AppTheme.surfaceAlt;

    if (isRating) {
      if (text.contains('18') || text.contains('P18')) {
        borderColor = AppTheme.coral.withValues(alpha: 0.5);
        textColor = AppTheme.coral;
        bgColor = AppTheme.coralTint;
      } else if (text.contains('13') || text.contains('16')) {
        borderColor = AppTheme.amber.withValues(alpha: 0.5);
        textColor = AppTheme.amber;
        bgColor = AppTheme.amberTint;
      } else {
        borderColor = AppTheme.emeraldBorder;
        textColor = AppTheme.emerald;
        bgColor = AppTheme.emeraldTint;
      }
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        text.toUpperCase(),
        style: isMono
            ? AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.w700, color: textColor)
            : TextStyle(
                fontFamily: 'Inter',
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: textColor,
                letterSpacing: 0.3,
              ),
      ),
    );
  }
}
