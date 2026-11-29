import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'tmdb_poster_image.dart';

/// 가로형 영화 카드 (검색 결과·내 즐겨찾기)
/// - 포스터가 없거나 영화 정보를 못 가져오면 placeholder
/// - [accent]: 보라색 강조 문구 (예: 즐겨찾기한 영화)
/// - [onRetry]: 영화 정보 조회에 실패한 카드만 "정보 다시 불러오기"
class MovieListTile extends StatelessWidget {
  const MovieListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.posterPath,
    this.accent,
    this.onTap,
    this.onRetry,
    this.isRetrying = false,
  });

  final String title;
  final String? subtitle;
  final String? posterPath;
  final String? accent;
  final VoidCallback? onTap;
  final VoidCallback? onRetry;
  final bool isRetrying;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: posterPath == null || posterPath!.isEmpty
                    ? Container(
                        width: 78,
                        height: 116,
                        color: AppColors.lightViolet.withValues(alpha: 0.6),
                      )
                    : TmdbPosterImage(
                        posterPath: posterPath,
                        width: 78,
                        height: 116,
                      ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 6),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: AppColors.black,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        subtitle!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.gray,
                        ),
                      ),
                    ],
                    if (accent != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        accent!,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.violet,
                        ),
                      ),
                    ],
                    if (onRetry != null) ...[
                      const SizedBox(height: 6),
                      isRetrying
                          ? const SizedBox.square(
                              dimension: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.violet,
                              ),
                            )
                          : GestureDetector(
                              onTap: onRetry,
                              child: const Text(
                                '정보 다시 불러오기',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.violet,
                                ),
                              ),
                            ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 영화 부가 정보 한 줄: "2024 · ★ 7.8"
String movieSubtitle({String? releaseDate, double? voteAverage}) {
  final year = (releaseDate != null && releaseDate.length >= 4)
      ? releaseDate.substring(0, 4)
      : null;
  return [
    ?year,
    if (voteAverage != null && voteAverage > 0)
      '★ ${voteAverage.toStringAsFixed(1)}',
  ].join(' · ');
}
