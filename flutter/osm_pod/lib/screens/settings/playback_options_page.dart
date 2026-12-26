import 'package:flutter/widgets.dart';

import '../../data/library_store.dart';
import '../../data/show_merge.dart';
import '../../settings/app_settings.dart';
import '../../settings/language_settings.dart';
import '../../state/notifier_scope.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_text.dart';
import '../../widgets/settings_parts.dart';
import '../../widgets/subpage.dart';
import 'show_management_page.dart';

/// 再生オプション（Swift `PlaybackOptionsView`）。シェイクの秒数・再生済み・終わったあと。
/// シェイクの秒数は、Swift と同じく別画面（[ShakeRewindPage]）で変える。
class PlaybackOptionsPage extends StatelessWidget {
  const PlaybackOptionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = NotifierScope.of<AppSettings>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    return SheetPage(
      title: s.settingsPlayback,
      children: [
        OsmSettingsSection(
          footer: s.shakeRewindFooter,
          rows: [
            OsmSettingsRow(
              title: s.shakeRewindDuration,
              trailing: Text(
                settings.shakeRewindEnabled
                    ? s.secondsLabel(settings.shakeRewindSeconds.round())
                    : s.shakeRewindOff,
                style: AppText.body.copyWith(color: AppPalette.secondaryText),
              ),
              opensPage: true,
              onTap: () => pushSheetPage(context, const ShakeRewindPage()),
            ),
          ],
        ),
        OsmSettingsSection(
          header: s.playedEpisodesSection,
          footer:
              '${s.skipPlayedEpisodesFooter}\n${s.hidePlayedEpisodesFooter}'
              '${s.hidePlayedKeepsFavorites}',
          rows: [
            SwitchRow(
              title: s.skipPlayedLabel,
              symbol: 'forward.end',
              value: settings.skipPlayedEpisodes,
              onChanged: (v) => settings.skipPlayedEpisodes = v,
            ),
            SwitchRow(
              title: s.hidePlayedLabel,
              symbol: 'eye.slash',
              symbolColor: const Color(0xFF8E8E93),
              value: settings.hidePlayedEpisodes,
              onChanged: (v) => settings.hidePlayedEpisodes = v,
            ),
          ],
        ),
        OsmSettingsSection(
          header: s.autoPlaySection,
          footer: s.autoPlaySectionFooter,
          rows: [
            SwitchRow(
              title: s.autoPlayNextEpisodeLabel,
              symbol: 'play.circle',
              symbolColor: AppPalette.success,
              value: settings.autoPlayEnabled,
              onChanged: (v) => settings.autoPlayEnabled = v,
            ),
            if (settings.autoPlayEnabled) ...[
              MenuPickerRow<AutoPlayOrder>(
                title: s.autoPlayOrderLabel,
                values: AutoPlayOrder.values,
                labelOf: (o) => s.autoPlayOrderName(o.name),
                selected: settings.autoPlayOrder,
                onChanged: (o) => settings.autoPlayOrder = o,
              ),
              OsmSettingsRow(
                title: s.autoPlayExcludedShowsButton,
                symbol: 'nosign',
                symbolColor: AppPalette.danger,
                opensPage: true,
                onTap: () =>
                    pushSheetPage(context, const AutoPlayExcludedShowsPage()),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// 自動で次へ進むときに飛ばす番組（Swift `AutoPlayExcludedShowsView`）。押すとすぐ保存する。
/// シェイクで戻す秒数（Swift `ShakeRewindSettingsDetailView`）。5〜180秒、5秒ずつ。
/// Flutter 版ではオフにもできる（オフのあいだは秒数の行を出さない）。
class ShakeRewindPage extends StatelessWidget {
  const ShakeRewindPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = NotifierScope.of<AppSettings>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    const range = AppSettings.shakeRewindRange;
    final seconds = settings.shakeRewindSeconds;
    return SheetPage(
      title: s.shakeRewindDuration,
      children: [
        OsmSettingsSection(
          footer: '${s.shakeRewindFooter}\n${s.shakeRewindGraceNote}',
          rows: [
            SwitchRow(
              title: s.shakeRewindToggle,
              symbol: 'iphone.radiowaves.left.and.right',
              value: settings.shakeRewindEnabled,
              onChanged: (v) => settings.shakeRewindEnabled = v,
            ),
            if (settings.shakeRewindEnabled)
              StepperRow(
                title: s.rewindSeconds,
                valueText: s.secondsLabel(seconds.round()),
                decrementLabel: s.decrease,
                incrementLabel: s.increase,
                onDecrement: seconds <= range.min
                    ? null
                    : () => settings.shakeRewindSeconds = seconds - range.step,
                onIncrement: seconds >= range.max
                    ? null
                    : () => settings.shakeRewindSeconds = seconds + range.step,
              ),
          ],
        ),
      ],
    );
  }
}

class AutoPlayExcludedShowsPage extends StatelessWidget {
  const AutoPlayExcludedShowsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = NotifierScope.of<AppSettings>(context);
    final store = NotifierScope.of<LibraryStore>(context);
    final s = NotifierScope.of<LanguageSettings>(context).strings;
    final shows = store.shows.toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
    final excluded = settings.autoPlayExcludedShowFeedURLs;
    final hasDuplicates = ShowMerge.duplicateGroups(shows).isNotEmpty;
    return SheetPage(
      title: s.autoPlayExcludedShowsTitle,
      children: [
        if (hasDuplicates)
          OsmSettingsSection(
            footer: s.autoPlayExcludedShowsDuplicateHint,
            rows: [
              OsmSettingsRow(
                title: s.showManagementMergeButton,
                symbol: 'arrow.triangle.merge',
                symbolColor: const Color(0xFFFF9500),
                opensPage: true,
                onTap: () => pushSheetPage(context, const ShowManagementPage()),
              ),
            ],
          ),
        OsmSettingsSection(
          footer: s.autoPlayExcludedShowsFooter,
          rows: [
            if (shows.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  s.showManagementNoShows,
                  style: AppText.body.copyWith(color: AppPalette.secondaryText),
                ),
              ),
            for (final show in shows)
              ChoiceRow(
                title: show.title,
                isSelected: excluded.contains(show.feedURL),
                onTap: () {
                  final next = {...excluded};
                  if (!next.remove(show.feedURL)) next.add(show.feedURL);
                  settings.autoPlayExcludedShowFeedURLs = next;
                },
              ),
          ],
        ),
      ],
    );
  }
}
