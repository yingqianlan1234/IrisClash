import 'dart:convert';

import 'package:dio/dio.dart';

enum AssistantError implements Exception {
  missing,
  revoked,
  redeemed,
  invalid,
  limited,
  unavailable,
  upstream,
  network,
  sensitive,
  stale,
  duplicate,
  shadow,
  unsupported,
  unverified,
  storage,
  expired,
}

typedef Message = Map<String, String>;

class AssistantGateway {
  final Dio _dio;
  AssistantGateway([Dio? client])
    : _dio =
          client ??
          Dio(
            BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              sendTimeout: const Duration(seconds: 15),
              receiveTimeout: const Duration(seconds: 90),
            ),
          );

  void close() => _dio.close(force: true);

  Future<Map<String, dynamic>> _request(
    String path, {
    String? pass,
    Object? body,
  }) async {
    try {
      final res = await _dio.request<Object?>(
        'https://panel.yingqianlan.top/api/ai/$path',
        data: body,
        options: Options(
          method: body == null ? 'GET' : 'POST',
          followRedirects: false,
          receiveTimeout: path == 'quota' ? const Duration(seconds: 4) : null,
          responseType: ResponseType.plain,
          validateStatus: (_) => true,
          headers: {if (pass != null) 'Authorization': 'Bearer $pass'},
        ),
      );
      if (res.statusCode != 200) {
        Object? error;
        try {
          final body = res.data is String
              ? jsonDecode(res.data as String)
              : res.data;
          if (body is Map) {
            final nested = body['error'];
            error = nested is Map ? nested['code'] : nested ?? body['code'];
          }
        } on FormatException {}
        throw switch (res.statusCode) {
          401 => AssistantError.invalid,
          403 => pass == null ? AssistantError.revoked : AssistantError.invalid,
          404 when pass == null => AssistantError.missing,
          409 when pass == null => AssistantError.redeemed,
          429 => AssistantError.limited,
          503
              when error == null ||
                  error == 'UPSTREAM_UNCONFIGURED' ||
                  error is! String =>
            AssistantError.unavailable,
          503 => AssistantError.upstream,
          502 => AssistantError.upstream,
          _ => AssistantError.network,
        };
      }
      final data = res.data;
      return (data is String ? jsonDecode(data) : data) as Map<String, dynamic>;
    } on AssistantError {
      rethrow;
    } catch (_) {
      throw AssistantError.network;
    }
  }

  Future<String> redeem(String code) async {
    final data = await _request('redeem', body: {'code': code});
    if (data['pass_token'] case final String pass when pass.trim().isNotEmpty)
      return pass;
    throw AssistantError.network;
  }

  Future<({int used, int limit})> quota(String pass) async {
    final data = await _request('quota', pass: pass);
    if (data case {
      'used_today': final int used,
      'daily_limit': final int limit,
    })
      return (used: used, limit: limit);
    throw AssistantError.network;
  }

  Future<String> chat(String pass, List<Message> messages) async {
    final data = await _request(
      'chat',
      pass: pass,
      body: {'messages': messages, 'max_tokens': 2048},
    );
    if (data case {
      'choices': [{'message': {'content': final String content}}, ...],
    })
      return content;
    throw AssistantError.upstream;
  }
}

typedef Answer = ({String reply, Map<String, dynamic>? rule, bool malformed});

Answer parseAnswer(String raw) {
  try {
    final data = jsonDecode(raw);
    if (data case {'reply': final String reply, 'rule': final Object? rule}
        when reply.trim().isNotEmpty &&
            (rule == null || rule is Map<String, dynamic>)) {
      return (
        reply: reply,
        rule: rule as Map<String, dynamic>?,
        malformed: false,
      );
    }
  } on FormatException {}
  return (reply: raw, rule: null, malformed: true);
}
