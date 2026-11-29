import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_application_1/core/network/auth_interceptor.dart';
import 'package:flutter_application_1/data/models/favorite_check_dto.dart';
import 'package:flutter_application_1/data/models/favorite_response_dto.dart';
import 'package:flutter_application_1/data/services/favorite_api_service.dart';
import 'package:flutter_application_1/data/storage/token_storage.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> ok(Object? result) => {
  'isSuccess': true,
  'code': 'COMMON200',
  'message': 'ok',
  'result': result,
};

const favoriteJson = {
  'favoriteId': 3,
  'movieId': 550,
  'createdAt': '2026-09-06T12:14:03.000Z',
};

/// 보낸 요청을 기록하고 정해 둔 응답(status, body)을 돌려주는 어댑터
class RecordingAdapter implements HttpClientAdapter {
  RecordingAdapter(this.status, this.body);
  final int status;
  final Object? body;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// 실제 앱처럼 AuthInterceptor를 등록한 보호 Client로 서비스를 만듦
(FavoriteApiService, RecordingAdapter) service(int status, Object? body) {
  final adapter = RecordingAdapter(status, body);
  final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:3000'))
    ..httpClientAdapter = adapter
    ..interceptors.add(AuthInterceptor(MemoryTokenStorage('jwt')));
  return (FavoriteApiService(dio), adapter);
}

void main() {
  group('요청 경로·body·토큰', () {
    test('등록: POST /v8/favorites, body는 movieId만, Bearer 부착', () async {
      final (api, adapter) = service(201, ok(favoriteJson));
      final created = await api.addFavorite(movieId: 550);

      final req = adapter.requests.single;
      expect('${req.method} ${req.path}', 'POST /v8/favorites');
      expect(req.data, {'movieId': 550}); // memberId 없음
      expect(req.headers['Authorization'], 'Bearer jwt');
      expect(created.favoriteId, 3);
      expect(created.movieId, 550);
    });

    test('내 목록: GET /v8/favorites, page 파라미터 없음', () async {
      final (api, adapter) = service(200, ok([favoriteJson]));
      final list = await api.fetchMyFavorites();
      expect(adapter.requests.single.uri.query, isEmpty);
      expect(adapter.requests.single.headers['Authorization'], 'Bearer jwt');
      expect(list.single.createdAt, DateTime.utc(2026, 9, 6, 12, 14, 3));
    });

    test('내 목록이 비었으면 []', () async {
      final (api, _) = service(200, ok([]));
      expect(await api.fetchMyFavorites(), isEmpty);
    });

    test('여부: GET /v8/favorites/{movieId}, 요청한 movieId를 함께 담음', () async {
      final (api, adapter) = service(200, ok({'isFavorite': true}));
      final check = await api.checkFavorite(movieId: 550);
      expect(adapter.requests.single.path, '/v8/favorites/550');
      expect(check.movieId, 550);
      expect(check.isFavorite, isTrue);
    });

    test('해제: DELETE /v8/favorites/{movieId}, 200 + result null', () async {
      final (api, adapter) = service(200, ok(null));
      await api.deleteFavorite(movieId: 550);
      final req = adapter.requests.single;
      expect('${req.method} ${req.path}', 'DELETE /v8/favorites/550');
      expect(req.headers['Authorization'], 'Bearer jwt');
    });
  });

  group('DTO 파싱', () {
    test('FavoriteResponseDto: 객체가 아니면 FormatException', () {
      expect(
        () => FavoriteResponseDto.fromJson([favoriteJson]),
        throwsFormatException,
      );
    });

    test('FavoriteCheckDto: isFavorite가 bool이 아니면 FormatException', () {
      expect(
        () => FavoriteCheckDto.fromJson({'isFavorite': 'y'}, movieId: 1),
        throwsFormatException,
      );
    });
  });

  group('보호 경로 (AuthInterceptor)', () {
    Future<String?> authHeader(String method, String path) async {
      final (_, adapter) = service(200, ok(null));
      final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:3000'))
        ..httpClientAdapter = adapter
        ..interceptors.add(AuthInterceptor(MemoryTokenStorage('jwt')));
      await dio.request(path, options: Options(method: method));
      return adapter.requests.single.headers['Authorization'] as String?;
    }

    test('즐겨찾기 메서드별: 허용된 조합에만 토큰', () async {
      expect(await authHeader('POST', '/v8/favorites'), 'Bearer jwt');
      expect(await authHeader('GET', '/v8/favorites'), 'Bearer jwt');
      expect(await authHeader('GET', '/v8/favorites/550'), 'Bearer jwt');
      expect(await authHeader('DELETE', '/v8/favorites/550'), 'Bearer jwt');
      expect(await authHeader('DELETE', '/v8/favorites'), isNull);
      expect(await authHeader('GET', '/v8/favorites/0'), isNull);
      expect(await authHeader('GET', '/v8/favorites/abc'), isNull);
    });

    test('영화 기록 저장(Challenge)은 POST만 보호', () async {
      expect(await authHeader('POST', '/v8/movie-records'), 'Bearer jwt');
      expect(await authHeader('GET', '/v8/movie-records'), isNull);
    });
  });
}
