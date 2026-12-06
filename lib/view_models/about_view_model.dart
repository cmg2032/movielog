import 'package:flutter/foundation.dart';

import '../data/services/app_info_service.dart';

/// 앱 정보 화면(/my/about): 읽어 온 버전 문구를 화면에 전달
class AboutViewModel extends ChangeNotifier {
  AboutViewModel(this._service);

  final AppInfoService _service;

  String _versionLabel = '확인 중...';
  bool _disposed = false;

  String get versionLabel => _versionLabel;

  Future<void> load() async {
    try {
      _versionLabel = await _service.getVersionLabel();
    } catch (_) {
      // 읽기에 실패해도 화면 전체를 오류로 만들지 않고 문구만 바꿈
      _versionLabel = '확인할 수 없음';
    }
    // 읽는 동안 화면을 벗어났으면(dispose) 알리지 않음
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
