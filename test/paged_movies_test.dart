import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_application_1/core/utils/map_bounded.dart';
import 'package:flutter_application_1/data/services/tmdb_movie_service.dart';
import 'package:flutter_application_1/models/tmdb_movie_dto.dart';
import 'package:flutter_application_1/models/tmdb_movie_page_dto.dart';
import 'package:flutter_application_1/view_models/load_phase.dart';
import 'package:flutter_application_1/view_models/paged_movies_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

TmdbMovieDto movie(int id) => TmdbMovieDto.fromJson({
  'id': id,
  'title': '영화 $id',
  'overview': '',
  'poster_path': null,
  'genre_ids': <int>[],
  'vote_average': 7.0,
  'popularity': 1.0,
  'release_date': '2024-01-01',
  'vote_count': 1,
});

TmdbMoviePageDto pageOf(int page, List<int> ids, {int totalPages = 3}) =>
    TmdbMoviePageDto(
      page: page,
      results: ids.map(movie).toList(),
      totalPages: totalPages,
      totalResults: ids.length,
    );

/// 요청을 기록하고, gates에 Completer를 넣으면 그 요청을 직접 끝낼 때까지 기다림
class FakeTmdb extends TmdbMovieService {
  FakeTmdb() : super(Dio());
  final calls = <String>[];
  final Map<String, Completer<void>> gates = {};
  final Map<String, TmdbMoviePageDto> pages = {};
  final Set<String> failing = {};

  Future<TmdbMoviePageDto> _respond(String key) async {
    calls.add(key);
    await gates[key]?.future;
    if (failing.contains(key)) {
      throw DioException(
        requestOptions: RequestOptions(path: key),
        type: DioExceptionType.connectionError,
      );
    }
    return pages[key] ?? pageOf(1, const [], totalPages: 1);
  }

  @override
  Future<TmdbMoviePageDto> discoverMovies({
    required int page,
    List<int>? genreIds,
  }) => _respond('discover:${genreIds?.join(',') ?? 'all'}:$page');

  @override
  Future<TmdbMoviePageDto> searchMovies({
    required String query,
    required int page,
  }) => _respond('search:$query:$page');
}

void main() {
  group('mapBounded', () {
    test('결과는 입력 순서대로, 동시에 최대 limit개', () async {
      var running = 0;
      var peak = 0;
      final result = await mapBounded<int, int>(List.generate(12, (i) => i), (
        n,
      ) async {
        running++;
        if (running > peak) peak = running;
        await Future<void>.delayed(Duration(milliseconds: 12 - n));
        running--;
        return n * 10;
      }, limit: 5);
      expect(result, List.generate(12, (i) => i * 10));
      expect(peak, 5);
    });

    test('빈 목록이면 빈 결과', () async {
      expect(await mapBounded<int, int>([], (n) async => n), isEmpty);
    });
  });

  group('PagedMoviesViewModel', () {
    test('첫 page → 더 보기로 이어 붙이고 중복 제거, 마지막 page면 더 보기 없음', () async {
      final api = FakeTmdb()
        ..pages['discover:all:1'] = pageOf(1, [1, 2], totalPages: 2)
        ..pages['discover:all:2'] = pageOf(2, [2, 3], totalPages: 2);
      final vm = PagedMoviesViewModel(api);

      await vm.loadInitial();
      expect(vm.phase, LoadPhase.ready);
      expect(vm.hasMore, isTrue);

      await vm.loadNextPage();
      expect(vm.movies.map((m) => m.id), [1, 2, 3]); // 2는 한 번만
      expect(vm.hasMore, isFalse);

      await vm.loadNextPage(); // 마지막 page 이후 요청 없음
      expect(api.calls.where((c) => c.endsWith(':3')), isEmpty);
    });

    test('결과가 없으면 empty, 첫 page 실패면 error', () async {
      final api = FakeTmdb()..failing.add('search:없는영화:1');
      final vm = PagedMoviesViewModel(api);

      await vm.search('빈결과');
      expect(vm.phase, LoadPhase.empty);

      await vm.search('없는영화');
      expect(vm.phase, LoadPhase.error);
      expect(vm.errorMessage, '검색 결과를 불러오지 못했습니다.');
    });

    test('빈 검색어는 서버에 보내지 않음', () async {
      final api = FakeTmdb();
      final vm = PagedMoviesViewModel(api);
      await vm.search('   ');
      expect(api.calls, isEmpty);
      expect(vm.phase, LoadPhase.idle);
    });

    test('추가 요청 실패: 목록 유지, 같은 page 재시도', () async {
      final api = FakeTmdb()
        ..pages['discover:all:1'] = pageOf(1, [1, 2])
        ..pages['discover:all:2'] = pageOf(2, [3, 4])
        ..failing.add('discover:all:2');
      final vm = PagedMoviesViewModel(api);
      await vm.loadInitial();

      await vm.loadNextPage();
      expect(vm.loadMoreFailed, isTrue);
      expect(vm.movies.length, 2);

      api.failing.clear();
      await vm.loadNextPage(); // 같은 page 2 다시
      expect(api.calls.where((c) => c == 'discover:all:2').length, 2);
      expect(vm.movies.map((m) => m.id), [1, 2, 3, 4]);
      expect(vm.loadMoreFailed, isFalse);
    });

    test('더 보기 진행 중 다시 눌러도 요청은 한 번', () async {
      final api = FakeTmdb()
        ..pages['discover:all:1'] = pageOf(1, [1])
        ..pages['discover:all:2'] = pageOf(2, [2])
        ..gates['discover:all:2'] = Completer<void>();
      final vm = PagedMoviesViewModel(api);
      await vm.loadInitial();

      final first = vm.loadNextPage();
      await vm.loadNextPage();
      expect(vm.isLoadingMore, isTrue);
      api.gates['discover:all:2']!.complete();
      await first;
      expect(api.calls.where((c) => c == 'discover:all:2').length, 1);
    });

    test('검색어를 바꾸면 이전 검색어의 느린 응답은 새 결과에 섞이지 않음', () async {
      final api = FakeTmdb()
        ..pages['search:별빛:1'] = pageOf(1, [10, 11])
        ..pages['search:달빛:1'] = pageOf(1, [20])
        ..gates['search:별빛:1'] = Completer<void>();
      final vm = PagedMoviesViewModel(api);

      final slow = vm.search('별빛'); // 응답이 늦게 옴
      await vm.search('달빛'); // 새 검색어 (먼저 끝남)
      api.gates['search:별빛:1']!.complete();
      await slow;

      expect(vm.condition.query, '달빛');
      expect(vm.movies.map((m) => m.id), [20]);
    });

    test('장르를 바꾸면 이전 page 응답은 버리고 page 1부터', () async {
      final api = FakeTmdb()
        ..pages['discover:all:1'] = pageOf(1, [1, 2])
        ..pages['discover:all:2'] = pageOf(2, [3])
        ..pages['discover:18:1'] = pageOf(1, [7])
        ..gates['discover:all:2'] = Completer<void>();
      final vm = PagedMoviesViewModel(api);
      await vm.loadInitial();

      final pending = vm.loadNextPage(); // 전체 장르의 2 page (느림)
      await vm.applyGenres([18]); // 드라마로 변경
      api.gates['discover:all:2']!.complete();
      await pending;

      expect(vm.movies.map((m) => m.id), [7]);
      expect(vm.currentPage, 1);
      expect(vm.isLoadingMore, isFalse);
    });

    test('dispose 뒤 도착한 응답은 예외 없이 무시', () async {
      final api = FakeTmdb()..gates['discover:all:1'] = Completer<void>();
      final vm = PagedMoviesViewModel(api);
      final pending = vm.loadInitial();
      vm.dispose();
      api.gates['discover:all:1']!.complete();
      await pending;
      expect(vm.isDisposed, isTrue);
    });
  });
}
