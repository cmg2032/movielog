import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'movielog_button.dart';

/// 목록 맨 아래: 더 보기 / 추가 로딩 / 같은 page 다시 시도 / 끝
/// - [autoLoad]가 true면(무한 스크롤) 더 보기 버튼 대신 로딩 인디케이터만 보여 줌
class MoviePageFooter extends StatelessWidget {
  const MoviePageFooter({
    super.key,
    required this.hasMore,
    required this.isLoadingMore,
    required this.loadMoreFailed,
    required this.onLoadMore,
    this.moreLabel = '더 보기',
    this.endText = '모든 영화를 확인했습니다.',
    this.autoLoad = false,
  });

  final bool hasMore;
  final bool isLoadingMore;
  final bool loadMoreFailed;
  final VoidCallback onLoadMore;
  final String moreLabel;
  final String endText;
  final bool autoLoad;

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (loadMoreFailed) {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '추가 영화 조회에 실패했습니다.',
            style: TextStyle(fontSize: 13, color: AppColors.gray),
          ),
          const SizedBox(height: 12),
          MovieLogButton(
            label: '다음 페이지 다시 시도',
            width: double.infinity,
            onPressed: onLoadMore,
          ),
        ],
      );
    } else if (autoLoad && isLoadingMore) {
      child = const Center(
        child: SizedBox.square(
          dimension: 28,
          child: CircularProgressIndicator(color: AppColors.violet),
        ),
      );
    } else if (hasMore || isLoadingMore) {
      child = autoLoad
          ? const SizedBox(height: 28)
          : MovieLogButton(
              label: moreLabel,
              width: double.infinity,
              isLoading: isLoadingMore, // 추가 로딩 중: 회색 + 인디케이터
              onPressed: onLoadMore,
            );
    } else {
      child = Center(
        child: Text(
          endText,
          style: const TextStyle(fontSize: 13, color: AppColors.gray),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: child,
    );
  }
}
