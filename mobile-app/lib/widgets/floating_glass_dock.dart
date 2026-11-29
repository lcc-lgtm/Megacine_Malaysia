import 'dart:ui';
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
    final isWide = MediaQuery.sizeOf(context).width >= 768;

    if (isWide) {
      // Desktop / Wide Screen Navigation Rail / Top Centered Floating Bar
      return Container(
        height: 64,
        margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: AppTheme.opticalGlassDecoration(borderRadius: 20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildNavItem(0, 'Explore', Icons.explore_outlined, Icons.explore),
            const SizedBox(width: 8),
            _buildNavItem(1, 'Showtimes', Icons.calendar_month_outlined, Icons.calendar_month),
            const SizedBox(width: 8),
            _buildNavItem(2, 'My Tickets', Icons.confirmation_number_outlined, Icons.confirmation_number, hasBadge: hasUnreadTickets),
            const SizedBox(width: 8),
            _buildNavItem(3, 'AI Concierge', Icons.psychology_outlined, Icons.psychology),
          ],
        ),
      );
    }

    // Mobile Bottom Floating Glass Capsule Dock
    return Container(
      height: 66,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      decoration: AppTheme.opticalGlassDecoration(borderRadius: 33),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(33),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildMobileItem(0, 'Explore', Icons.explore_outlined, Icons.explore),
              _buildMobileItem(1, 'Showtimes', Icons.calendar_month_outlined, Icons.calendar_month),
              _buildMobileItem(2, 'Tickets', Icons.confirmation_number_outlined, Icons.confirmation_number, hasBadge: hasUnreadTickets),
              _buildMobileItem(3, 'AI Desk', Icons.psychology_outlined, Icons.psychology),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, String label, IconData iconOutlined, IconData iconFilled, {bool hasBadge = false}) {
    final isSelected = currentIndex == index;
    return InkWell(
      onTap: () => onTap(index),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: AppTheme.microDuration,
        curve: AppTheme.microCurve,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppTheme.emerald : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? iconFilled : iconOutlined,
                  size: 20,
                  color: isSelected ? AppTheme.canvas : AppTheme.inkSecondary,
                ),
                if (hasBadge)
                  Positioned(
                    top: -3,
                    right: -3,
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
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppTheme.canvas : AppTheme.inkSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileItem(int index, String label, IconData iconOutlined, IconData iconFilled, {bool hasBadge = false}) {
    final isSelected = currentIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => onTap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  isSelected ? iconFilled : iconOutlined,
                  size: 22,
                  color: isSelected ? AppTheme.emerald : AppTheme.inkMuted,
                ),
                if (hasBadge)
                  Positioned(
                    top: -2,
                    right: -2,
                    child: Container(
                      width: 7,
                      height: 7,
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
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? AppTheme.emerald : AppTheme.inkMuted,
                letterSpacing: -0.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
