import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_application_1/core/session/session_guard.dart';
import 'package:flutter_application_1/data/models/favorite_response_dto.dart';
import 'package:flutter_application_1/data/models/movie_record_models.dart';
import 'package:flutter_application_1/data/services/favorite_api_service.dart';
import 'package:flutter_application_1/data/services/movie_record_api_service.dart';
import 'package:flutter_application_1/data/services/tmdb_movie_service.dart';
import 'package:flutter_application_1/models/tmdb_movie_dto.dart';
import 'package:flutter_application_1/view_models/favorites_view_model.dart';
import 'package:flutter_application_1/view_models/load_phase.dart';
import 'package:flutter_test/flutter_test.dart';

FavoriteResponseDto fav(int movieId) => FavoriteResponseDto(
  favoriteId: movieId,
  movieId: movieId,
  createdAt: DateTime(2026),
);

TmdbMovieDto movie(int id) => TmdbMovieDto.fromJson({
  'id': id,
  'title': '영화 $id',
  'overview': '',
  'poster_path': '/p$id.jpg',
  'genre_ids': <int>[],
  'vote_average': 7.0,
  'popularity': 1.0,
  'release_date': '2024-01-01',
  'vote_count': 1,
});

class FakeFavoriteApi extends FavoriteApiService {
  FakeFavoriteApi(this.favorites) : super(Dio());
  List<FavoriteResponseDto> favorites;
  Object? error;
  Completer<void>? gate;

  @override
  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    await gate?.future;
    if (error != null) throw error!;
    return favorites;
  }
}

/// movieId별 TMDB 응답: failing에 있으면 네트워크 실패, missing에 있으면 TMDB에 없음(null)
class FakeTmdb extends TmdbMovieService {
  FakeTmdb() : super(Dio());
  final Set<int> failing = {};
  final Set<int> missing = {};
  final calls = <int>[];

  @override
  Future<TmdbMovieDto?> findMovieById(int movieId) async {
    calls.add(movieId);
    if (failing.contains(movieId)) {
      throw DioException(
        requestOptions: RequestOptions(path: '/movie/$movieId'),
        type: DioExceptionType.connectionError,
      );
    }
    if (missing.contains(movieId)) return null;
    return movie(movieId);
  }
}

(FavoritesViewModel, SessionGuard) setUp(FakeFavoriteApi api, FakeTmdb tmdb) {
  final guard = SessionGuard()..startSession('a@b.c');
  return (
    FavoritesViewModel(
      favoriteApi: api,
      movieService: tmdb,
      sessionGuard: guard,
      accountId: 'a@b.c',
    ),
    guard,
  );
}

void main() {
  group('FavoritesViewModel', () {
    test('movieId로 TMDB 정보를 합쳐 카드 생성 (순서 유지)', () async {
      final (vm, _) = setUp(FakeFavoriteApi([fav(550), fav(13)]), FakeTmdb());
      await vm.load();
      expect(vm.phase, LoadPhase.ready);
      expect(vm.items.map((i) => i.movie?.title), ['영화 550', '영화 13']);
    });

    test('즐겨찾기가 없으면 empty, 목록 조회 실패면 error', () async {
      final api = FakeFavoriteApi([]);
      final (vm, _) = setUp(api, FakeTmdb());
      await vm.load();
      expect(vm.phase, LoadPhase.empty);

      api.error = DioException(
        requestOptions: RequestOptions(path: '/v8/favorites'),
        type: DioExceptionType.connectionError,
      );
      await vm.load();
      expect(vm.phase, LoadPhase.error);
      expect(vm.errorMessage, '즐겨찾기를 불러오지 못했습니다.');
    });

    test('영화 정보 부분 실패: 그 카드만 실패 표시 → 그 카드만 다시 조회', () async {
      final tmdb = FakeTmdb()..failing.add(13);
      final (vm, _) = setUp(FakeFavoriteApi([fav(550), fav(13)]), tmdb);
      await vm.load();

      expect(vm.phase, LoadPhase.ready); // 전체가 실패하지 않음
      expect(vm.items[0].movie, isNotNull);
      expect(vm.items[1].movieFailed, isTrue);

      tmdb.failing.clear();
      tmdb.calls.clear();
      await vm.retryMovie(13);
      expect(tmdb.calls, [13]); // 실패한 카드만
      expect(vm.items[1].movie?.title, '영화 13');
      expect(vm.items[1].movieFailed, isFalse);
    });

    test('TMDB에 없는 영화는 실패가 아니라 정보 없음(placeholder)', () async {
      final tmdb = FakeTmdb()..missing.add(999);
      final (vm, _) = setUp(FakeFavoriteApi([fav(999)]), tmdb);
      await vm.load();
      expect(vm.items.single.movie, isNull);
      expect(vm.items.single.movieFailed, isFalse);
    });

    test('응답 전에 계정이 바뀌면 이전 계정의 즐겨찾기를 반영하지 않음', () async {
      final api = FakeFavoriteApi([fav(550)])..gate = Completer<void>();
      final (vm, guard) = setUp(api, FakeTmdb());
      final pending = vm.load();
      guard
        ..invalidate()
        ..startSession('other@b.c');
      api.gate!.complete();
      await pending;
      expect(vm.items, isEmpty);
      expect(vm.phase, isNot(LoadPhase.ready));
    });
  });

  group('POST /v8/movie-records (Challenge)', () {
    test('요청 body: movieId, score, comment, addToFavorites (memberId 없음)', () {
      const request = CreateMovieRecordRequest(
        movieId: 550,
        score: 3,
        comment: ' 예시 후기 ',
        addToFavorites: true,
      );
      expect(request.toJson(), {
        'movieId': 550,
        'score': 3,
        'comment': '예시 후기',
        'addToFavorites': true,
      });
      const noComment = CreateMovieRecordRequest(
        movieId: 550,
        score: 5,
        addToFavorites: false,
      );
      expect(noComment.toJson().containsKey('comment'), isFalse);
      expect(noComment.toJson()['addToFavorites'], isFalse); // 필수 boolean
    });

    test(
      '응답: rating은 RatingDto, addToFavorites=false면 favorite null',
      () async {
        final adapter = _JsonAdapter({
          'isSuccess': true,
          'code': 'COMMON201',
          'message': 'ok',
          'result': {
            'rating': {
              'ratingId': 1,
              'movieId': 550,
              'score': 3,
              'comment': null,
              'createdAt': '2026-10-30T12:00:00Z',
            },
            'favorite': null,
          },
        });
        final dio = Dio()..httpClientAdapter = adapter;
        final record = await MovieRecordApiService(dio).createMovieRecord(
          const CreateMovieRecordRequest(
            movieId: 550,
            score: 3,
            addToFavorites: false,
          ),
        );
        expect(adapter.lastPath, '/v8/movie-records');
        expect(record.rating.score, 3);
        expect(record.favorite, isNull);
      },
    );
  });
}

class _JsonAdapter implements HttpClientAdapter {
  _JsonAdapter(this.body);
  final Object body;
  String? lastPath;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastPath = options.path;
    return ResponseBody.fromString(
      jsonEncode(body),
      201,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
