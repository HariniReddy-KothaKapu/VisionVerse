import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class VoiceButton extends StatefulWidget {
  final bool isListening;
  final VoidCallback onPressed;
  final double size;

  const VoiceButton({
    super.key,
    required this.isListening,
    required this.onPressed,
    this.size = 80,
  });

  @override
  State<VoiceButton> createState() => _VoiceButtonState();
}

class _VoiceButtonState extends State<VoiceButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _pulseAnim = Tween<double>(begin: 1.0, end: 1.25).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void didUpdateWidget(VoiceButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isListening) {
      _controller.repeat(reverse: true);
    } else {
      _controller.stop();
      _controller.reset();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.isListening ? AppTheme.listening : AppTheme.primary;
    final icon = widget.isListening ? Icons.mic : Icons.mic_none_rounded;
    final label = widget.isListening ? 'Listening… tap to stop' : 'Tap to speak';

    return Semantics(
      label: label,
      button: true,
      child: ScaleTransition(
        scale: widget.isListening ? _pulseAnim : const AlwaysStoppedAnimation(1.0),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.5),
                  blurRadius: widget.isListening ? 24 : 8,
                  spreadRadius: widget.isListening ? 4 : 0,
                ),
              ],
            ),
            child: Icon(icon, size: widget.size * 0.45, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
