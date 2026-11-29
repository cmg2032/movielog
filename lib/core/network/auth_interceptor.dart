import 'package:dio/dio.dart';

import '../../data/storage/token_storage.dart';

/// 기기 보안 저장소에서 토큰을 읽지 못함 (서버 401과 다른 오류)
class TokenStorageReadException implements Exception {
  const TokenStorageReadException();
  @override
  String toString() => '인증 저장소를 읽지 못했습니다.';
}

/// 보호 요청에만 Authorization: Bearer {MovieLog JWT}를 붙이는 Interceptor
/// - 보호용 MovieLog Client에만 등록합니다. 공개용 Client·TMDB Client에는 등록하지 않습니다.
/// - 토큰은 매 요청마다 TokenStorage에서 읽습니다. 로그로 남기지 않습니다.
class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._storage);
  final TokenStorage _storage;

  /// 보호 요청(JWT를 붙일 요청)인지 판단합니다.
  /// - MovieLog 서버가 아닌 곳(TMDB 등)에는 JWT를 붙이지 않습니다.
  ///   명세는 workbook.devnoco.com을 직접 비교하지만, 이 프로젝트는 로컬 서버를 쓰므로
  ///   baseUrl(.env의 MOVIELOG_BASE_URL)과 같은 호스트인지로 판단합니다.
  /// - 로그인·회원가입·중복 확인·유저별 평점 조회는 보호 요청이 아닙니다.
  bool _isProtected(RequestOptions options) {
    if (options.uri.host != Uri.parse(options.baseUrl).host) return false;
    final path = options.uri.path;
    final method = options.method.toUpperCase();

    // 8주차 보호 경로(/v8): 내 정보 조회·수정, 평점 등록·수정·삭제
    // /v8/members/me/ratings는 로컬 서버에 추가한 내 평점 목록입니다.
    final w8Protected =
        path == '/v8/members/me' ||
        path.startsWith('/v8/members/me/') ||
        path == '/v8/ratings' ||
        path.startsWith('/v8/ratings/');

    // 즐겨찾기: 등록(POST)·목록(GET) / 여부 조회(GET)·해제(DELETE)
    final favorites =
        (path == '/v8/favorites' && (method == 'GET' || method == 'POST')) ||
        (RegExp(r'^/v8/favorites/[1-9]\d*$').hasMatch(path) &&
            (method == 'GET' || method == 'DELETE'));
    // 영화 기록 저장(Challenge에서만 사용)
    final movieRecord = path == '/v8/movie-records' && method == 'POST';

    return w8Protected || favorites || movieRecord;
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isProtected(options)) {
      handler.next(options);
      return;
    }
    options.headers.remove('Authorization'); // 이전 요청의 토큰을 재사용하지 않습니다.
    try {
      final token = await _storage.readAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
      handler.next(options);
    } catch (_) {
      // 서버 401과 기기 저장소 실패는 다른 오류입니다.
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.unknown,
          error: const TokenStorageReadException(),
        ),
      );
    }
  }
}
