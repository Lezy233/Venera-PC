import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

/// True while a workspace tab is being dragged to reorder (horizontal strip or
/// vertical list). Shared so the collapsed bookshelf preview can stay open
/// while the pointer leaves the panel mid-drag.
final ValueNotifier<bool> workspaceTabDragActive = ValueNotifier<bool>(false);

/// Global pointer position at which a held vertical tab drag was released, or
/// null when the release did not come from a held vertical drag.
///
/// The bookshelf preview reads this once [workspaceTabDragActive] turns false
/// to decide whether the drop happened inside its floating panel. Horizontal
/// tab drags never populate it, so their behaviour is unchanged.
final ValueNotifier<Offset?> workspaceTabDragReleasePosition =
    ValueNotifier<Offset?>(null);
