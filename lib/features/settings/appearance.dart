import 'package:venera_next/foundation/application_preferences.dart';
import 'package:flutter/material.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/features/settings/setting_components.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/routing/app_navigation.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';

class AppearanceSettings extends StatefulWidget {
  const AppearanceSettings({super.key});

  @override
  State<AppearanceSettings> createState() => _AppearanceSettingsState();
}

class _AppearanceSettingsState extends State<AppearanceSettings> {
  @override
  Widget build(BuildContext context) {
    return SettingsScrollBody(
      slivers: [
        SliverAppbar(title: Text("Appearance & Layout".tl)),
        SettingPartTitle(title: "Appearance".tl, icon: Icons.palette_outlined),
        SettingGroup(
          children: [
            SwitchSetting.preference(
              title: 'Reduce motion'.tl,
              preference: AppearancePreferences.reduceMotion,
            ),
            SelectSetting.preference(
              title: "Theme Mode".tl,
              preference: AppearancePreferences.themeMode,
              optionTranslation: {
                "system": "System".tl,
                "light": "Light".tl,
                "dark": "Dark".tl,
              },
              onChanged: () async {
                appNavigation.forceRebuild();
              },
            ),
            SelectSetting.preference(
              title: "Theme Color".tl,
              preference: AppearancePreferences.color,
              optionTranslation: {
                "system": "System".tl,
                "red": "Red".tl,
                "pink": "Pink".tl,
                "purple": "Purple".tl,
                "green": "Green".tl,
                "orange": "Orange".tl,
                "blue": "Blue".tl,
              },
              onChanged: () async {
                await App.init();
                appNavigation.forceRebuild();
              },
            ),
          ],
        ).toSliver(),
        if (App.isDesktop) ...[
          SettingPartTitle(title: 'Layout'.tl, icon: Icons.tab_outlined),
          SettingGroup(
            children: [
              SelectSetting.preference(
                title: 'After closing a tab'.tl,
                preference: WorkspacePreferences.closeTarget,
                optionTranslation: {
                  'recent': 'Most recently viewed'.tl,
                  'right': 'Right tab'.tl,
                  'left': 'Left tab'.tl,
                },
              ),
              SelectSetting.preference(
                title: 'Application startup'.tl,
                preference: WorkspacePreferences.startup,
                optionTranslation: {
                  'restore': 'Restore last tabs'.tl,
                  'fresh': 'Open favorites'.tl,
                },
                help: 'Applies on the next launch. Your current tabs stay open.'
                    .tl,
              ),
              SelectSetting.preference(
                title: 'Tab bar position'.tl,
                preference: WorkspacePreferences.tabBarPosition,
                optionTranslation: {
                  WorkspacePreferences.tabBarPositionTop: 'Top'.tl,
                  WorkspacePreferences.tabBarPositionSide: 'Side'.tl,
                },
              ),
            ],
          ).toSliver(),
        ],
      ],
    );
  }
}
