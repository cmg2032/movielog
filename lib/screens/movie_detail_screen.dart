import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/network/api_error.dart';
import '../models/movie.dart';
import '../view_models/favorite_detail_view_model.dart';
import '../view_models/movie_detail_view_model.dart';
import '../widgets/common_app_bar.dart';
import '../widgets/favorite_button.dart';
import '../widgets/movie_detail.dart';
import '../widgets/rating_dialog.dart';

class MovieDetailScreen extends StatefulWidget {
  const MovieDetailScreen({super.key});

  @override
  State<MovieDetailScreen> createState() => _MovieDetailScreenState();
}

class _MovieDetailScreenState extends State<MovieDetailScreen> {
  int? myScore; // 이 화면에서 저장에 성공한 내 평점

  @override
  void initState() {
    super.initState();
    // 화면이 처음 만들어질 때 서버의 즐겨찾기 여부를 한 번 조회합니다 (build에서는 조회하지 않음)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<FavoriteDetailViewModel>().load();
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  /// "평점 남기기"
  /// - 아직 즐겨찾기하지 않은 영화: "즐겨찾기에도 추가" 체크박스를 보여 주고 POST /v8/movie-records로 한 번에 저장
  /// - 이미 즐겨찾기한 영화: 체크박스 없이 POST /v8/ratings로 평점만 저장
  /// - COMMON400·네트워크 실패: Dialog를 연 채 입력 유지, Dialog 안에 이유 표시
  /// - RATING409_1·FAVORITE409_1·MEMBER404_1: Dialog를 닫고 Snackbar로 안내
  Future<void> _openRatingDialog() async {
    final favoriteVm = context.read<FavoriteDetailViewModel>();
    final alreadyFavorite = favoriteVm.hasLoadedStatus && favoriteVm.isFavorite;
    int? savedScore;
    String? closeErrorCode; // Dialog를 닫고 Snackbar로 안내할 오류

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false, // 저장 중 바깥 탭으로 닫히는 것도 막습니다.
      builder: (_) => RatingDialog(
        showAddToFavorite: favoriteVm.hasLoadedStatus && !favoriteVm.isFavorite,
        onSubmit: (score, comment, addToFavorites) async {
          final viewModel = context.read<MovieDetailViewModel>();
          try {
            if (alreadyFavorite) {
              await viewModel.createRating(score: score, comment: comment);
            } else {
              await viewModel.saveMovieRecord(
                score: score,
                comment: comment,
                addToFavorites: addToFavorites,
              );
            }
            savedScore = score; // 상세 화면의 내 별점 표시용
          } on DioException catch (error) {
            final code = apiErrorCode(error);
            if (_closeDialogCodes.contains(code)) {
              closeErrorCode = code; // Dialog를 닫고(true 반환) 아래에서 안내
              return;
            }
            rethrow; // COMMON400·네트워크 등: Dialog 안에 이유 표시, 입력 유지
          }
        },
      ),
    );

    if (!mounted || saved != true) return;
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();

    if (closeErrorCode != null) {
      if (closeErrorCode == 'FAVORITE409_1') favoriteVm.load(); // 북마크를 서버 값으로
      messenger.showSnackBar(
        SnackBar(
          content: Text(_closeDialogMessage(closeErrorCode!)),
          action: closeErrorCode == 'RATING409_1'
              ? SnackBarAction(
                  label: '내 평점 보기',
                  onPressed: () => context.push('/my/ratings'),
                )
              : null,
        ),
      );
      return;
    }

    setState(() => myScore = savedScore); // 상세 화면의 내 별점 표시용
    favoriteVm.load(); // 함께 즐겨찾기했을 수 있으므로 북마크를 서버 값으로 다시 맞춤
    messenger.showSnackBar(const SnackBar(content: Text('평점을 저장했습니다.')));
  }

  static const _closeDialogCodes = {
    'RATING409_1',
    'FAVORITE409_1',
    'MEMBER404_1',
  };

  static String _closeDialogMessage(String code) => switch (code) {
    'RATING409_1' => '이미 이 영화에 평점을 남기셨습니다. 기존 기록을 확인해 주세요.',
    'FAVORITE409_1' => '이미 즐겨찾기한 영화라 저장하지 않았습니다. 북마크 상태를 다시 확인했습니다.',
    _ => '회원 정보를 찾을 수 없어 저장하지 못했습니다.',
  };

  void _goBack() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/movies');
    }
  }

  @override
  Widget build(BuildContext context) {
    // 화면 위젯은 앱 모델(Movie)을 쓰므로 뷰모델의 TMDB 영화를 변환
    final movie = Movie.fromTmdb(context.read<MovieDetailViewModel>().movie);

    return Scaffold(
      appBar: CommonAppBar(
        title: 'Cinema Archive',
        centerTitle: true,
        onBack: _goBack,
        actions: [
          IconButton(
            tooltip: '공유',
            icon: const Icon(Icons.share),
            onPressed: () => _showMessage('공유 기능은 준비 중이에요.'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MovieDetailPoster(movie: movie),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              child: MovieInfo(
                movie: movie,
                myRating: myScore?.toDouble(),
                // 제목·정보 텍스트 오른쪽: 서버 즐겨찾기 여부를 반영하는 북마크
                trailing: const FavoriteButton(),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: MovieActionBar(
        hasRating: myScore != null,
        onRate: _openRatingDialog,
      ),
    );
  }
}
