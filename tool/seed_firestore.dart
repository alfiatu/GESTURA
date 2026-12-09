// Menulis kata bawaan ke Firestore sekali saja, tanpa service account.
//
// Jalankan dari root repo:
//   dart run tool/seed_firestore.dart <access-token-oauth>
//
// Skrip hanya menambah dokumen yang belum ada, jadi aman diulang dan tidak
// menimpa perubahan admin. Token bisa diambil dari sesi Firebase CLI; skrip ini
// sengaja tidak menyimpan kredensial apa pun.
import 'dart:convert';
import 'dart:io';

import 'package:gestura/core/seed_words.dart';

const projectId = 'gestura-bisindo-app';
const resource = 'projects/$projectId/databases/(default)/documents';
const base = 'https://firestore.googleapis.com/v1/$resource';

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('Token akses wajib diberikan sebagai argumen.');
    exit(64);
  }
  final token = args.first;
  final client = HttpClient();

  try {
    final existing = await _get(client, token, '$base/words?pageSize=300');
    final ids = <String>{
      for (final doc in (existing['documents'] as List? ?? const []))
        (doc as Map<String, dynamic>)['name'].toString().split('/').last,
    };

    final missing = kSeedWords.where((word) => !ids.contains(word.id)).toList();
    if (missing.isEmpty) {
      stdout.writeln('Semua ${kSeedWords.length} kata sudah ada.');
      return;
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final writes = [
      for (final word in missing)
        {
          'update': {
            'name': '$resource/words/${word.id}',
            'fields': {
              'word': {'stringValue': word.word},
              'category': {'stringValue': word.category},
              'meaning': {'stringValue': word.meaning},
              'example': {'stringValue': word.example},
              'howTo': {'stringValue': word.howTo},
              'createdAt': {'timestampValue': now},
              'updatedAt': {'timestampValue': now},
            },
          },
        },
    ];

    await _post(
      client,
      token,
      '$base:commit',
      jsonEncode({'writes': writes}),
    );
    stdout.writeln('${missing.length} kata ditambahkan ke Firestore.');
  } finally {
    client.close(force: true);
  }
}

Future<Map<String, dynamic>> _get(
  HttpClient client,
  String token,
  String url,
) async {
  final request = await client.getUrl(Uri.parse(url));
  request.headers.set('Authorization', 'Bearer $token');
  final response = await request.close();
  final body = await response.transform(utf8.decoder).join();
  if (response.statusCode != 200) {
    throw StateError('GET $url gagal (${response.statusCode}): $body');
  }
  return jsonDecode(body) as Map<String, dynamic>;
}

Future<void> _post(
  HttpClient client,
  String token,
  String url,
  String payload,
) async {
  final request = await client.postUrl(Uri.parse(url));
  request.headers
    ..set('Authorization', 'Bearer $token')
    ..contentType = ContentType.json;
  request.write(payload);
  final response = await request.close();
  final body = await response.transform(utf8.decoder).join();
  if (response.statusCode != 200) {
    throw StateError('POST $url gagal (${response.statusCode}): $body');
  }
  stdout.writeln(body);
}
