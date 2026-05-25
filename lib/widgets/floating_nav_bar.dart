import 'package:flutter/material.dart';

/// One item in a [FloatingNavBar].
class NavBarItem {
  final IconData icon;
  final String label;

  const NavBarItem({required this.icon, required this.label});
}

/// Dark, pill-shaped bottom navigation bar.
///
/// Inactive tabs render an icon only. The active tab expands into a
/// purple icon + label pill, animated via [AnimatedSize].
class FloatingNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<NavBarItem> items;

  const FloatingNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  // Visual tokens — kept here so the look stays consistent.
  static const Color _barColor = Colors.white;
  static const LinearGradient _primaryGradient = LinearGradient(
    colors: [Color(0xFF09637E), Color(0xFF088395)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );
  static const Color _inactiveIconColor = Color(0xFF09637E);

  @override
  Widget build(BuildContext context) {
    // SafeArea already reserves the bottom inset (gesture/navigation bar), so
    // we only add a small visual gap on top of it. Adding the inset again here
    // double-counts it and leaves a large empty strip below the bar on phones
    // with a tall gesture inset.
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: _barColor,
            borderRadius: BorderRadius.circular(64),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(items.length, (i) {
                return _NavItemTile(
                  item: items[i],
                  active: i == currentIndex,
                  activeGradient: _primaryGradient,
                  iconColor: (i == currentIndex) ? Colors.white : _inactiveIconColor,
                  onTap: () => onTap(i),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItemTile extends StatelessWidget {
  final NavBarItem item;
  final bool active;
  final Gradient activeGradient;
  final Color iconColor;
  final VoidCallback onTap;

  const _NavItemTile({
    required this.item,
    required this.active,
    required this.activeGradient,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: active ? null : Colors.transparent,
          gradient: active ? activeGradient : null,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.icon, color: iconColor, size: 26),
            // AnimatedSize collapses the label to width 0 when inactive,
            // so tapping a tab smoothly grows the pill.
            ClipRect(
              child: AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                child: active
                    ? Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Text(
                          item.label,
                          style: TextStyle(
                            color: iconColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
