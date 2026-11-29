import '../../models/rating_dto.dart';
import 'favorite_response_dto.dart';

/// 평점·즐겨찾기 통합 저장 요청: POST /v8/movie-records (Challenge)
/// { movieId, score(1~5 정수), comment(선택), addToFavorites(필수) }
class CreateMovieRecordRequest {
  const CreateMovieRecordRequest({
    required this.movieId,
    required this.score,
    this.comment,
    required this.addToFavorites,
  });

  final int movieId; // TMDB 영화 id
  final int score;
  final String? comment;
  final bool addToFavorites;

  Map<String, dynamic> toJson() => {
    'movieId': movieId,
    'score': score,
    if (comment != null && comment!.trim().isNotEmpty)
      'comment': comment!.trim(),
    'addToFavorites': addToFavorites,
  };
}

/// 통합 저장 응답 result: { rating, favorite }
/// addToFavorites가 false이면 favorite이 null인 것이 정상입니다.
class MovieRecordResponseDto {
  const MovieRecordResponseDto({required this.rating, this.favorite});

  factory MovieRecordResponseDto.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException(
        'MovieRecordResponseDto must be a JSON object.',
      );
    }
    final favorite = json['favorite'];
    return MovieRecordResponseDto(
      rating: RatingDto.fromJson(json['rating'] as Map<String, dynamic>),
      favorite: favorite == null
          ? null
          : FavoriteResponseDto.fromJson(favorite),
    );
  }

  final RatingDto rating;
  final FavoriteResponseDto? favorite;
}
