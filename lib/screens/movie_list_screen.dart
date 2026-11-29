import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../router/app_router.dart';
import '../theme/app_colors.dart';
import '../models/movie.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/genre_filter.dart';
import '../widgets/movie_card.dart';
import '../widgets/movie_list_states.dart';
import '../widgets/movie_page_footer.dart';

class MovieListScreen extends StatefulWidget {
  const MovieListScreen({super.key, this.genreIds});

  /// URL의 ?genres=28,35 를 파싱한 값 (없으면 null = 전체)
  final List<int>? genreIds;

  @override
  State<MovieListScreen> createState() => _MovieListScreenState();
}

class _MovieListScreenState extends State<MovieListScreen> {
  // 다음 page는 맨 아래 [더 보기] 버튼을 눌러서 불러옵니다 (자동 무한 스크롤 아님).
  // 목록이 다시 그려져도 스크롤 위치가 유지되도록 컨트롤러를 화면 상태에 둡니다.
  final _scrollController = ScrollController();

  // URL이 바뀌어 들어온 경우(뒤로가기, 직접 이동 등) ViewModel과 맞추기
  @override
  void didUpdateWidget(covariant MovieListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final vm = context.read<PagedMoviesViewModel>();
    if (!_sameIds(widget.genreIds, vm.condition.genreIds)) {
      // build 중에 상태를 바꾸면 안 되므로 프레임 끝난 뒤 적용
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) vm.applyGenres(widget.genreIds);
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // 필터 아이콘 → 드래그 가능한 장르 BottomSheet
  Future<void> _openGenreSheet() async {
    final vm = context.read<PagedMoviesViewModel>();

    final result = await showModalBottomSheet<List<int>>(
      context: context,
      isScrollControlled: true, // DraggableScrollableSheet가 커질 수 있게
      useSafeArea: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => GenreFilterSheet(
        genres: vm.genres,
        initialSelected: vm.condition.genreIds,
      ),
    );

    if (result == null || !mounted) return; // 바깥 눌러 닫음 = 변경 없음

    final ids = result.isEmpty ? null : result; // 선택 없음 = 전체
    vm.applyGenres(ids);
    context.go(AppRouter.moviesLocation(ids)); // URL에 반영
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: CommonAppBar(
        title: '영화',
        actions: [
          Consumer<PagedMoviesViewModel>(
            builder: (context, viewModel, child) {
              final count = viewModel.condition.genreIds?.length ?? 0;
              return IconButton(
                tooltip: '장르 필터',
                color: AppColors.violet,
                onPressed: viewModel.isBusy ? null : _openGenreSheet,
                icon: Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  backgroundColor: AppColors.violet,
                  child: const Icon(Icons.filter_list),
                ),
              );
            },
          ),
          // 검색 화면으로 이동 (하단 탭이 보이지 않는 전체 화면)
          IconButton(
            tooltip: '검색',
            color: AppColors.violet,
            onPressed: () => context.push('/search'),
            icon: const Icon(Icons.search),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Consumer<PagedMoviesViewModel>(
        builder: (context, viewModel, child) {
          return RefreshIndicator(
            color: AppColors.violet,
            onRefresh: viewModel.refresh,
            notificationPredicate: (notification) =>
                !viewModel.isBusy && notification.depth == 0,
            child: switch (viewModel.phase) {
              LoadPhase.idle || LoadPhase.loading => const MovieListLoading(),
              LoadPhase.error => _ScrollableFill(
                child: MovieListError(
                  message: viewModel.errorMessage,
                  onRetry: viewModel.refresh,
                ),
              ),
              LoadPhase.empty => const _ScrollableFill(child: MovieListEmpty()),
              LoadPhase.ready => _PagedMovieGrid(
                controller: _scrollController,
                viewModel: viewModel,
              ),
            },
          );
        },
      ),
    );
  }

  bool _sameIds(List<int>? a, List<int>? b) {
    final x = (a == null || a.isEmpty) ? null : a;
    final y = (b == null || b.isEmpty) ? null : b;
    if (x == null || y == null) return x == y;
    return x.length == y.length && x.toSet().containsAll(y);
  }
}

class _ScrollableFill extends StatelessWidget {
  const _ScrollableFill({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}

/// 영화 그리드 + 맨 아래 footer ([더 보기] / 추가 로딩 / [다음 페이지 다시 시도] / 끝)
class _PagedMovieGrid extends StatelessWidget {
  const _PagedMovieGrid({required this.controller, required this.viewModel});

  final ScrollController controller;
  final PagedMoviesViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final genreNames = {for (final g in viewModel.genres) g.id: g.name};
    final movies = viewModel.movies;
    return CustomScrollView(
      controller: controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverGrid.builder(
            itemCount: movies.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 16,
              childAspectRatio: 0.56,
            ),
            itemBuilder: (context, index) => MovieCard(
              movie: Movie.fromTmdb(movies[index], genreNames: genreNames),
              tmdbMovie: movies[index],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: MoviePageFooter(
            hasMore: viewModel.hasMore,
            isLoadingMore: viewModel.isLoadingMore,
            loadMoreFailed: viewModel.loadMoreFailed,
            onLoadMore: viewModel.loadNextPage,
          ),
        ),
      ],
    );
  }
}
