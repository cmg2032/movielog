import '../../models/tmdb_movie_dto.dart';
import 'favorite_response_dto.dart';

/// 내 즐겨찾기 카드 한 장: MovieLog 즐겨찾기 + TMDB 영화 정보 (movieId로 결합)
/// - movie가 null이면 TMDB 정보 없음 → placeholder
/// - movieFailed면 조회 실패 → 그 카드만 다시 조회
class FavoriteListItem {
  const FavoriteListItem({
    required this.favorite,
    this.movie,
    this.movieFailed = false,
    this.isRetrying = false,
  });

  final FavoriteResponseDto favorite;
  final TmdbMovieDto? movie;
  final bool movieFailed;
  final bool isRetrying;

  int get movieId => favorite.movieId;

  FavoriteListItem copyWith({
    TmdbMovieDto? movie,
    bool? movieFailed,
    bool? isRetrying,
  }) {
    return FavoriteListItem(
      favorite: favorite,
      movie: movie ?? this.movie,
      movieFailed: movieFailed ?? this.movieFailed,
      isRetrying: isRetrying ?? this.isRetrying,
    );
  }
}
