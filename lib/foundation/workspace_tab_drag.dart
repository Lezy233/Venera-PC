import 'package:flutter/foundation.dart';

/// True while a workspace tab is being dragged to reorder (horizontal strip or
/// vertical list). Shared so the collapsed bookshelf preview can stay open
/// while the pointer leaves the panel mid-drag.
final ValueNotifier<bool> workspaceTabDragActive = ValueNotifier<bool>(false);
