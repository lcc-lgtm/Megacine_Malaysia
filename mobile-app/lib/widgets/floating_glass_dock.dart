import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class FloatingGlassDock extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool hasUnreadTickets;

  const FloatingGlassDock({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.hasUnreadTickets = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('bottom-nav-dock'),
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF0B1120),
        border: Border(
          top: BorderSide(color: AppTheme.border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          width: double.infinity,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Material(
                  color: Colors.transparent,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      _buildItem(0, 'Explore', Icons.explore_outlined, Icons.explore),
                      _buildItem(1, 'Venues', Icons.theaters_outlined, Icons.theaters),
                      _buildItem(
                        2,
                        'Tickets',
                        Icons.confirmation_number_outlined,
                        Icons.confirmation_number,
                        hasBadge: hasUnreadTickets,
                      ),
                      _buildItem(3, 'CineAI', Icons.psychology_outlined, Icons.psychology),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildItem(
    int index,
    String label,
    IconData iconOutlined,
    IconData iconFilled, {
    bool hasBadge = false,
  }) {
    final isSelected = currentIndex == index;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => onTap(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: 52,
            decoration: BoxDecoration(
              color: isSelected
                  ? AppTheme.emerald.withValues(alpha: 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(
                      isSelected ? iconFilled : iconOutlined,
                      size: 21,
                      color: isSelected ? AppTheme.emerald : AppTheme.inkMuted,
                    ),
                    if (hasBadge)
                      Positioned(
                        top: -2,
                        right: -4,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppTheme.amber,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                    color: isSelected ? AppTheme.emerald : AppTheme.inkMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
