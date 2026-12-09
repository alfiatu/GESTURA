// Verifikasi cepat security rules Firestore tanpa HP.
//
// Jalankan dari root repo:
//   dart run tool/check_firestore_rules.dart <apiKey> <oauthAccessToken>
//
// Skrip membuat dua akun uji sementara, menguji izin baca/tulis member, lalu
// menghapus akun dan dokumennya kembali. Token OAuth hanya dipakai untuk
// pembersihan (Admin API), bukan untuk menembus rules saat pengujian.
import 'dart:convert';
import 'dart:io';

const projectId = 'gestura-bisindo-app';
const resource = 'projects/$projectId/databases/(default)/documents';
const firestore = 'https://firestore.googleapis.com/v1/$resource';
const identity = 'https://identitytoolkit.googleapis.com/v1';

late final HttpClient _client;
var _failures = 0;

Future<void> main(List<String> args) async {
  if (args.length < 2) {
    stderr.writeln('Butuh API key dan token OAuth.');
    exit(64);
  }
  final apiKey = args[0];
  final oauth = args[1];
  _client = HttpClient();
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final emailA = 'rules-a-$stamp@gestura.test';
  final emailB = 'rules-b-$stamp@gestura.test';

  String? uidA;
  String? uidB;
  try {
    final a = await _signUp(apiKey, emailA);
    final b = await _signUp(apiKey, emailB);
    uidA = a['localId'] as String;
    uidB = b['localId'] as String;
    final tokenA = a['idToken'] as String;

    _check(
      'kamus bisa dibaca tanpa login',
      await _send('GET', '$firestore/words?pageSize=1', null),
      200,
    );

    _check(
      'member membuat profilnya sendiri',
      await _send(
        'PATCH',
        '$firestore/users/$uidA?currentDocument.exists=false',
        tokenA,
        {
          'fields': {
            'name': {'stringValue': 'Uji A'},
            'email': {'stringValue': emailA},
            'role': {'stringValue': 'member'},
            'status': {'stringValue': 'active'},
          },
        },
      ),
      200,
    );

    _check(
      'member tidak boleh menulis kamus',
      await _send('PATCH', '$firestore/words/letter_a', tokenA, {
        'fields': {
          'word': {'stringValue': 'Dibajak'},
        },
      }),
      403,
    );

    _check(
      'member menulis favorit sendiri',
      await _send('PATCH', '$firestore/users/$uidA/favorites/letter_a', tokenA, {
        'fields': {
          'wordId': {'stringValue': 'letter_a'},
        },
      }),
      200,
    );

    _check(
      'member menulis riwayat sendiri',
      await _send('PATCH', '$firestore/users/$uidA/history/uji1', tokenA, {
        'fields': {
          'word': {'stringValue': 'HURUF A'},
          'confidence': {'integerValue': '90'},
          'time': {'timestampValue': DateTime.now().toUtc().toIso8601String()},
        },
      }),
      200,
    );

    _check(
      'member tidak boleh menaikkan peran sendiri',
      await _send('PATCH', '$firestore/users/$uidA', tokenA, {
        'fields': {
          'name': {'stringValue': 'Uji A'},
          'email': {'stringValue': emailA},
          'role': {'stringValue': 'admin'},
          'status': {'stringValue': 'active'},
        },
      }),
      403,
    );

    _check(
      'member tidak boleh membaca profil orang lain',
      await _send('GET', '$firestore/users/$uidB', tokenA),
      403,
    );

    _check(
      'member tidak bisa membaca favorit orang lain',
      await _send(
        'GET',
        '$firestore/users/$uidB/favorites/letter_a',
        tokenA,
      ),
      403,
    );

    stdout.writeln(
      _failures == 0
          ? '\nSEMUA PEMERIKSAAN LULUS'
          : '\n$_failures PEMERIKSAAN GAGAL',
    );
  } finally {
    if (uidA != null) await _deleteDocs(oauth, uidA);
    if (uidB != null) await _deleteDocs(oauth, uidB);
    for (final uid in [uidA, uidB]) {
      if (uid == null) continue;
      await _send(
        'POST',
        '$identity/projects/$projectId/accounts:delete',
        oauth,
        {'localId': uid},
      );
    }
    _client.close(force: true);
  }
  if (_failures > 0) exit(1);
}

Future<Map<String, dynamic>> _signUp(String apiKey, String email) async {
  final result = await _send(
    'POST',
    '$identity/accounts:signUp?key=$apiKey',
    null,
    {
      'email': email,
      'password': 'Gestura-Uji-123',
      'returnSecureToken': true,
    },
  );
  if (result.status != 200) {
    throw StateError('Sign up gagal (${result.status}): ${result.body}');
  }
  return jsonDecode(result.body) as Map<String, dynamic>;
}

Future<void> _deleteDocs(String oauth, String uid) async {
  await _send('DELETE', '$firestore/users/$uid/favorites/letter_a', oauth);
  await _send('DELETE', '$firestore/users/$uid/history/uji1', oauth);
  await _send('DELETE', '$firestore/users/$uid', oauth);
}

Future<({int status, String body})> _send(
  String method,
  String url,
  String? token, [
  Map<String, dynamic>? body,
]) async {
  final request = await _client.openUrl(method, Uri.parse(url));
  if (token != null) request.headers.set('Authorization', 'Bearer $token');
  if (body != null) {
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
  }
  final response = await request.close();
  final text = await response.transform(utf8.decoder).join();
  return (status: response.statusCode, body: text);
}

void _check(String label, ({int status, String body}) result, int expected) {
  final ok = result.status == expected;
  if (!ok) _failures++;
  stdout.writeln(
    '${ok ? 'OK  ' : 'FAIL'} $label → ${result.status} '
    '(diharapkan $expected)',
  );
  if (!ok) stdout.writeln(result.body);
}
