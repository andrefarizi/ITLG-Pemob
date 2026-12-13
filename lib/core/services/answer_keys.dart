import 'package:supabase_flutter/supabase_flutter.dart';

/// Kunci jawaban kuis & ujian yang boleh dilihat pengguna ini.
///
/// Server menyimpan kunci terpisah dari soal: asisten dan dosen menerima semuanya,
/// praktikan hanya untuk kuis/ujian yang sudah ia kumpulkan.
class AnswerKeys {
  final Map<String, Map<int, int>> _byRef;
  const AnswerKeys(this._byRef);

  static const AnswerKeys empty = AnswerKeys({});

  factory AnswerKeys.fromJson(Object? json) {
    if (json is! Map) return empty;
    return AnswerKeys({
      for (final e in json.entries)
        if (e.value is Map)
          e.key.toString(): {
            for (final k in (e.value as Map).entries)
              int.parse(k.key.toString()): (k.value as num).toInt(),
          },
    });
  }

  /// Server yang belum dimigrasi masih menyertakan kunci di soalnya, jadi fungsi
  /// yang belum ada dianggap "tanpa kunci terpisah". Galat lain diteruskan.
  static Future<AnswerKeys> load(SupabaseClient client) async {
    try {
      return AnswerKeys.fromJson(await client.rpc('itlg_kunci_jawaban'));
    } on PostgrestException catch (e) {
      if (e.code == 'PGRST202' || e.code == '42883') return empty;
      rethrow;
    }
  }

  int? quiz(String courseId, int meetingNumber, int position) =>
      _byRef['kuis:$courseId:$meetingNumber']?[position];

  int? exam(String examId, int index) => _byRef['ujian:$examId']?[index];
}
