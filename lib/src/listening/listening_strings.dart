import 'package:flutter/widgets.dart';
import 'package:mawaqit_mobile_i18n/gen_l10n/app_localizations.dart';
import 'package:mawaqit_mobile_i18n/mawaqit_localization.dart';

/// The Listening screens' text, from the app's translations: the
/// `listening_*` keys, and existing keys where the wording already existed.
class ListeningStrings {
  ListeningStrings(this._tr);
  final AppLocalizations _tr;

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

  String get minimisePlayer => _tr.semantic_minimize_player;
  String get closePlayer => _tr.semantic_close_audio_player;
  String get loading => _tr.loading;
  String get meccan => _tr.meccan;
  String get medinan => _tr.medinan;
  String versesCount(int n) => _tr.repeat_range_verse_count(n);
  String get chipAll => _tr.quran_filter_all;
  String get mostPopular => _tr.azkar_most_popular;
  String get favourites => _tr.bottomNavbar_favorites;
  String get downloadAllQuestion => _tr.download_all_surahs;

  // Listening keys.
  String get downloads => _tr.listening_downloads;
  String get searchReciters => _tr.listening_search_reciters;
  String get continueListening => _tr.listening_continue_listening;
  String get startListening => _tr.listening_start_listening;
  String get addFavourite => _tr.listening_add_favorite;
  String get nowPlaying => _tr.listening_now_playing;
  String get openPlayer => _tr.listening_open_player;
  String get resume => _tr.listening_resume;
  String get yourFavourites => _tr.listening_your_favorites;
  String get suggestedReciters => _tr.listening_suggested_reciters;
  String get downloadedSurahs => _tr.listening_downloaded_surahs;
  String get availableOffline => _tr.listening_available_offline;
  String favouriteLabel(String r) => _tr.listening_favorite_reciter(r);
  String surahNumber(int n) => _tr.listening_surah_number(n);
  String get allReciters => _tr.listening_all_reciters;
  String get recent => _tr.listening_recent;
  String get clearAll => _tr.listening_clear_all;
  String removeFromRecent(String r) => _tr.listening_remove_from_recent(r);
  String get recentCleared => _tr.listening_recent_cleared;
  String get reciterSearchLabel => _tr.listening_reciter_search_label;
  String get clear => _tr.listening_clear;
  String recitersCount(int n) => _tr.listening_reciters_count(n);
  String noReciterMatches(String q) => _tr.listening_no_reciter_matches(q);
  String get noReciterMatchesSub => _tr.listening_no_reciter_matches_hint;
  String get noFavouriteReciters => _tr.listening_no_favorite_reciters;
  String get noFavouriteRecitersSub => _tr.listening_no_favorite_reciters_hint;
  String get browseAllReciters => _tr.listening_browse_all_reciters;
  String addedToFavourites(String r) => _tr.listening_added_to_favorites(r);
  String removedFromFavourites(String r) =>
      _tr.listening_removed_from_favorites(r);
  String get downloadAll => _tr.listening_download_all;
  String downloadAllBody(int n, String r) =>
      _tr.listening_download_all_body(n, r);
  String downloadingPercent(int p) => _tr.listening_downloading_percent(p);
  String downloadStarted(String s) => _tr.listening_download_started(s);
  String downloadCancelled(String s) => _tr.listening_download_cancelled(s);
  String bulkStopped(int a, int b) => _tr.listening_download_all_stopped(a, b);
  String get searchSurah => _tr.listening_search_surah;
  String noSurahMatches(String q) => _tr.listening_no_surah_matches(q);
  String get noSurahMatchesSub => _tr.listening_no_surah_matches_hint;
  String get chooseRecitation => _tr.listening_choose_recitation;
  String changeRecitation(String r) => _tr.listening_change_recitation(r);
  String get recitationExplainBoth => _tr.listening_recitation_explain_both;
  String get recitationExplainMujawwad =>
      _tr.listening_recitation_explain_mujawwad;
  String get recitationExplainRiwayat =>
      _tr.listening_recitation_explain_rewayas;
  String recitationAllSurahs(int b) => _tr.listening_recitation_all_surahs(b);
  String recitationSomeSurahs(int a, int b) =>
      _tr.listening_recitation_some_surahs(a, b);
  String get missingCardTitle => _tr.listening_missing_card_title;
  String missingCardSub(int n) => _tr.listening_missing_card_body(n);
  String get missingCardCta => _tr.listening_missing_card_cta;
  String missingManyTitle(int n) => _tr.listening_missing_many_title(n);
  String get missingManySub => _tr.listening_missing_many_hint;
  String missingOneTitle(String s) => _tr.listening_missing_one_title(s);
  String missingOneSub(int n) => _tr.listening_missing_one_hint(n);
  String get missingOneCta => _tr.listening_missing_one_cta;
  String get missingSheetTitle => _tr.listening_missing_sheet_title;
  String missingSheetSub(int n, String r) =>
      _tr.listening_missing_sheet_subtitle(n, r);
  String changeReciter(String r) => _tr.listening_change_reciter(r);
  String get repeatOff => _tr.listening_repeat_off;
  String get repeatOne => _tr.listening_repeat_one;
  String get repeatAll => _tr.listening_repeat_all;
  String pauseSurah(String s) => _tr.listening_pause_surah(s);
  String playSurah(String s) => _tr.listening_play_surah(s);
  String playbackSpeed(String x) => _tr.listening_playback_speed(x);
  String get paused => _tr.listening_paused;
  String get waitingForConnection => _tr.listening_waiting_for_connection;
  String get selectAll => _tr.listening_select_all;
  String get deselectAll => _tr.listening_deselect_all;
  String get selectSurahs => _tr.listening_select_surahs;
  String nSelected(int n) => _tr.listening_selected_count(n);
  String deleteN(int n) => _tr.listening_delete_count(n);
  String get delete => _tr.listening_delete;
  String get deleteAll => _tr.listening_delete_all;
  String deleteSelectedQuestion(int n) =>
      _tr.listening_delete_selected_question(n);
  String get deleteAllQuestion => _tr.listening_delete_all_question;
  String deleteBody(int n) => _tr.listening_delete_body(n);
  String deletedN(int n) => _tr.listening_deleted_count(n);
  String get downloadsEmpty => _tr.listening_downloads_empty;
  String get homeDownloadsEmpty => _tr.listening_home_downloads_empty;
  String get downloadsEmptySub => _tr.listening_downloads_empty_hint;
  String get browseReciters => _tr.listening_browse_reciters;
  String get offlineTitle => _tr.listening_offline_title;
  String get offlineSub => _tr.listening_offline_hint;
  String get needsConnection => _tr.listening_needs_connection;
  String get recitersError => _tr.listening_reciters_error;
  String get recitersErrorSub => _tr.listening_reciters_error_hint;
}

extension ListeningStringsContext on BuildContext {
  /// The Listening redesign's strings.
  ListeningStrings get ls => ListeningStrings(tr);
}
