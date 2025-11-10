import 'package:get/get.dart';

mixin RefreshMixin<D> on GetxController {
  final RxList<D> items = <D>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool hasMore = true.obs;
  final RxInt currentPage = 1.obs;
  final RxInt pageSize = 20.obs;
  final RxString error = ''.obs;
  final RxBool isFirstLoading = true.obs;

  /// 子类需实现：请求数据的方法
  Future<List<D>> fetchPageData({required int page, required int pageSize});

  Future<void> fetchData({bool isRefresh = false}) async {
    if (isLoading.value) return;

    isLoading.value = true;
    if (isRefresh) {
      error.value = '';
    }

    try {
      if (isRefresh) {
        currentPage.value = 1;
        hasMore.value = true;
      }

      final newItems = await fetchPageData(page: currentPage.value, pageSize: pageSize.value);

      if (isRefresh) {
        items.clear();
      }

      items.addAll(newItems);

      if (newItems.isEmpty || newItems.length < pageSize.value) {
        hasMore.value = false;
      } else {
        currentPage.value++;
      }
      update();
    } catch (e) {
      error.value = e.toString();
    } finally {
      isLoading.value = false;
      isFirstLoading.value = false;
    }
  }

  Future<void> onRefresh() async {
    await fetchData(isRefresh: true);
  }

  Future<void> onLoadMore() async {
    if (!hasMore.value || isLoading.value) return;
    await fetchData();
  }

  void resetList() {
    currentPage.value = 1;
    hasMore.value = true;
    error.value = '';
    onRefresh();
  }

  void resetListData() {
    items.clear();
    isFirstLoading.value = true;
    refresh();
  }

  /// 获取当前数据列表
  List<D> get dataList => items.toList();

  /// 检查是否为空
  bool get isEmpty => items.isEmpty && !isDataLoading && !isFirstLoading.value;

  /// 检查是否正在加载
  bool get isDataLoading => isLoading.value;

  /// 检查是否有更多数据
  bool get hasMoreData => hasMore.value;

  /// 获取错误信息
  String get errorMessage => error.value;

  /// 检查是否有错误
  bool get hasError => error.value.isNotEmpty;
}
