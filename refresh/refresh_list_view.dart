import 'dart:io';

import 'package:b2b2c_shop_flutter/config/app_theme.dart';
import 'package:b2b2c_shop_flutter/utils/widget/error_dispaly_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:b2b2c_shop_flutter/utils/widget/empty_widget.dart';

typedef RefreshCallback = Future<void> Function();
typedef LoadMoreCallback = Future<void> Function();
typedef OnScrollCallback = void Function(double offset);

class RefreshListView extends StatefulWidget {
  final Widget child;
  final Widget? skeleton; // 骨架屏
  final RefreshCallback? onRefresh;
  final LoadMoreCallback? onLoadMore;
  final bool hasMore;
  final bool isFirstLoading;
  // final bool isError;
  final String? errorText;
  final VoidCallback? onRetry;
  final String? emptyText;
  final Widget? emptyWidget;
  final Widget? customLoadingWidget;
  final Widget? customErrorWidget;
  final bool? isEmpty;
  final Color? color;
  final Color? waterDropColor;
  final ScrollController? scrollController;
  final OnScrollCallback? onScroll;
  final Color? textColor;
  const RefreshListView({
    super.key,
    required this.child,
    this.onRefresh,
    this.onLoadMore,
    this.hasMore = false,
    this.isFirstLoading = false,
    // this.isError = false,
    this.errorText,
    this.onRetry,
    this.emptyText,
    this.emptyWidget,
    this.customLoadingWidget,
    this.customErrorWidget,
    this.isEmpty = false,
    this.color,
    this.waterDropColor,
    this.scrollController,
    this.onScroll,
    this.textColor,
    this.skeleton,
  });

  @override
  State<RefreshListView> createState() => _RefreshListViewState();
}

class _RefreshListViewState extends State<RefreshListView> {
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  late ScrollController _scrollController;
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    _scrollController = widget.scrollController ?? ScrollController();
    if (widget.onScroll != null) {
      _scrollController.addListener(() {
        widget.onScroll!(_scrollController.offset);
      });
    }
  }

  @override
  void dispose() {
    _refreshController.dispose();
    if (widget.scrollController == null) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // final l10n = AppLocalizations.of(context)!;

    // 首次加载显示loading
    if (widget.isFirstLoading) {
      if (widget.skeleton != null) {
        return widget.skeleton!;
      }
      return Center(child: widget.customLoadingWidget ?? const CircularProgressIndicator());
    }

    // 显示错误
    if (widget.errorText != null && widget.errorText!.isNotEmpty) {
      return widget.customErrorWidget ?? ErrorDispalyWidget(errorMessage: widget.errorText ?? '', onRetry: widget.onRetry);
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: _isRefreshing 
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [
                widget.color ?? theme.cbgcolor ?? Colors.white,
                (widget.color ?? theme.cbgcolor ?? Colors.white).withOpacity(0.95),
              ],
            )
          : null,
        color: _isRefreshing ? null : (widget.color ?? theme.cbgcolor),
      ),
      child: SmartRefresher(
        controller: _refreshController,
        scrollController: _scrollController,
        enablePullDown: widget.onRefresh != null,
        enablePullUp: widget.onLoadMore != null && widget.hasMore,
        physics: Platform.isIOS ? const ClampingScrollPhysics() : null,
        header: WaterDropHeader(
          waterDropColor: widget.waterDropColor ?? Colors.grey,
          complete: Text('刷新完成', style: TextStyle(color: widget.textColor ?? theme.textTheme.bodySmall?.color, fontSize: 12.sp)),
        ),
        footer: CustomFooter(
          builder: (BuildContext context, LoadStatus? mode) {
            Widget body;
            if (mode == LoadStatus.idle) {
              body = Text('上拉加载', style: TextStyle(color: widget.textColor ?? theme.textTheme.bodySmall?.color, fontSize: 12.sp));
            } else if (mode == LoadStatus.loading) {
              body = const CircularProgressIndicator(strokeWidth: 2.0);
            } else if (mode == LoadStatus.failed) {
              body = Text('加载失败，点击重试', style: TextStyle(color: widget.textColor ?? theme.textTheme.bodySmall?.color, fontSize: 12.sp));
            } else if (mode == LoadStatus.canLoading) {
              body = Text('释放加载', style: TextStyle(color: widget.textColor ?? theme.textTheme.bodySmall?.color, fontSize: 12.sp));
            } else {
              body = Text('没有更多数据', style: TextStyle(color: widget.textColor ?? theme.textTheme.bodySmall?.color, fontSize: 12.sp));
            }
            return SizedBox(height: 55.0, child: Center(child: body));
          },
        ),
        onRefresh:
            widget.onRefresh == null
                ? null
                : () async {
                  setState(() {
                    _isRefreshing = true;
                  });
                  try {
                    await widget.onRefresh!();
                    if (mounted) {
                      _refreshController.refreshCompleted();
                      if (!widget.hasMore) {
                        _refreshController.loadNoData();
                      } else {
                        _refreshController.resetNoData();
                      }
                    }
                  } catch (e) {
                    if (mounted) {
                      _refreshController.refreshFailed();
                    }
                  } finally {
                    if (mounted) {
                      setState(() {
                        _isRefreshing = false;
                      });
                    }
                  }
                },
        onLoading:
            widget.onLoadMore == null
                ? null
                : () async {
                  try {
                    await widget.onLoadMore!();
                    if (mounted) {
                      if (!widget.hasMore) {
                        _refreshController.loadNoData();
                      } else {
                        _refreshController.loadComplete();
                      }
                    }
                  } catch (e) {
                    if (mounted) {
                      _refreshController.loadFailed();
                    }
                  }
                },
        child: widget.isEmpty == true ? (widget.emptyWidget ?? EmptyWidget(emptyText: widget.emptyText ?? '空空如也...')) : widget.child,
      ),
    );
  }
}
