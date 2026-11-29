import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../core/utils/safe_notify.dart';
import '../data/services/tmdb_movie_service.dart';
import '../models/tmdb_genre_dto.dart';
import '../models/tmdb_movie_dto.dart';
import '../models/tmdb_movie_page_dto.dart';
import 'load_phase.dart';

/// 영화 목록·검색의 page 상태 ("더 보기" 방식)
/// - 조건: 장르(목록) 또는 검색어(검색). 검색어가 있으면 Search API, 없으면 Discover API
/// - 조건이 바뀌거나 새로고침하면 generation을 올리고 page 1부터 다시 (이전 목록 비움)
/// - 응답·오류·finally에서 요청 시점의 generation이 현재와 같을 때만 반영
///   → 이전 조건의 느린 응답이 새 결과에 섞이지 않음
/// - 더 보기 성공: 다음 page를 이어 붙이고 id 기준 중복 제거
/// - 더 보기 실패: 목록은 그대로 두고 같은 page를 다시 시도할 수 있게 표시
/// - 마지막 page면 더 보기 숨김
class PagedMoviesViewModel extends ChangeNotifier with SafeNotify {
  PagedMoviesViewModel(this._service, {List<int>? genreIds, String query = ''})
    : condition = (genreIds: _normalize(genreIds), query: query.trim());

  final TmdbMovieService _service;

  /// TMDB는 page 500까지만 응답합니다.
  static const maxTmdbPage = 500;

  /// 현재 조건: 장르(목록 화면, null = 전체)와 검색어(검색 화면)
  ({List<int>? genreIds, String query}) condition;

  List<TmdbMovieDto> movies = const [];
  List<TmdbGenreDto> genres = const []; // 장르 필터용 (목록 화면)
  LoadPhase phase = LoadPhase.idle;
  String? errorMessage; // 첫 page 실패 문구

  /// 다음 page를 불러오는 중 (ready 목록은 지우지 않음)
  bool isLoadingMore = false;

  /// 다음 page 요청이 실패함 → 같은 page 다시 시도
  bool loadMoreFailed = false;

  int _page = 0; // 마지막으로 성공한 page
  int _totalPages = 0;
  int _generation = 0;
  final Set<int> _ids = {};

  bool get hasMore =>
      phase == LoadPhase.ready && _page < _totalPages && _page < maxTmdbPage;

  /// 목록이 비워지는 첫 로딩 중 (장르 변경 버튼 잠금용)
  bool get isBusy => phase == LoadPhase.loading;

  int get currentPage => _page;

  /// 화면 진입: (목록 화면이면) 장르 목록 + 첫 page
  Future<void> loadInitial({bool withGenres = false}) async {
    if (withGenres && genres.isEmpty) {
      try {
        final loaded = await _service.fetchGenres();
        if (isDisposed) return;
        genres = loaded;
      } catch (_) {
        // 장르 이름이 없어도 목록은 보여 줌 (필터만 비어 있음)
      }
    }
    await _loadFirstPage();
  }

  /// 장르 변경 (목록 화면). 같으면 다시 요청하지 않음
  Future<void> applyGenres(List<int>? ids) async {
    final next = _normalize(ids);
    if (_sameIds(next, condition.genreIds) && phase == LoadPhase.ready) return;
    condition = (genreIds: next, query: condition.query);
    await _loadFirstPage();
  }

  /// 검색어 제출 (검색 화면). 빈 검색어는 서버에 보내지 않음
  Future<void> search(String rawQuery) async {
    final query = rawQuery.trim();
    if (query.isEmpty) return;
    condition = (genreIds: condition.genreIds, query: query);
    await _loadFirstPage();
  }

  /// 새로고침·첫 page 재시도: 같은 조건으로 page 1부터
  Future<void> refresh() => _loadFirstPage();

  /// 더 보기 / 다음 page 다시 시도. 진행 중이거나 마지막 page면 무시 (중복 요청 방지)
  Future<void> loadNextPage() async {
    if (isLoadingMore || !hasMore) return;
    final generation = _generation;
    final nextPage = _page + 1;
    isLoadingMore = true;
    loadMoreFailed = false;
    notifyIfAlive();
    try {
      final page = await _fetch(nextPage);
      if (!_isCurrent(generation)) return;
      _append(page.results);
      _page = nextPage;
      _totalPages = page.totalPages;
    } catch (error) {
      if (!_isCurrent(generation)) return;
      loadMoreFailed = true; // 목록은 그대로, 같은 page를 다시 시도
      _debugLog(error);
    } finally {
      if (_isCurrent(generation)) {
        isLoadingMore = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> _loadFirstPage() async {
    final generation = ++_generation; // 이전 조건의 응답은 이후 모두 무시
    movies = const [];
    _ids.clear();
    _page = 0;
    _totalPages = 0;
    isLoadingMore = false;
    loadMoreFailed = false;
    errorMessage = null;
    phase = LoadPhase.loading;
    notifyIfAlive();
    try {
      final page = await _fetch(1);
      if (!_isCurrent(generation)) return;
      _append(page.results);
      _page = 1;
      _totalPages = page.totalPages;
      phase = movies.isEmpty ? LoadPhase.empty : LoadPhase.ready;
    } catch (error) {
      if (!_isCurrent(generation)) return;
      phase = LoadPhase.error;
      errorMessage = condition.query.isEmpty
          ? '영화 목록을 불러오지 못했습니다.'
          : '검색 결과를 불러오지 못했습니다.';
      _debugLog(error);
    } finally {
      if (_isCurrent(generation)) notifyIfAlive();
    }
  }

  Future<TmdbMoviePageDto> _fetch(int page) {
    final query = condition.query;
    return query.isEmpty
        ? _service.discoverMovies(page: page, genreIds: condition.genreIds)
        : _service.searchMovies(query: query, page: page);
  }

  /// id 기준 중복 제거 후 이어 붙임 (TMDB는 page 사이에 같은 영화가 다시 나올 수 있음)
  void _append(List<TmdbMovieDto> results) {
    final fresh = results.where((movie) => _ids.add(movie.id));
    movies = [...movies, ...fresh];
  }

  bool _isCurrent(int generation) => !isDisposed && generation == _generation;

  void _debugLog(Object error) {
    if (error is! DioException && kDebugMode) {
      debugPrint('PagedMoviesViewModel 오류: $error');
    }
  }

  static List<int>? _normalize(List<int>? ids) =>
      (ids == null || ids.isEmpty) ? null : List<int>.of(ids);

  static bool _sameIds(List<int>? a, List<int>? b) {
    if (a == null || b == null) return a == b;
    return a.length == b.length && a.toSet().containsAll(b);
  }

  @override
  void dispose() {
    _generation++; // 진행 중이던 요청의 결과는 반영하지 않음
    super.dispose();
  }
}
