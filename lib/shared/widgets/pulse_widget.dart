import 'package:flutter/material.dart';

class PulseWidget extends StatefulWidget {
  final Widget child;
  final bool isPulsing;

  const PulseWidget({super.key, required this.child, this.isPulsing = true});

  @override
  State<PulseWidget> createState() => _PulseWidgetState();
}

class _PulseWidgetState extends State<PulseWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void didUpdateWidget(PulseWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isPulsing && !oldWidget.isPulsing) {
      _controller.repeat();
    } else if (!widget.isPulsing && oldWidget.isPulsing) {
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
    if (!widget.isPulsing) return widget.child;

    return CustomPaint(
      painter: _PulsePainter(_controller),
      child: widget.child,
    );
  }
}

class _PulsePainter extends CustomPainter {
  final Animation<double> _animation;

  _PulsePainter(this._animation) : super(repaint: _animation);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = Colors.deepPurple.withValues(
        alpha: 0.3 * (1 - _animation.value),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    final double maxRadius = size.width; // Pulse expands to width
    final double radius = maxRadius * _animation.value;

    final Offset center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, radius, paint);

    // Second ripple
    final double radius2 = maxRadius * ((_animation.value + 0.5) % 1.0);
    final Paint paint2 = Paint()
      ..color = Colors.deepPurple.withValues(
        alpha: 0.3 * (1 - ((_animation.value + 0.5) % 1.0)),
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;

    canvas.drawCircle(center, radius2, paint2);
  }

  @override
  bool shouldRepaint(_PulsePainter oldDelegate) => true;
}
