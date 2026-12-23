import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:provider/provider.dart';

import '../models/reciter.dart';
import '../models/surah_model.dart';
import '../providers/audio_provider.dart';
import '../providers/download_controller.dart';
import '../utils/listening_utils/surah_availability.dart';
import 'reciter_artwork.dart';

/// One surah to play, with the recitation it is played in.
@immutable
class ListeningTrack {
  const ListeningTrack(this.reciter, this.surah);
  final Reciter reciter;
  final SurahModel surah;
}

/// Audio address of [surahId] in [reciter]'s recitation.
String surahAudioUrl(Reciter reciter, int surahId) =>
    '${reciter.serverUrl ?? ''}${surahId.toString().padLeft(3, '0')}.mp3';

/// The lock-screen and notification entry for a track: surah name, reciter
/// name and [artUri], the reciter's photo or the logo ([ReciterArtwork]).
MediaItem mediaItemFor(ListeningTrack t, {Uri? artUri}) => MediaItem(
  id: '${t.reciter.id}:${t.surah.id}',
  title: (t.surah.name ?? '').trim(),
  album: t.reciter.reciterName,
  artist: t.reciter.reciterName,
  displaySubtitle: t.reciter.reciterName,
  artUri: artUri,
);

/// Counts the starts: finding the artwork takes a moment, and only the last
/// surah tapped may play.
int _starts = 0;

/// Starts [tracks] at [startIndex] in the shared [AudioPlayerProvider].
///
/// A saved file plays from the device; anything else streams. Tracks with
/// neither are dropped, so the queue never stops on a missing file.
/// Playing the surah that is already loaded resumes it instead of restarting.
/// Returns false when nothing could be queued.
Future<bool> startListening(
  BuildContext context, {
  required List<ListeningTrack> tracks,
  int startIndex = 0,
  PlayerType playerType = PlayerType.reciterUnLikedSurahs,
  Duration startAt = Duration.zero,
}) async {
  if (tracks.isEmpty) return false;
  final start = ++_starts;
  final audio = context.read<AudioPlayerProvider>();
  final downloads = context.read<DownloadController>();
  final wanted = tracks[startIndex.clamp(0, tracks.length - 1)];
  audio.streamUrlFor =
      (r, surahId) =>
          (r.serverUrl ?? '').isEmpty ? null : surahAudioUrl(r, surahId);
  audio.savedFileFor =
      (r, surahId) => downloads.singleSavedRecitation(
        reciterId: r.id,
        recitationId: surahId,
      );

  if (audio.playingChapter?.id == wanted.surah.id &&
      audio.playingRecitor?.id == wanted.reciter.id &&
      audio.audioPlayer.audioSource != null) {
    // Stuck waiting for the network: play() switches to the saved file.
    if (!audio.isPlaying || audio.waitingForNetwork.value) await audio.play();
    return true;
  }

  final artwork = await ReciterArtwork.forReciters(
    tracks.map((t) => t.reciter.mainReciterId),
  );
  if (start != _starts) return true;

  final playable = <ListeningTrack>[];
  final sources = <AudioSource>[];
  for (final t in tracks) {
    final tag = mediaItemFor(t, artUri: artwork[t.reciter.mainReciterId]);
    final path = downloads.singleSavedRecitation(
      reciterId: t.reciter.id,
      recitationId: t.surah.id,
    );
    if (path != null) {
      sources.add(AudioSource.file(path, tag: tag));
    } else if ((t.reciter.serverUrl ?? '').isNotEmpty) {
      sources.add(
        AudioSource.uri(
          Uri.parse(surahAudioUrl(t.reciter, t.surah.id)),
          tag: tag,
        ),
      );
    } else {
      continue;
    }
    playable.add(t);
  }
  if (playable.isEmpty) return false;
  final index = playable.indexOf(wanted).clamp(0, playable.length - 1);

  await audio.disposePlayer(notify: false);
  if (start != _starts) return true;
  audio.subscribeToStreams();
  // setPlaylist awaits just_audio's play(), which only completes when
  // playback stops: don't wait for it.
  unawaited(
    audio
        .setPlaylist(
          sources,
          playable.map((t) => t.surah).toList(),
          playable.map((t) => t.reciter).toList(),
          playerType,
          index: index,
        )
        .then((_) {}),
  );
  unawaited(audio.audioPlayer.setLoopMode(LoopMode.off));
  if (startAt > Duration.zero) {
    unawaited(
      audio.audioPlayer.processingStateStream
          .firstWhere((s) => s == ProcessingState.ready)
          .timeout(const Duration(seconds: 15))
          .then((_) => audio.audioPlayer.seek(startAt))
          .catchError((_) => null),
    );
  }
  return true;
}

/// Plays [surah] with [reciter], queueing the rest of the surahs this
/// recitation provides after it, in order.
Future<bool> playSurah(
  BuildContext context, {
  required Reciter reciter,
  required SurahModel surah,
  required List<SurahModel> allSurahs,
  Duration startAt = Duration.zero,
}) {
  final queue = [
    for (final s in allSurahs)
      if (reciter.offersSurah(s.id)) ListeningTrack(reciter, s),
  ];
  var index = queue.indexWhere((t) => t.surah.id == surah.id);
  if (index == -1) {
    queue.insert(0, ListeningTrack(reciter, surah));
    index = 0;
  }
  return startListening(
    context,
    tracks: queue,
    startIndex: index,
    startAt: startAt,
  );
}
