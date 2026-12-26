part of '../chat_shell_screen.dart';

class _RailIcon extends StatelessWidget {
  const _RailIcon({
    required this.icon,
    required this.selectedIcon,
    required this.tooltip,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final IconData selectedIcon;
  final String tooltip;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: IconButton(
          onPressed: onTap,
          style: IconButton.styleFrom(
            minimumSize: const Size(44, 44),
            backgroundColor: selected ? AppTheme.primaryBlue : null,
            foregroundColor: selected ? Colors.white : AppTheme.onRailMuted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          icon: Icon(selected ? selectedIcon : icon, size: 20),
        ),
      ),
    );
  }
}

