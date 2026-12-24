import 'package:mawaqit_quran_listening/mawaqit_quran_listening.dart';

Reciter recitation(
  int id, {
  int? main,
  String name = 'Reciter',
  List<int>? surahs,
}) => Reciter(
  id: id,
  mainReciterId: main ?? id,
  reciterName: name,
  mushaf: const [],
  surahsList:
      surahs?.map((s) => '$s').toList() ??
      List.generate(114, (i) => '${i + 1}'),
);
