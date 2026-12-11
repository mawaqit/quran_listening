import 'dart:developer';

import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:dio_cache_interceptor_hive_store/dio_cache_interceptor_hive_store.dart';
import 'package:mawaqit_core_logger/mawaqit_core_logger.dart';
import 'package:super_converter/converter/converter.dart';

import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

extension on Map<dynamic, dynamic> {
  Map<String, dynamic> get toStringDynamic {
    Map<String, dynamic> map = {};
    forEach((key, value) {
      if (value is Map) {
        Map<String, dynamic> map2 = {};
        value.forEach((key, value) {
          map2[key.toString()] = value;
        });
        map[key.toString()] = map2;
      } else {
        map[key.toString()] = value;
      }
    });
    return map;
  }
}

const kBaseUrlV4 = 'https://api.quran.com/api/v4/';

String reciterPictureUrl(int mainReciterId) =>
    'https://cdn.mawaqit.net/quran/reciters-pictures/$mainReciterId.jpg';

class QuranApi {
  static final ReciterHiveManager _hiveManager = ReciterHiveManager();
  static final options = CacheOptions(
    policy: CachePolicy.forceCache,
    store: HiveCacheStore(null),
  );
  static final dio = Dio(BaseOptions(baseUrl: kBaseUrlV4))
    ..interceptors.addAll([DioCacheInterceptor(options: options)]);

  static Future<List<Reciter>> reciters({String? language}) async {
    if (language == 'en') language = 'eng';
    var url =
        'https://www.mp3quran.net/api/v3/reciters${language != null ? '?language=$language' : ''}';
    final response = await dio.get<Map>(url);

    log('-------------------- url :  $url');
    List<Reciter> reciters = [];
    response.data!['reciters'].forEach((element) {
      Reciter reciter = Reciter.fromMap(element);
      reciter.mainReciterId = reciter.id;
      for (var mushaf in reciter.mushaf) {
        Reciter r = reciter.copyWith(
          id: mushaf.id,
          serverUrl: mushaf.server,
          style: mushaf.name,
          totalSurah: mushaf.totalSurah,
          surahsList: mushaf.surahsList,
        );
        reciters.add(r);
      }
    });
    return reciters;
  }

  static Future<List<Recitation>> chapterRecitations({
    required int reciterId,
  }) async {
    var url = 'https://mp3quran.net/api/v3/suwar';
    Log.i(
      'QuranApi: Fetching recitations from: $url for reciter ID: $reciterId',
    );

    try {
      final response = await dio.get<Map>(url);
      Log.i('QuranApi: Response status: ${response.statusCode}');
      Log.i('QuranApi: Response data type: ${response.data.runtimeType}');

      if (response.data != null && response.data!.containsKey('audio_files')) {
        final audioFiles = response.data!['audio_files'] as List;
        Log.i('QuranApi: Found ${audioFiles.length} audio files');
        return response.data!.fromList('audio_files', skipInvalid: true);
      } else {
        Log.w('QuranApi: No audio_files found in response');
        return [];
      }
    } catch (e, stackTrace) {
      Log.e(
        'QuranApi: Error fetching recitations: $e',
        error: e,
        stackTrace: stackTrace,
      );
      rethrow;
    }
  }

  static Future<List<SurahModel>> getSurah({required String language}) async {
    if (language == 'en') language = 'eng';
    var url = 'https://mp3quran.net/api/v3/suwar?language=$language';
    final response = await dio.get<Map>(url);
    final surah = response.data!['suwar'];
    final result = (surah as List).map((e) => SurahModel.fromMap(e)).toList();
    return result;
  }
}
