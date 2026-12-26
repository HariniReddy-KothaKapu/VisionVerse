import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ResultDisplay extends StatelessWidget {
  final String result;
  final String? label;
  final VoidCallback? onRepeat;
  final VoidCallback? onRetake;
  final VoidCallback? onHome;

  const ResultDisplay({
    super.key,
    required this.result,
    this.label,
    this.onRepeat,
    this.onRetake,
    this.onHome,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.surfaceVariant,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.primary.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label != null) ...[
            Text(
              label!,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 8),
          ],
          Semantics(
            liveRegion: true,
            child: Text(
              result,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (onRepeat != null)
                _ActionButton(
                  icon: Icons.volume_up,
                  label: 'Repeat',
                  onPressed: onRepeat!,
                ),
              if (onRetake != null)
                _ActionButton(
                  icon: Icons.camera_alt,
                  label: 'Retake',
                  onPressed: onRetake!,
                ),
              if (onHome != null)
                _ActionButton(
                  icon: Icons.home,
                  label: 'Home',
                  onPressed: onHome!,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label button',
      button: true,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 20),
        label: Text(label),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.accent,
          side: const BorderSide(color: AppTheme.accent),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          minimumSize: const Size(80, 48),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
