import 'package:dio/dio.dart';

import '../../models/common_response.dart';
import '../models/movie_record_models.dart';

/// 평점·즐겨찾기 통합 저장 API (Challenge, 보호 Client)
/// 서버가 한 트랜잭션으로 처리하므로 둘 중 하나라도 실패하면 모두 저장되지 않습니다.
/// 실패: COMMON400(입력값), RATING409_1(이미 평점), FAVORITE409_1(이미 즐겨찾기), MEMBER404_1
class MovieRecordApiService {
  MovieRecordApiService(this._authDio);
  final Dio _authDio;

  /// POST /v8/movie-records → 201, result = { rating, favorite }
  Future<MovieRecordResponseDto> createMovieRecord(
    CreateMovieRecordRequest request,
  ) async {
    final response = await _authDio.post(
      '/v8/movie-records',
      data: request.toJson(),
    );
    final body = CommonResponse<MovieRecordResponseDto>.fromJson(
      response.data as Map<String, dynamic>,
      MovieRecordResponseDto.fromJson,
    );
    final result = body.result;
    if (result == null) throw StateError('영화 기록 result가 없습니다.');
    return result;
  }
}
