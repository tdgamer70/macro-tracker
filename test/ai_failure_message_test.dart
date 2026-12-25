import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_tracker/services/ai_recognizer.dart';

void main() {
  HttpAiRecognizer withReply(MockClientHandler h) => HttpAiRecognizer(
      endpoint: 'http://proxy.test/recognize', client: MockClient(h));

  Future<String> failure(HttpAiRecognizer r) async {
    try {
      await r.fromText('banana');
    } catch (e) {
      return aiFailureMessage(e);
    }
    return 'no failure';
  }

  test('unreachable server points at the network, with the OS reason', () async {
    final msg = await failure(withReply((_) async => throw http.ClientException(
        'Connection failed (OS Error: No route to host, errno = 65)')));
    expect(msg, contains("Can't reach the photo server (No route to host)"));
    expect(msg, contains('Local Network'));
  });

  test('server error shows its status', () async {
    final msg = await failure(withReply((_) async => http.Response('x', 500)));
    expect(msg, contains('error 500'));
  });

  test('timeout and unreadable replies are told apart', () async {
    expect(aiFailureMessage(TimeoutException('t')), contains('too long'));
    final msg = await failure(withReply((_) async => http.Response('<html>', 200)));
    expect(msg, contains("Couldn't read"));
  });
}
