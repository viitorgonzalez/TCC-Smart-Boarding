import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartboarding_app/core/services/dio_client.dart';
import 'package:smartboarding_app/core/services/storage_service.dart';

class FakeHttpAdapter implements HttpClientAdapter {
  final List<RequestOptions> requests = [];
  final Map<String, ({int status, Object? body})> _routes = {};
  ({int status, Object? body})? _fallback;

  /// Segura a resposta da requisição até o Future completar (rede lenta).
  Future<void> Function(RequestOptions options)? segurar;

  void on(String method, String path, {int status = 200, Object? body}) {
    _routes['${method.toUpperCase()} $path'] = (status: status, body: body);
  }

  void always({int status = 200, Object? body}) {
    _fallback = (status: status, body: body);
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    await segurar?.call(options);
    final key = '${options.method.toUpperCase()} ${options.path}';
    final match = _routes[key] ?? _fallback;
    if (match == null) {
      throw StateError('Nenhuma resposta configurada para $key');
    }
    return ResponseBody.fromString(
      jsonEncode(match.body ?? {}),
      match.status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<FakeHttpAdapter> installFakeHttp({String? token}) async {
  SharedPreferences.setMockInitialValues({});
  await StorageService().clearAuth();
  if (token != null) {
    await StorageService().saveAuth(
      token: token,
      fullName: 'Fernanda Lima',
      role: 'STUDENT',
      email: 'fernanda@edu.unifor.br',
    );
  }
  final adapter = FakeHttpAdapter();
  DioClient.instance.httpClientAdapter = adapter;
  return adapter;
}
