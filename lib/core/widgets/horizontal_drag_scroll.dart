import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Area geser horizontal yang tetap bisa digeser dengan drag mouse di
/// desktop/web, bukan hanya lewat scrollbar atau touchpad.
///
/// Dipakai untuk baris badge/pil yang isinya lebih lebar dari layar.
class HorizontalDragScroll extends StatelessWidget {
  const HorizontalDragScroll({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(
        dragDevices: {
          PointerDeviceKind.touch,
          PointerDeviceKind.mouse,
          PointerDeviceKind.stylus,
          PointerDeviceKind.trackpad,
        },
        scrollbars: false,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        child: child,
      ),
    );
  }
}
