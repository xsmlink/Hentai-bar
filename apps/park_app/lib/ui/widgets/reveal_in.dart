import 'package:material_ui/material_ui.dart';

import '../tokens/tokens.dart';

/// 列表进入动效：180 ms 淡入 + 上移 8 dp（`SPEC.md` 11.1）。
class RevealIn extends StatefulWidget {
  const RevealIn({super.key, required this.child});

  final Widget child;

  @override
  State<RevealIn> createState() => _RevealInState();
}

class _RevealInState extends State<RevealIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ParkMotion.list,
  );
  late final Animation<double> _curved = CurvedAnimation(
    parent: _controller,
    curve: ParkMotion.listCurve,
  );

  @override
  void initState() {
    super.initState();
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curved,
      builder: (BuildContext context, Widget? child) {
        final double t = _curved.value;
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1 - t) * ParkMotion.listLift),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
