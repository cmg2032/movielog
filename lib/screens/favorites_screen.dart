import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/models/favorite_list_item.dart';
import '../theme/app_colors.dart';
import '../view_models/favorites_view_model.dart';
import '../view_models/load_phase.dart';
import '../widgets/movie_list_tile.dart';
import '../widgets/movielog_button.dart';

/// 내 즐겨찾기 (/my/favorites): 하단 탭 없이 전체 화면, 가운데 제목 + 왼쪽 뒤로가기
class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  @override
  void initState() {
    super.initState();
    // build()에서는 조회하지 않고, 첫 프레임 뒤 한 번 불러옴
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoritesViewModel>().load();
    });
  }

  /// 상세에서 북마크를 해제하고 돌아올 수 있으므로 돌아오면 목록을 조용히 갱신
  Future<void> _openDetail(FavoriteListItem item) async {
    final vm = context.read<FavoritesViewModel>();
    await context.push('/movies/${item.movieId}', extra: item.movie);
    if (mounted) vm.load(silent: true);
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/my');
    }
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<FavoritesViewModel>();
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          tooltip: '뒤로',
          icon: const Icon(Icons.arrow_back),
          onPressed: _goBack,
        ),
        title: const Text(
          '내 즐겨찾기',
          style: TextStyle(
            color: AppColors.violet,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: switch (vm.phase) {
        LoadPhase.idle || LoadPhase.loading => const Center(
          child: CircularProgressIndicator(color: AppColors.violet),
        ),
        LoadPhase.error => _Message(
          title: vm.errorMessage ?? '즐겨찾기를 불러오지 못했습니다.',
          action: MovieLogButton(
            label: '다시 시도',
            width: 218,
            onPressed: vm.load,
          ),
        ),
        LoadPhase.empty => const _Message(
          icon: Icons.bookmark_border,
          title: '아직 즐겨찾기한 영화가 없습니다.',
          caption: '영화 상세에서 북마크를 눌러보세요.',
        ),
        LoadPhase.ready => RefreshIndicator(
          color: AppColors.violet,
          onRefresh: () => vm.load(silent: true),
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
            itemCount: vm.items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, index) {
              final item = vm.items[index];
              final movie = item.movie;
              return MovieListTile(
                // 영화 정보를 못 가져오면 제목 대신 TMDB id로 표시
                title: movie?.title ?? '영화 #${item.movieId}',
                subtitle: movie == null
                    ? (item.movieFailed ? '영화 정보를 불러오지 못했습니다.' : null)
                    : movieSubtitle(
                        releaseDate: movie.releaseDate,
                        voteAverage: movie.voteAverage,
                      ),
                posterPath: movie?.posterPath,
                accent: '즐겨찾기한 영화',
                onTap: () => _openDetail(item),
                onRetry: item.movieFailed
                    ? () => vm.retryMovie(item.movieId)
                    : null,
                isRetrying: item.isRetrying,
              );
            },
          ),
        ),
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.title, this.icon, this.caption, this.action});
  final String title;
  final IconData? icon;
  final String? caption;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 40, color: AppColors.violet),
              const SizedBox(height: 20),
            ],
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.gray,
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 12),
              Text(
                caption!,
                style: const TextStyle(fontSize: 13, color: AppColors.gray),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}
