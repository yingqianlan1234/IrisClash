import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:fl_clash/features/connection/ai/gateway.dart';
import 'package:flutter_test/flutter_test.dart';

class _Adapter implements HttpClientAdapter {
  late RequestOptions last;
  int status = 200;
  String response = '';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    last = options;
    return ResponseBody.fromString(response, status);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  test('one object is required and malformed content stays readable', () {
    for (final input in [
      'plain',
      '{}',
      '{"reply":"hello"}',
      '[]',
      '{"reply":1,"rule":null}',
      '{"reply":"hi","rule":[]}',
    ]) {
      expect(parseAnswer(input), (reply: input, rule: null, malformed: true));
    }
    expect(parseAnswer('{"reply":"hi","rule":null}').malformed, isFalse);
    expect(
      parseAnswer('{"reply":"hi","rule":{"type":"add"}}').rule?['type'],
      'add',
    );
  });

  test('redeem is anonymous and only chat and quota carry the pass', () async {
    final adapter = _Adapter();
    final gateway = AssistantGateway(Dio()..httpClientAdapter = adapter);
    addTearDown(gateway.close);
    adapter.response = '{"pass_token":"fake-pass","daily_limit":12}';
    final pass = await gateway.redeem('fake-code');
    expect(pass, 'fake-pass');
    expect(
      adapter.last.uri.toString(),
      'https://panel.yingqianlan.top/api/ai/redeem',
    );
    expect(adapter.last.method, 'POST');
    expect(adapter.last.headers.containsKey('Authorization'), isFalse);
    expect(adapter.last.data, {'code': 'fake-code'});
    adapter.response =
        '{"used_today":2,"daily_limit":12,"global_used_today":3,"global_daily_limit":18,"day":"day"}';
    expect(await gateway.quota(pass), (used: 2, limit: 12));
    expect(adapter.last.uri.path, '/api/ai/quota');
    expect(adapter.last.method, 'GET');
    expect(adapter.last.headers['Authorization'], 'Bearer fake-pass');
    adapter.response = jsonEncode({
      'choices': [
        {
          'message': {'content': 'hello'},
        },
      ],
    });
    const messages = [
      {'role': 'user', 'content': 'hello'},
    ];
    expect(await gateway.chat(pass, messages), 'hello');
    expect(adapter.last.uri.path, '/api/ai/chat');
    expect(adapter.last.headers['Authorization'], 'Bearer fake-pass');
    expect(adapter.last.data, {'messages': messages, 'max_tokens': 2048});
    expect(adapter.last.followRedirects, isFalse);
  });

  test('non-JSON errors and nested errors map without leaking body', () async {
    final adapter = _Adapter()..response = 'unstructured';
    final gateway = AssistantGateway(Dio()..httpClientAdapter = adapter);
    addTearDown(gateway.close);
    for (final entry in {
      403: AssistantError.revoked,
      404: AssistantError.missing,
      409: AssistantError.redeemed,
    }.entries) {
      adapter.status = entry.key;
      await expectLater(gateway.redeem('fake'), throwsA(entry.value));
    }
    for (final entry in {
      401: AssistantError.invalid,
      403: AssistantError.invalid,
      429: AssistantError.limited,
      502: AssistantError.upstream,
      503: AssistantError.unavailable,
    }.entries) {
      adapter.status = entry.key;
      if (entry.key == 503)
        adapter.response = '{"error":{"code":"UPSTREAM_UNCONFIGURED"}}';
      await expectLater(gateway.chat('fake', []), throwsA(entry.value));
    }
  });
}
