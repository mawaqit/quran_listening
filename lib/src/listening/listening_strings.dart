import 'package:flutter/widgets.dart';
import 'package:mawaqit_mobile_i18n/gen_l10n/app_localizations.dart';
import 'package:mawaqit_mobile_i18n/mawaqit_localization.dart';

/// English text of the Listening redesign strings that are not in the
/// translation files yet. Add each key in Crowdin (mawaqit-v3); once the
/// i18n package has it, switch its getter below to `_tr.<key>`.
const Map<String, String> kNewListeningStrings = {
  'listening_quran_mode': 'Quran mode',
  'listening_downloads': 'Downloads',
  'listening_search_reciters': 'Search reciters',
  'listening_continue_listening': 'Continue listening',
  'listening_start_listening': 'Start listening',
  'listening_add_favourite': 'Add',
  'listening_now_playing': 'Now playing',
  'listening_open_player': 'Open player',
  'listening_resume': 'Resume',
  'listening_recently_played': 'Recently played',
  'listening_your_favourites': 'Your favourites',
  'listening_suggested_reciters': 'Suggested reciters',
  'listening_downloaded_surahs': 'Downloaded surahs',
  'listening_available_offline': 'Available offline',
  'listening_favourite_label': 'Favourite: {r}',
  'listening_verses_count': '{n} verses',
  'listening_meccan': 'Meccan',
  'listening_medinan': 'Medinan',
  'listening_surah_number': 'Surah {n}',
  'listening_all_reciters': 'All reciters',
  'listening_most_popular': 'Most popular',
  'listening_favourites': 'Favourites',
  'listening_recent': 'Recent',
  'listening_clear_all': 'Clear all',
  'listening_remove_from_recent': 'Remove {r} from recent',
  'listening_recent_cleared': 'Recent cleared',
  'listening_reciter_search_hint': 'Reciter name, e.g. Alafasy',
  'listening_reciter_search_label':
      'Search reciters by name, in English or Arabic',
  'listening_clear': 'Clear',
  'listening_reciters_count': '{n} reciters',
  'listening_no_reciter_matches': 'No reciter matches “{q}”',
  'listening_no_reciter_matches_sub':
      'Try another spelling or the Arabic name.',
  'listening_no_favourite_reciters': 'No favourite reciters yet',
  'listening_no_favourite_reciters_sub':
      'Tap the heart next to a reciter to keep him here.',
  'listening_browse_all_reciters': 'Browse all reciters',
  'listening_added_to_favourites': '{r} added to favourites',
  'listening_removed_from_favourites': '{r} removed from favourites',
  'listening_chip_all': 'All',
  'listening_download_all': 'Download all',
  'listening_download_all_question': 'Download all surahs?',
  'listening_download_all_body':
      '{n} surahs by {r} will be saved for offline listening.',
  'listening_download_all_body_one':
      '1 surah by {r} will be saved for offline listening.',
  'listening_downloading_percent': 'Downloading {p}%',
  'listening_download_started': 'Downloading {s}…',
  'listening_download_cancelled': 'Download of {s} cancelled',
  'listening_bulk_stopped': 'Stopped at {a}/{b}. Downloaded surahs stay.',
  'listening_search_surah': 'Search surah name or number',
  'listening_no_surah_matches': 'No surah matches “{q}”',
  'listening_no_surah_matches_sub': 'Try the surah number or another spelling.',
  'listening_choose_recitation': 'Choose a recitation',
  'listening_change_recitation': 'Change recitation: {r}',
  'listening_recitation_explain_both':
      'Murattal is steady, Mujawwad slower and melodic. Riwayat like Hafs and Warsh are authentic ways of reciting.',
  'listening_recitation_explain_mujawwad':
      'Murattal is steady and measured; Mujawwad is slower and melodic.',
  'listening_recitation_explain_riwayat':
      'Riwayat are authentic ways of reciting the same Quran, passed down by different narrators.',
  'listening_recitation_all_surahs': 'All {b} surahs',
  'listening_recitation_some_surahs': '{a} of {b} surahs',
  'listening_missing_card_title': 'Can’t find a surah?',
  'listening_missing_card_sub':
      '{n} surahs aren’t recorded by this reciter. Listen to those with another reciter.',
  'listening_missing_card_sub_one':
      '1 surah isn’t recorded by this reciter. Listen to it with another reciter.',
  'listening_missing_card_cta': 'See surahs',
  'listening_missing_many_title':
      '{n} matching surahs aren’t recorded by this reciter',
  'listening_missing_many_sub':
      'Other reciters have recorded them. Tap to listen.',
  'listening_missing_one_title': '{s} isn’t recorded by this reciter',
  'listening_missing_one_sub':
      '{n} other reciters have recorded it. Tap to choose one.',
  'listening_missing_one_sub_one':
      '1 other reciter has recorded it. Tap to listen.',
  'listening_missing_one_cta': 'See reciters',
  'listening_missing_sheet_title': 'Listen with another reciter',
  'listening_missing_sheet_sub': '{n} surahs not recorded by {r}',
  'listening_missing_sheet_sub_one': '1 surah not recorded by {r}',
  'listening_change_reciter': 'Change reciter: {r}',
  'listening_minimise_player': 'Minimise player',
  'listening_repeat_off': 'Repeat off',
  'listening_repeat_one': 'Repeat this surah',
  'listening_repeat_all': 'Repeat all surahs',
  'listening_pause_surah': 'Pause {s}',
  'listening_play_surah': 'Play {s}',
  'listening_close_player': 'Close player',
  'listening_playback_speed': 'Playback speed {x}×',
  'listening_paused': 'Paused',
  'listening_waiting_for_connection': 'Waiting for connection',
  'listening_loading': 'Loading…',
  'listening_select_all': 'Select all',
  'listening_deselect_all': 'Deselect all',
  'listening_select_surahs': 'Select surahs',
  'listening_n_selected': '{n} selected',
  'listening_delete_n': 'Delete {n}',
  'listening_delete': 'Delete',
  'listening_delete_all': 'Delete all',
  'listening_delete_selected_question': 'Delete {n} surahs?',
  'listening_delete_selected_question_one': 'Delete 1 surah?',
  'listening_delete_all_question': 'Delete all downloads?',
  'listening_delete_body':
      '{n} surahs will be removed from this phone. You can download them again anytime.',
  'listening_delete_body_one':
      '1 surah will be removed from this phone. You can download it again anytime.',
  'listening_deleted_n': '{n} surahs deleted',
  'listening_deleted_n_one': '1 surah deleted',
  'listening_downloads_empty': 'Nothing downloaded yet',
  'listening_home_downloads_empty':
      'No surahs downloaded. Browse reciters to get started.',
  'listening_downloads_empty_sub':
      'Use Download in the player or on a reciter page. Downloaded surahs play offline.',
  'listening_browse_reciters': 'Browse reciters',
  'listening_offline_title': 'You’re offline.',
  'listening_offline_sub': 'Downloaded surahs still play.',
  'listening_needs_connection':
      'Needs a connection. Download it next time you’re online.',
  'listening_reciters_error': 'Couldn’t load reciters',
  'listening_reciters_error_sub': 'Check your connection and try again.',
};

/// The Listening screens' text: existing translation keys where the
/// wording already exists, [kNewListeningStrings] otherwise.
class ListeningStrings {
  ListeningStrings(this._tr);
  final AppLocalizations _tr;

  static String _f(String key, [Map<String, Object> args = const {}]) {
    var s = kNewListeningStrings[key]!;
    args.forEach((k, v) => s = s.replaceAll('{$k}', '$v'));
    return s;
  }

  /// [_f] with the `_one` wording when [n] is 1 and the key has one.
  static String _n(String key, int n, [Map<String, Object> args = const {}]) =>
      _f(
        n == 1 && kNewListeningStrings.containsKey('${key}_one')
            ? '${key}_one'
            : key,
        {'n': n, ...args},
      );

  // Existing keys.
  String get listening => _tr.listening;
  String get readQuran => _tr.read_quran;
  String get listenToQuran => _tr.listen_to_quran;
  String get reciters => _tr.reciters;
  String get back => _tr.back;
  String get close => _tr.close;
  String get cancel => _tr.cancel;
  String get retry => _tr.retry;
  String get select => _tr.select;
  String get download => _tr.download;
  String get downloaded => _tr.downloaded;
  String get seeAll => _tr.azkar_see_all;
  String get previousSurah => _tr.semantic_previous_surah;
  String get nextSurah => _tr.semantic_next_surah;
  String get play => _tr.play;
  String get cancelDownload => _tr.cancel_download;
  String downloadSurah(String s) => _tr.semantic_download_surah(s);

  // New keys.
  String get quranMode => _f('listening_quran_mode');
  String get downloads => _f('listening_downloads');
  String get searchReciters => _f('listening_search_reciters');
  String get continueListening => _f('listening_continue_listening');
  String get startListening => _f('listening_start_listening');
  String get addFavourite => _f('listening_add_favourite');
  String get nowPlaying => _f('listening_now_playing');
  String get openPlayer => _f('listening_open_player');
  String get resume => _f('listening_resume');
  String get recentlyPlayed => _f('listening_recently_played');
  String get yourFavourites => _f('listening_your_favourites');
  String get suggestedReciters => _f('listening_suggested_reciters');
  String get downloadedSurahs => _f('listening_downloaded_surahs');
  String get availableOffline => _f('listening_available_offline');
  String favouriteLabel(String r) => _f('listening_favourite_label', {'r': r});
  String versesCount(int n) => _f('listening_verses_count', {'n': n});
  String get meccan => _f('listening_meccan');
  String get medinan => _f('listening_medinan');
  String surahNumber(int n) => _f('listening_surah_number', {'n': n});
  String get allReciters => _f('listening_all_reciters');
  String get mostPopular => _f('listening_most_popular');
  String get favourites => _f('listening_favourites');
  String get recent => _f('listening_recent');
  String get clearAll => _f('listening_clear_all');
  String removeFromRecent(String r) =>
      _f('listening_remove_from_recent', {'r': r});
  String get recentCleared => _f('listening_recent_cleared');
  String get reciterSearchHint => _f('listening_reciter_search_hint');
  String get reciterSearchLabel => _f('listening_reciter_search_label');
  String get clear => _f('listening_clear');
  String recitersCount(int n) => _f('listening_reciters_count', {'n': n});
  String noReciterMatches(String q) =>
      _f('listening_no_reciter_matches', {'q': q});
  String get noReciterMatchesSub => _f('listening_no_reciter_matches_sub');
  String get noFavouriteReciters => _f('listening_no_favourite_reciters');
  String get noFavouriteRecitersSub =>
      _f('listening_no_favourite_reciters_sub');
  String get browseAllReciters => _f('listening_browse_all_reciters');
  String addedToFavourites(String r) =>
      _f('listening_added_to_favourites', {'r': r});
  String removedFromFavourites(String r) =>
      _f('listening_removed_from_favourites', {'r': r});
  String get chipAll => _f('listening_chip_all');
  String get downloadAll => _f('listening_download_all');
  String get downloadAllQuestion => _f('listening_download_all_question');
  String downloadAllBody(int n, String r) =>
      _n('listening_download_all_body', n, {'r': r});
  String downloadingPercent(int p) =>
      _f('listening_downloading_percent', {'p': p});
  String downloadStarted(String s) =>
      _f('listening_download_started', {'s': s});
  String downloadCancelled(String s) =>
      _f('listening_download_cancelled', {'s': s});
  String bulkStopped(int a, int b) =>
      _f('listening_bulk_stopped', {'a': a, 'b': b});
  String get searchSurah => _f('listening_search_surah');
  String noSurahMatches(String q) => _f('listening_no_surah_matches', {'q': q});
  String get noSurahMatchesSub => _f('listening_no_surah_matches_sub');
  String get chooseRecitation => _f('listening_choose_recitation');
  String changeRecitation(String r) =>
      _f('listening_change_recitation', {'r': r});
  String get recitationExplainBoth => _f('listening_recitation_explain_both');
  String get recitationExplainMujawwad =>
      _f('listening_recitation_explain_mujawwad');
  String get recitationExplainRiwayat =>
      _f('listening_recitation_explain_riwayat');
  String recitationAllSurahs(int b) =>
      _f('listening_recitation_all_surahs', {'b': b});
  String recitationSomeSurahs(int a, int b) =>
      _f('listening_recitation_some_surahs', {'a': a, 'b': b});
  String get missingCardTitle => _f('listening_missing_card_title');
  String missingCardSub(int n) => _n('listening_missing_card_sub', n);
  String get missingCardCta => _f('listening_missing_card_cta');
  String missingManyTitle(int n) =>
      _f('listening_missing_many_title', {'n': n});
  String get missingManySub => _f('listening_missing_many_sub');
  String missingOneTitle(String s) =>
      _f('listening_missing_one_title', {'s': s});
  String missingOneSub(int n) => _n('listening_missing_one_sub', n);
  String get missingOneCta => _f('listening_missing_one_cta');
  String get missingSheetTitle => _f('listening_missing_sheet_title');
  String missingSheetSub(int n, String r) =>
      _n('listening_missing_sheet_sub', n, {'r': r});
  String changeReciter(String r) => _f('listening_change_reciter', {'r': r});
  String get minimisePlayer => _f('listening_minimise_player');
  String get repeatOff => _f('listening_repeat_off');
  String get repeatOne => _f('listening_repeat_one');
  String get repeatAll => _f('listening_repeat_all');
  String pauseSurah(String s) => _f('listening_pause_surah', {'s': s});
  String playSurah(String s) => _f('listening_play_surah', {'s': s});
  String get closePlayer => _f('listening_close_player');
  String playbackSpeed(String x) => _f('listening_playback_speed', {'x': x});
  String get paused => _f('listening_paused');
  String get waitingForConnection => _f('listening_waiting_for_connection');
  String get loading => _f('listening_loading');
  String get selectAll => _f('listening_select_all');
  String get deselectAll => _f('listening_deselect_all');
  String get selectSurahs => _f('listening_select_surahs');
  String nSelected(int n) => _f('listening_n_selected', {'n': n});
  String deleteN(int n) => _f('listening_delete_n', {'n': n});
  String get delete => _f('listening_delete');
  String get deleteAll => _f('listening_delete_all');
  String deleteSelectedQuestion(int n) =>
      _n('listening_delete_selected_question', n);
  String get deleteAllQuestion => _f('listening_delete_all_question');
  String deleteBody(int n) => _n('listening_delete_body', n);
  String deletedN(int n) => _n('listening_deleted_n', n);
  String get downloadsEmpty => _f('listening_downloads_empty');
  String get homeDownloadsEmpty => _f('listening_home_downloads_empty');
  String get downloadsEmptySub => _f('listening_downloads_empty_sub');
  String get browseReciters => _f('listening_browse_reciters');
  String get offlineTitle => _f('listening_offline_title');
  String get offlineSub => _f('listening_offline_sub');
  String get needsConnection => _f('listening_needs_connection');
  String get recitersError => _f('listening_reciters_error');
  String get recitersErrorSub => _f('listening_reciters_error_sub');
}

extension ListeningStringsContext on BuildContext {
  /// The Listening redesign's strings.
  ListeningStrings get ls => ListeningStrings(tr);
}
