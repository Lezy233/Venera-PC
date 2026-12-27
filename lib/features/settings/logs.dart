import 'package:venera_next/components/file_save_task.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/features/settings/setting_components.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/log.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/components/panel_host.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';

class LogsPage extends StatefulWidget {
  const LogsPage({super.key});

  @override
  State<LogsPage> createState() => _LogsPageState();
}

class _LogsPageState extends State<LogsPage> {
  String logLevelToShow = "all";

  /// Owned by the page so a rebuild keeps one controller instead of leaving
  /// the one created by the previous build attached to a live position.
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var logToShow = logLevelToShow == "all"
        ? Log.logs
        : Log.logs.where((log) => log.level.name == logLevelToShow).toList();
    final inPanel = PanelHostScope.isPanelEntry(context);
    // Page actions keep working inside the floating panel, where the panel
    // header owns the title bar and only offers close.
    final actions = <Widget>[
      IconButton(
        onPressed: () => setState(() {
          final RelativeRect position = RelativeRect.fromLTRB(
            MediaQuery.of(context).size.width,
            MediaQuery.of(context).padding.top + kToolbarHeight,
            0.0,
            0.0,
          );
          showMenu(
            context: context,
            position: position,
            items: [
              PopupMenuItem(
                child: Text("All".tl),
                onTap: () => setState(() => logLevelToShow = "all"),
              ),
              PopupMenuItem(
                child: Text("Information".tl),
                onTap: () => setState(() => logLevelToShow = "info"),
              ),
              PopupMenuItem(
                child: Text("Warning".tl),
                onTap: () => setState(() => logLevelToShow = "warning"),
              ),
              PopupMenuItem(
                child: Text("Error".tl),
                onTap: () => setState(() => logLevelToShow = "error"),
              ),
            ],
          );
        }),
        icon: const Icon(Icons.filter_list_outlined),
      ),
      IconButton(
        onPressed: () => setState(() {
          final RelativeRect position = RelativeRect.fromLTRB(
            MediaQuery.of(context).size.width,
            MediaQuery.of(context).padding.top + kToolbarHeight,
            0.0,
            0.0,
          );
          showMenu(
            context: context,
            position: position,
            items: [
              PopupMenuItem(
                child: Text("Clear".tl),
                onTap: () => setState(() => Log.clear()),
              ),
              PopupMenuItem(
                child: Text("Disable Length Limitation".tl),
                onTap: () {
                  Log.ignoreLimitation = true;
                  context.showMessage(message: "Only valid for this run".tl);
                },
              ),
              PopupMenuItem(
                child: Text("Export".tl),
                onTap: () => saveLog(Log().toString()),
              ),
            ],
          );
        }),
        icon: const Icon(Icons.more_horiz),
      ),
    ];
    final list = LayoutBuilder(
      builder: (context, constraints) => ListView.builder(
        reverse: true,
        controller: _scrollController,
        // A log list is not sliver built, so it centers and caps its content
        // with padding instead: the viewport (and its scrollbar) keeps
        // spanning the whole settings pane. See `design-spec.md` §7.2.
        padding: EdgeInsets.symmetric(
          horizontal: settingsContentHorizontalInset(constraints.maxWidth),
        ),
        itemCount: logToShow.length,
        itemBuilder: (context, index) {
          index = logToShow.length - index - 1;
          final colors = Theme.of(context).colorScheme;
          // The level badge's surface and label travel together: error /
          // warning / info each pair a container with its own "on" role, so
          // the label stays readable in both themes (`design-spec.md` §2.6).
          final badgeSurfaces = [
            colors.error,
            colors.errorContainer,
            colors.primaryContainer,
          ];
          final badgeLabels = [
            colors.onError,
            colors.onErrorContainer,
            colors.onPrimaryContainer,
          ];
          final level = logToShow[index].level.index;
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        decoration: appSurface(
                          color: colors.surfaceContainerHighest,
                          radius: 16,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(5, 0, 5, 1),
                          child: Text(logToShow[index].title),
                        ),
                      ),
                      const SizedBox(width: 3),
                      Container(
                        decoration: appSurface(
                          color: badgeSurfaces[level],
                          radius: 16,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(5, 0, 5, 1),
                          child: Text(
                            logToShow[index].level.name,
                            style: TextStyle(color: badgeLabels[level]),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(logToShow[index].content),
                  Text(
                    logToShow[index].time.toString().replaceAll(
                      RegExp(r"\.\w+"),
                      "",
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Clipboard.setData(
                        ClipboardData(text: logToShow[index].content),
                      );
                    },
                    child: Text("Copy".tl),
                  ),
                  const Divider(),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (inPanel) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: actions,
            ),
          ),
          Flexible(child: list),
        ],
      );
    }
    return Scaffold(
      appBar: Appbar(title: Text("Logs".tl), actions: actions),
      body: list,
    );
  }

  Future<void> saveLog(String log) async {
    await Log.flush();
    if (!mounted) return;
    await saveFileForWindow(
      context,
      data: utf8.encode(log),
      filename: 'log.txt',
    );
  }
}
