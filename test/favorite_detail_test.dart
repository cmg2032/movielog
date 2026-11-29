import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_application_1/core/session/auth_session_bridge.dart';
import 'package:flutter_application_1/core/session/session_guard.dart';
import 'package:flutter_application_1/data/models/favorite_check_dto.dart';
import 'package:flutter_application_1/data/models/favorite_response_dto.dart';
import 'package:flutter_application_1/data/services/favorite_api_service.dart';
import 'package:flutter_application_1/view_models/favorite_detail_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

DioException apiError(int status, String code) {
  final options = RequestOptions(path: '/v8/favorites');
  return DioException(
    requestOptions: options,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: {'isSuccess': false, 'code': code, 'message': 'x'},
    ),
  );
}

/// 서버 상태(serverFavorite)를 흉내 내는 가짜 즐겨찾기 API
class FakeFavoriteApi extends FavoriteApiService {
  FakeFavoriteApi({this.serverFavorite = false}) : super(Dio());
  bool serverFavorite;
  Object? addError;
  Object? deleteError;
  Object? checkError;
  Completer<void>? gate; // 응답을 직접 끝낼 때까지 기다리게 함
  int addCalls = 0;
  int checkCalls = 0;

  @override
  Future<FavoriteCheckDto> checkFavorite({required int movieId}) async {
    checkCalls++;
    await gate?.future;
    if (checkError != null) throw checkError!;
    return FavoriteCheckDto(movieId: movieId, isFavorite: serverFavorite);
  }

  @override
  Future<FavoriteResponseDto> addFavorite({required int movieId}) async {
    addCalls++;
    await gate?.future;
    if (addError != null) throw addError!;
    serverFavorite = true;
    return FavoriteResponseDto(
      favoriteId: 1,
      movieId: movieId,
      createdAt: DateTime(2026),
    );
  }

  @override
  Future<void> deleteFavorite({required int movieId}) async {
    await gate?.future;
    if (deleteError != null) throw deleteError!;
    serverFavorite = false;
  }
}

/// 세션이 시작된 SessionGuard와 그 계정의 ViewModel
(FavoriteDetailViewModel, SessionGuard) setUp(FakeFavoriteApi api) {
  final guard = SessionGuard()..startSession('a@b.c');
  return (
    FavoriteDetailViewModel(
      movieId: 550,
      favoriteApi: api,
      sessionGuard: guard,
      accountId: 'a@b.c',
    ),
    guard,
  );
}

/// AuthViewModel 대신 쓰는 간단한 인증 신호
class FakeAuth extends ChangeNotifier {
  int version = 0;
  String? email;
  void set(int v, String? e) {
    version = v;
    email = e;
    notifyListeners();
  }
}

void main() {
  group('SessionGuard / AuthSessionBridge', () {
    test('세션 시작·무효화와 isCurrent', () {
      final guard = SessionGuard();
      final g = guard.startSession('a@b.c');
      expect(guard.isCurrent(g, 'a@b.c'), isTrue);
      expect(guard.isCurrent(g, 'b@b.c'), isFalse);
      guard.invalidate();
      expect(guard.isCurrent(g, 'a@b.c'), isFalse);
      expect(guard.accountId, isNull);
    });

    test('email이 생기면 세션 시작, 같은 값이면 다시 시작하지 않음', () {
      final auth = FakeAuth();
      final bridge = AuthSessionBridge(
        authSignals: auth,
        sessionVersion: () => auth.version,
        verifiedEmail: () => auth.email,
      );
      expect(bridge.guard.accountId, isNull);

      auth.set(1, 'a@b.c'); // 로그인 + 내 정보 확인
      final g = bridge.guard.generation;
      expect(bridge.guard.accountId, 'a@b.c');

      auth.set(1, 'a@b.c'); // 닉네임 수정 등으로 알림만 옴
      expect(bridge.guard.generation, g);

      auth.set(2, 'a@b.c'); // 같은 이메일로 다시 로그인 → 새 세션
      expect(bridge.guard.generation, isNot(g));
      expect(bridge.guard.isCurrent(g, 'a@b.c'), isFalse);

      auth.set(3, null); // 로그아웃
      expect(bridge.guard.accountId, isNull);
      bridge.dispose();
    });
  });

  group('FavoriteDetailViewModel', () {
    test('load: 서버 여부를 반영하고 hasLoadedStatus', () async {
      final (vm, _) = setUp(FakeFavoriteApi(serverFavorite: true));
      await vm.load();
      expect(vm.isFavorite, isTrue);
      expect(vm.hasLoadedStatus, isTrue);
      expect(vm.isLoading, isFalse);
    });

    test('load 실패면 오류 문구, 상태 미확인(토글 불가)', () async {
      final api = FakeFavoriteApi()..checkError = apiError(500, 'COMMON500');
      final (vm, _) = setUp(api);
      await vm.load();
      expect(vm.errorMessage, '즐겨찾기 여부를 확인하지 못했습니다.');
      expect(vm.hasLoadedStatus, isFalse);
      await vm.toggle();
      expect(api.addCalls, 0);
    });

    test('toggle: 서버 성공 뒤에만 북마크 변경, 저장 중 중복 탭 무시', () async {
      final api = FakeFavoriteApi();
      final (vm, _) = setUp(api);
      await vm.load();

      api.gate = Completer<void>();
      final first = vm.toggle();
      expect(vm.isSaving, isTrue);
      expect(vm.isFavorite, isFalse); // 아직 서버 응답 전 (optimistic 아님)
      await vm.toggle(); // 저장 중 다시 탭
      api.gate!.complete();
      await first;

      expect(api.addCalls, 1);
      expect(vm.isFavorite, isTrue);
      expect(vm.isSaving, isFalse);
    });

    test('409 FAVORITE409_1이면 POST 반복 없이 현재 여부로 맞춤', () async {
      final api = FakeFavoriteApi();
      final (vm, _) = setUp(api);
      await vm.load(); // false로 보이는 상태
      api
        ..serverFavorite =
            true // 다른 기기에서 이미 등록
        ..addError = apiError(409, 'FAVORITE409_1');
      await vm.toggle();
      expect(api.addCalls, 1);
      expect(vm.isFavorite, isTrue);
      expect(vm.errorMessage, isNull);
    });

    test('404 FAVORITE404_1이면 현재 여부를 다시 확인', () async {
      final api = FakeFavoriteApi(serverFavorite: true);
      final (vm, _) = setUp(api);
      await vm.load();
      api
        ..serverFavorite =
            false // 이미 해제됨
        ..deleteError = apiError(404, 'FAVORITE404_1');
      await vm.toggle();
      expect(vm.isFavorite, isFalse);
      expect(vm.errorMessage, isNull);
    });

    test('네트워크 실패·MEMBER404_1이면 실패 안내 + 이전 상태 유지', () async {
      final api = FakeFavoriteApi();
      final (vm, _) = setUp(api);
      await vm.load();

      api.addError = DioException(
        requestOptions: RequestOptions(path: '/v8/favorites'),
        type: DioExceptionType.connectionError,
      );
      await vm.toggle();
      expect(vm.isFavorite, isFalse);
      expect(vm.errorMessage, '즐겨찾기 등록에 실패했습니다.');

      api.addError = apiError(404, 'MEMBER404_1'); // 즐겨찾기 없음 404와 구분
      final checksBefore = api.checkCalls;
      await vm.toggle();
      expect(api.checkCalls, checksBefore); // 여부 재조회 안 함
      expect(vm.errorMessage, '즐겨찾기 등록에 실패했습니다.');
    });

    test('응답 전에 세션이 바뀌면(로그아웃·계정 전환) 결과를 반영하지 않음', () async {
      final api = FakeFavoriteApi();
      final (vm, guard) = setUp(api);
      await vm.load();

      api.gate = Completer<void>();
      final pending = vm.toggle();
      guard.invalidate(); // 로그아웃
      guard.startSession('other@b.c'); // 다른 계정
      api.gate!.complete();
      await pending;

      expect(vm.isFavorite, isFalse); // 이전 계정의 응답은 무시
    });

    test('dispose 뒤 도착한 응답은 알림 없이 무시', () async {
      final api = FakeFavoriteApi(serverFavorite: true)..gate = Completer();
      final (vm, _) = setUp(api);
      final pending = vm.load();
      vm.dispose();
      api.gate!.complete();
      await pending; // 예외 없이 끝나야 함
      expect(vm.isDisposed, isTrue);
    });
  });
}
