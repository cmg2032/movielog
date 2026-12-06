import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../view_models/about_view_model.dart';
import '../widgets/common_app_bar.dart';

/// 앱 정보 (/my/about): 하단 탭 없이 전체 화면, 가운데 제목 + 왼쪽 뒤로가기
/// - 버전은 직접 적지 않고 AppInfoService(package_info_plus)가 읽어 옴
/// - TMDB 출처 안내: TMDB가 MovieLog를 보증하는 것처럼 보이지 않게 고지 문구를 그대로 표시
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  static const routePath = '/my/about';

  /// 고지 문구 줄바꿈을 시안과 같게 (… TMDB API / but is not endorsed or certified / by TMDB.)
  static const _noticeMaxWidth = 224.0;

  @override
  Widget build(BuildContext context) {
    final versionLabel = context.watch<AboutViewModel>().versionLabel;

    return Scaffold(
      appBar: CommonAppBar(
        title: '앱 정보',
        centerTitle: true,
        titleStyle: AppTextStyles.titleLarge.copyWith(
          fontSize: 22,
          color: AppColors.violet,
          fontWeight: FontWeight.w700,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 32),
          Center(
            child: Image.asset('assets/logos/movielog_logo.png', width: 84),
          ),
          const SizedBox(height: 32),
          const Text(
            'MovieLog',
            textAlign: TextAlign.center,
            style: AppTextStyles.titleLarge,
          ),
          const SizedBox(height: 12),
          Text(
            '버전 $versionLabel',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 36),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.outline),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '영화 정보 · TMDB',
                  style: AppTextStyles.titleMedium.copyWith(
                    color: AppColors.violet,
                  ),
                ),
                const SizedBox(height: 12),
                // 공식 로고 그대로 사용 (색상·비율·방향을 바꾸지 않음: width만 지정)
                // MovieLog 로고(84)보다 크게 보이지 않도록 높이가 낮은 가로형 로고를 120 폭으로 표시
                Image.asset(
                  'assets/logos/tmdb_logo.png',
                  width: 120,
                  // 에셋이 아직 없을 때도 화면 전체가 깨지지 않게 로고 자리만 비움
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _noticeMaxWidth),
                  child: Text(
                    'This product uses the TMDB API but is not endorsed or certified by TMDB.',
                    style: AppTextStyles.bodySmall.copyWith(height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          const Text('오픈소스 라이선스', style: AppTextStyles.titleMedium),
          const SizedBox(height: 12),
          // 누르면 Flutter/패키지 라이선스 목록 (showLicensePage)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () =>
                showLicensePage(context: context, applicationName: 'MovieLog'),
            child: Text(
              'Manrope · Material Symbols',
              style: AppTextStyles.bodySmall.copyWith(height: 1.5),
            ),
          ),
          const SizedBox(height: 32),
          Text(
            '영화 데이터·이미지 출처를 확인합니다.',
            style: AppTextStyles.bodySmall.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}
