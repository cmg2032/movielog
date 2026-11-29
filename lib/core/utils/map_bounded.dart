/// items마다 [task]를 실행하되 동시에 최대 [limit]개만 진행하고, 결과는 입력과 같은 순서로 돌려줍니다.
/// - 즐겨찾기가 100개여도 TMDB 요청이 한꺼번에 몰리지 않게 합니다.
/// - task 하나가 실패하면 전체가 실패하므로, 카드별 실패는 task 안에서 결과 값으로 바꿔서 넘깁니다.
Future<List<R>> mapBounded<T, R>(
  List<T> items,
  Future<R> Function(T item) task, {
  int limit = 5,
}) async {
  assert(limit > 0);
  final results = List<R?>.filled(items.length, null);
  var next = 0;

  // limit개의 작업자가 다음 순서의 item을 하나씩 가져가 처리
  Future<void> worker() async {
    while (next < items.length) {
      final index = next++;
      results[index] = await task(items[index]);
    }
  }

  final workers = items.length < limit ? items.length : limit;
  await Future.wait([for (var i = 0; i < workers; i++) worker()]);
  return results.cast<R>();
}
