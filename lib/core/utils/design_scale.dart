import 'package:flutter/widgets.dart';

extension DesignScale on BuildContext {
  double get scale => MediaQuery.sizeOf(this).width / 402;
  double figma(double value) => value * scale;
}
