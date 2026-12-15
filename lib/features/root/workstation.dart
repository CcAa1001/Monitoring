import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Presentation guard. Backend authorization is independent of screen size.
bool workstation(BuildContext context) =>
    MediaQuery.sizeOf(context).width >= 900 &&
    defaultTargetPlatform != TargetPlatform.android &&
    defaultTargetPlatform != TargetPlatform.iOS;
