import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../listening/downloads_index.dart';
import '../../listening/listening_controller.dart';
import '../../listening/listening_playback.dart';
import '../../listening/listening_strings.dart';
import '../../listening/reciter_group.dart';
import '../../models/reciter.dart';
import '../../models/surah_model.dart';
import '../../providers/audio_provider.dart';
import '../../providers/download_controller.dart';
import '../../providers/recitation_controller.dart';
import '../../providers/reciters_controller.dart';
import 'common.dart';
import 'listening_shell.dart' show ListeningPageRoute;
import 'player.dart';
import 'reciter_page.dart';

/// The 114 surahs with names in the app language ([] while loading).
List<SurahModel> listeningSurahs(BuildContext context, {bool listen = false}) {
  final fromRecitations =
      listen
          ? context.select<RecitationsManager, List<SurahModel>>(
            (m) => m.surahs,
          )
          : context.read<RecitationsManager>().surahs;
  if (fromRecitations.isNotEmpty) return fromRecitations;
  return listen
      ? context.select<RecitorsProvider, List<SurahModel>>((p) => p.surahList)
      : context.read<RecitorsProvider>().surahList;
}

/// The playing reciter and surah, with names in the app language.
///
/// [AudioPlayerProvider] keeps the objects playback started with, so after a
/// language change their names stay in the old language until something else
/// plays. The current lists have the same ids in the new language.
(Reciter?, SurahModel?) listeningNowPlaying(BuildContext context) {
  final audio = context.watch<AudioPlayerProvider>();
  final reciters = context.select<RecitorsProvider, List<Reciter>>(
    (p) => p.reciters,
  );
  final surahs = listeningSurahs(context, listen: true);
  final r = audio.playingRecitor;
  final s = audio.playingChapter;
  Reciter? fresh(Reciter r) {
    for (final x in reciters) {
      if (x.id == r.id) return x;
    }
    return null;
  }

  return (
    r == null ? null : fresh(r) ?? r,
    s == null ? null : surahById(surahs, s.id) ?? s,
  );
}

SurahModel? surahById(List<SurahModel> surahs, int id) {
  for (final s in surahs) {
    if (s.id == id) return s;
  }
  return null;
}

/// Whether [surah] can play now: online, or saved on the device.
bool canPlay(BuildContext context, Reciter reciter, int surahId) =>
    context.listening.connectivity.isOnline ||
    context.read<DownloadController>().singleSavedRecitation(
          reciterId: reciter.id,
          recitationId: surahId,
        ) !=
        null;

bool isCurrentTrack(AudioPlayerProvider a, Reciter reciter, int surahId) =>
    a.playingRecitor?.id == reciter.id && a.playingChapter?.id == surahId;

/// The downloaded surahs as a play queue, newest first (the Downloads
/// screen's order). Surahs whose reciter or name isn't loaded are left out.
List<ListeningTrack> downloadedTracks(
  DownloadsIndex downloads,
  List<Reciter> reciters,
  List<SurahModel> surahs,
) {
  final byId = {for (final r in reciters) r.id: r};
  return [
    for (final d in downloads.surahs.reversed)
      if ((byId[d.reciterId], surahById(surahs, d.surahId)) case (
        final r?,
        final s?,
      ))
        ListeningTrack(r, s),
  ];
}

/// Row tap: opens the player when [surah] is already loaded, otherwise
/// plays it (or explains why it can't offline). See [play] for [queue].
Future<void> playOrOpen(
  BuildContext context,
  Reciter reciter,
  SurahModel surah, {
  Duration startAt = Duration.zero,
  bool openPlayer = false,
  List<ListeningTrack>? queue,
}) async {
  final audio = context.read<AudioPlayerProvider>();
  if (isCurrentTrack(audio, reciter, surah.id)) {
    // Stuck waiting for the network: play() switches to the saved file.
    if (!audio.isPlaying || audio.waitingForNetwork.value) await audio.play();
    if (context.mounted) await showFullPlayer(context);
    return;
  }
  await play(context, reciter, surah, startAt: startAt, queue: queue);
  if (openPlayer && context.mounted) await showFullPlayer(context);
}

/// Starts [surah] with [reciter] from [startAt]. Without [queue], the
/// reciter's other surahs follow it; with one (e.g. the Downloads list),
/// that list does.
Future<bool> play(
  BuildContext context,
  Reciter reciter,
  SurahModel surah, {
  Duration startAt = Duration.zero,
  List<ListeningTrack>? queue,
}) async {
  if (!canPlay(context, reciter, surah.id)) {
    showListeningToast(context, context.ls.needsConnection);
    return false;
  }
  final index =
      queue?.indexWhere(
        (t) => t.reciter.id == reciter.id && t.surah.id == surah.id,
      ) ??
      -1;
  if (index >= 0) {
    return startListening(
      context,
      tracks: queue!,
      startIndex: index,
      startAt: startAt,
    );
  }
  return playSurah(
    context,
    reciter: reciter,
    surah: surah,
    allSurahs: listeningSurahs(context),
    startAt: startAt,
  );
}

/// Play/pause button of a row. See [play] for [queue].
Future<void> togglePlay(
  BuildContext context,
  Reciter reciter,
  SurahModel surah, {
  List<ListeningTrack>? queue,
}) async {
  final audio = context.read<AudioPlayerProvider>();
  if (isCurrentTrack(audio, reciter, surah.id)) {
    audio.isPlaying ? await audio.pause() : await audio.play();
    return;
  }
  await play(context, reciter, surah, queue: queue);
}

/// Reciter groups of the loaded reciters.
List<ReciterGroup> listeningGroups(
  BuildContext context, {
  bool listen = false,
}) {
  final reciters =
      listen
          ? context.select<RecitorsProvider, List<Reciter>>((p) => p.reciters)
          : context.read<RecitorsProvider>().reciters;
  return context.listening.groups(reciters);
}

ReciterGroup? groupOf(List<ReciterGroup> groups, Reciter reciter) {
  for (final g in groups) {
    if (g.recitations.any((r) => r.id == reciter.id)) return g;
  }
  return null;
}

ReciterGroup? groupByMainId(List<ReciterGroup> groups, int? mainId) {
  for (final g in groups) {
    if (g.mainReciterId == mainId) return g;
  }
  return null;
}

/// Opens a reciter's page inside the Listening navigator.
Future<void> openReciter(
  BuildContext context,
  ReciterGroup group, {
  Reciter? recitation,
}) {
  return Navigator.of(context).push(
    ListeningPageRoute(
      builder: (_) => ReciterPage(group: group, initialRecitation: recitation),
    ),
  );
}
