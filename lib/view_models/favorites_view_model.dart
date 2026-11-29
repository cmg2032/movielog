import 'package:flutter/foundation.dart';

import '../core/session/session_guard.dart';
import '../core/utils/map_bounded.dart';
import '../core/utils/safe_notify.dart';
import '../data/models/favorite_list_item.dart';
import '../data/models/favorite_response_dto.dart';
import '../data/services/favorite_api_service.dart';
import '../data/services/tmdb_movie_service.dart';
import '../models/tmdb_movie_dto.dart';
import 'load_phase.dart';

/// 내 즐겨찾기 (/my/favorites)
/// - GET /v8/favorites(JWT)로 목록을 받고, movieId마다 TMDB 영화 정보를 가져와 카드로 합침
/// - TMDB 요청은 mapBounded로 한 번에 최대 5개, 카드별 실패는 그 카드만 표시·재조회
/// - 사용자별 즐겨찾기(items)와 TMDB 공개 영화 정보(_movieCache)는 다른 Map에 보관
/// - 세션이 바뀌었거나 화면이 사라진 뒤 도착한 응답은 반영하지 않음
class FavoritesViewModel extends ChangeNotifier with SafeNotify {
  FavoritesViewModel({
    required this.favoriteApi,
    required this.movieService,
    required this.sessionGuard,
    required this.accountId,
  });

  final FavoriteApiService favoriteApi;
  final TmdbMovieService movieService;
  final SessionGuard sessionGuard;
  final String accountId;

  static const maxConcurrentMovieRequests = 5;

  LoadPhase phase = LoadPhase.idle;
  List<FavoriteListItem> items = const [];
  String? errorMessage;

  /// TMDB 공개 영화 정보 캐시 (movieId → 영화). 사용자 정보는 넣지 않음
  final Map<int, TmdbMovieDto> _movieCache = {};
  int _loadVersion = 0;

  bool _isCurrent(int generation, int version) =>
      !isDisposed &&
      sessionGuard.isCurrent(generation, accountId) &&
      version == _loadVersion;

  /// 목록 불러오기 (화면 진입·다시 시도·상세에서 돌아왔을 때)
  /// [silent]: 이미 목록이 있으면 로딩 화면 없이 갱신
  Future<void> load({bool silent = false}) async {
    final generation = sessionGuard.generation;
    if (!sessionGuard.isCurrent(generation, accountId) || isDisposed) return;
    final version = ++_loadVersion;
    if (!silent || items.isEmpty) {
      phase = LoadPhase.loading;
      errorMessage = null;
      notifyIfAlive();
    }
    try {
      final favorites = await favoriteApi.fetchMyFavorites();
      if (!_isCurrent(generation, version)) return;
      if (favorites.isEmpty) {
        items = const [];
        phase = LoadPhase.empty;
        notifyIfAlive();
        return;
      }
      final merged = await mapBounded<FavoriteResponseDto, FavoriteListItem>(
        favorites,
        _withMovie, // 카드별 실패는 결과 값(movieFailed)으로 바꿔서 전체가 실패하지 않음
        limit: maxConcurrentMovieRequests,
      );
      if (!_isCurrent(generation, version)) return;
      items = merged;
      phase = LoadPhase.ready;
    } catch (_) {
      if (!_isCurrent(generation, version)) return;
      // 401은 보호 Client가 세션을 한 번만 정리 (여기서는 안내만)
      if (items.isEmpty) {
        phase = LoadPhase.error;
        errorMessage = '즐겨찾기를 불러오지 못했습니다.';
      }
    }
    notifyIfAlive();
  }

  /// 조회에 실패한 카드 하나만 TMDB 정보를 다시 가져옴
  Future<void> retryMovie(int movieId) async {
    final generation = sessionGuard.generation;
    final version = _loadVersion;
    final index = items.indexWhere((item) => item.movieId == movieId);
    if (index < 0 || items[index].isRetrying) return;
    _replace(movieId, items[index].copyWith(isRetrying: true));
    final updated = await _withMovie(items[index].favorite);
    if (!_isCurrent(generation, version)) return;
    _replace(movieId, updated);
  }

  Future<FavoriteListItem> _withMovie(FavoriteResponseDto favorite) async {
    final cached = _movieCache[favorite.movieId];
    if (cached != null) {
      return FavoriteListItem(favorite: favorite, movie: cached);
    }
    try {
      final movie = await movieService.findMovieById(favorite.movieId);
      if (movie != null) _movieCache[favorite.movieId] = movie;
      // TMDB에 없는 영화(null)는 실패가 아니라 정보 없음 → placeholder
      return FavoriteListItem(favorite: favorite, movie: movie);
    } catch (_) {
      return FavoriteListItem(favorite: favorite, movieFailed: true);
    }
  }

  void _replace(int movieId, FavoriteListItem item) {
    items = [
      for (final current in items) current.movieId == movieId ? item : current,
    ];
    notifyIfAlive();
  }

  @override
  void dispose() {
    _loadVersion++;
    super.dispose();
  }
}
