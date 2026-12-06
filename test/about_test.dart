import 'dart:async';

import 'package:flutter_application_1/data/services/app_info_service.dart';
import 'package:flutter_application_1/screens/about_screen.dart';
import 'package:flutter_application_1/view_models/about_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FakeAppInfo extends AppInfoService {
  FakeAppInfo({this.label, this.error, this.gate});
  final String? label;
  final Object? error;
  final Completer<void>? gate;

  @override
  Future<String> getVersionLabel() async {
    await gate?.future;
    if (error != null) throw error!;
    return label!;
  }
}

void main() {
  group('AboutViewModel', () {
    test('처음엔 확인 중, 읽으면 "버전 (빌드)" 문구', () async {
      final vm = AboutViewModel(FakeAppInfo(label: '1.0.0 (1)'));
      expect(vm.versionLabel, '확인 중...');
      await vm.load();
      expect(vm.versionLabel, '1.0.0 (1)');
    });

    test('읽기 실패면 문구만 "확인할 수 없음"', () async {
      final vm = AboutViewModel(FakeAppInfo(error: Exception('x')));
      await vm.load();
      expect(vm.versionLabel, '확인할 수 없음');
    });

    test('읽는 중 dispose되면 알림 없이 끝남 (예외 없음)', () async {
      final gate = Completer<void>();
      final vm = AboutViewModel(FakeAppInfo(label: '1.0.0 (1)', gate: gate));
      final pending = vm.load();
      vm.dispose();
      gate.complete();
      await pending; // dispose 뒤 notifyListeners를 부르면 여기서 예외
    });
  });

  testWidgets('앱 정보 화면: 버전·TMDB 고지·라이선스·출처 안내 표시', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) =>
              AboutViewModel(FakeAppInfo(label: '1.0.0 (1)'))..load(),
          child: const AboutScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('앱 정보'), findsOneWidget);
    expect(find.text('버전 1.0.0 (1)'), findsOneWidget);
    expect(
      find.text(
        'This product uses the TMDB API but is not endorsed or certified by TMDB.',
      ),
      findsOneWidget,
    );
    expect(find.text('오픈소스 라이선스'), findsOneWidget);
    expect(find.text('영화 데이터·이미지 출처를 확인합니다.'), findsOneWidget);
    expect(find.text('https://www.themoviedb.org'), findsNothing); // 시안에 없음

    // 「Manrope · Material Symbols」를 누르면 라이선스 목록
    await tester.tap(find.text('Manrope · Material Symbols'));
    await tester.pumpAndSettle();
    expect(find.byType(LicensePage), findsOneWidget);
  });
}
