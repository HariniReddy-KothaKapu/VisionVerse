import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class StatusBanner extends StatelessWidget {
  final String message;
  final bool isError;
  final bool isSuccess;

  const StatusBanner({
    super.key,
    required this.message,
    this.isError = false,
    this.isSuccess = false,
  });

  @override
  Widget build(BuildContext context) {
    Color bg;
    IconData icon;
    if (isError) {
      bg = AppTheme.error.withOpacity(0.9);
      icon = Icons.error_outline;
    } else if (isSuccess) {
      bg = AppTheme.success.withOpacity(0.9);
      icon = Icons.check_circle_outline;
    } else {
      bg = AppTheme.surfaceVariant;
      icon = Icons.info_outline;
    }

    return Semantics(
      liveRegion: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
