import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../theme/app_colors.dart';
import '../view_models/load_phase.dart';
import '../view_models/paged_movies_view_model.dart';
import '../widgets/movie_list_tile.dart';
import '../widgets/movie_page_footer.dart';
import '../widgets/movielog_button.dart';

/// 영화 검색 (/search): 하단 탭 없이 전체 화면, 가운데 제목 + 왼쪽 뒤로가기
/// - 검색어를 제출하거나(키보드 검색·[검색] 버튼) 입력을 500ms 멈추면 요청 (Challenge A: debounce)
/// - 빈 검색어는 서버에 보내지 않음
/// - 검색어가 바뀌면 이전 결과를 비우고 첫 page부터 (느린 이전 응답은 generation으로 무시)
class MovieSearchScreen extends StatefulWidget {
  const MovieSearchScreen({super.key});

  @override
  State<MovieSearchScreen> createState() => _MovieSearchScreenState();
}

class _MovieSearchScreenState extends State<MovieSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel(); // 대기 중인 검색 취소
    _controller.dispose();
    super.dispose();
  }

  /// 입력할 때마다 이전 타이머를 취소하고, 입력이 500ms 멈추면 마지막 값으로 한 번만 검색
  void _onChanged(String value) {
    setState(() {}); // [검색] 버튼 표시 갱신
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      _search(value);
    });
  }

  /// 제출(키보드 검색·[검색] 버튼): 기다리지 않고 바로 검색
  void _submit() {
    _debounce?.cancel();
    FocusScope.of(context).unfocus();
    _search(_controller.text);
  }

  void _search(String raw) {
    final query = raw.trim();
    if (query.isEmpty) return; // 빈 검색어는 보내지 않음
    final vm = context.read<PagedMoviesViewModel>();
    // 같은 검색어가 이미 결과로 나와 있으면 다시 요청하지 않음 (debounce 뒤 제출 등)
    if (query == vm.condition.query && vm.phase != LoadPhase.error) return;
    vm.search(query);
  }

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/movies');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leading: IconButton(
          tooltip: '뒤로',
          icon: const Icon(Icons.arrow_back),
          onPressed: _goBack,
        ),
        title: const Text(
          '영화 검색',
          style: TextStyle(
            color: AppColors.violet,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                hintText: '영화 제목을 입력하세요',
                hintStyle: const TextStyle(color: AppColors.gray),
                filled: true,
                fillColor: AppColors.white,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                suffixIcon: hasText
                    ? TextButton(
                        onPressed: _submit,
                        child: const Text(
                          '검색',
                          style: TextStyle(
                            color: AppColors.violet,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      )
                    : null,
                enabledBorder: _border(AppColors.outline),
                focusedBorder: _border(AppColors.violet),
              ),
            ),
          ),
          const Expanded(child: _SearchResults()),
        ],
      ),
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color),
  );
}

class _SearchResults extends StatelessWidget {
  const _SearchResults();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PagedMoviesViewModel>();
    switch (vm.phase) {
      case LoadPhase.idle:
        return const SizedBox.shrink(); // 아직 검색 전
      case LoadPhase.loading:
        return const Center(
          child: CircularProgressIndicator(color: AppColors.violet),
        );
      case LoadPhase.empty:
        return const _CenterMessage(text: '검색 결과가 없습니다.');
      case LoadPhase.error:
        return _CenterMessage(
          text: vm.errorMessage ?? '검색 결과를 불러오지 못했습니다.',
          action: MovieLogButton(
            label: '다시 시도',
            width: 218,
            onPressed: vm.refresh,
          ),
        );
      case LoadPhase.ready:
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          itemCount: vm.movies.length + 1,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            if (index == vm.movies.length) {
              return MoviePageFooter(
                moreLabel: '검색 결과 더 보기',
                endText: '모든 검색 결과를 확인했습니다.',
                hasMore: vm.hasMore,
                isLoadingMore: vm.isLoadingMore,
                loadMoreFailed: vm.loadMoreFailed,
                onLoadMore: vm.loadNextPage,
              );
            }
            final movie = vm.movies[index];
            return MovieListTile(
              title: movie.title,
              subtitle: movieSubtitle(
                releaseDate: movie.releaseDate,
                voteAverage: movie.voteAverage,
              ),
              posterPath: movie.posterPath,
              // 결과 카드를 누르면 영화 상세로 (TMDB id 그대로)
              onTap: () => context.push('/movies/${movie.id}', extra: movie),
            );
          },
        );
    }
  }
}

class _CenterMessage extends StatelessWidget {
  const _CenterMessage({required this.text, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.gray,
              ),
            ),
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}
