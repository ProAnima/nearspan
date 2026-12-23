// The platform a test draws for. Flutter's tests run as Android wherever they
// run, and Android and Windows size controls differently: a phone gives every
// button 48 px to touch, Windows draws them compact. A page checked at the
// size of a computer window must therefore be checked as Windows too.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Windows from the narrowest window of the app (900) on, a phone below.
TargetPlatform platformAt(double width) => width >= 900 ? TargetPlatform.windows : TargetPlatform.android;

/// The same as a `variant` of `testWidgets`.
TargetPlatformVariant variantAt(num width) => TargetPlatformVariant.only(platformAt(width.toDouble()));
