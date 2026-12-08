import 'package:flutter/material.dart';

import 'async_view.dart';
import 'skeleton.dart';

/// One page of results and how many exist in all. [extra] carries anything else
/// the server worked out for the whole result (a total amount, for example).
class PagedResult<T> {
  const PagedResult({required this.items, required this.total, this.extra});

  final List<T> items;
  final int total;
  final Object? extra;
}

typedef PageFetcher<T> = Future<PagedResult<T>> Function(int offset, int limit);

/// Lets the screen around a [PagedList] reload it or change one loaded item.
class PagedListController<T> {
  _PagedListState<T>? _state;

  /// Loads again from the first page.
  Future<void> reload() async => _state?._load();

  /// Replaces every loaded item for which [test] is true with [change]'s result.
  void update(bool Function(T item) test, T Function(T item) change) =>
      _state?._update(test, change);
}

/// A scrolling list that loads a page at a time ("Load more"), with loading,
/// error (with Retry), empty and pull-to-refresh states. It reloads from the
/// top when [resetKey] changes (a new filter or search).
class PagedList<T> extends StatefulWidget {
  const PagedList({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.emptyMessage,
    this.emptyIcon = Icons.inbox_outlined,
    this.resetKey,
    this.controller,
    this.headerBuilder,
    this.pageSize = 25,
    this.loadMoreKey = const ValueKey('load-more'),
  });

  final PageFetcher<T> fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final String emptyMessage;
  final IconData emptyIcon;
  final Object? resetKey;
  final PagedListController<T>? controller;

  /// Drawn above the first item (a count, a total); gets the result's total
  /// and [PagedResult.extra].
  final Widget Function(BuildContext context, int total, Object? extra)?
      headerBuilder;
  final int pageSize;
  final Key loadMoreKey;

  @override
  State<PagedList<T>> createState() => _PagedListState<T>();
}

class _PagedListState<T> extends State<PagedList<T>> {
  final List<T> _items = [];
  int _total = 0;
  Object? _extra;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  /// Ignores the answer of a request that a newer one has replaced.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _load();
  }

  @override
  void didUpdateWidget(PagedList<T> old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    if (old.resetKey != widget.resetKey) _load();
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    final generation = ++_generation;
    setState(() {
      _error = null;
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _items.clear();
      }
    });
    try {
      final page = await widget.fetch(
        more ? _items.length : 0,
        widget.pageSize,
      );
      if (!mounted || generation != _generation) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        _extra = page.extra;
        _loading = false;
        _loadingMore = false;
      });
    } catch (error) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = error;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _update(bool Function(T item) test, T Function(T item) change) {
    setState(() {
      for (var i = 0; i < _items.length; i++) {
        if (test(_items[i])) _items[i] = change(_items[i]);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const ListSkeleton();
    if (_error != null && _items.isEmpty) {
      return ErrorView(message: errorMessage(_error!), onRetry: _load);
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _load,
        child: LayoutBuilder(
          builder: (context, constraints) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              SizedBox(
                height: constraints.maxHeight,
                child: EmptyView(
                  icon: widget.emptyIcon,
                  message: widget.emptyMessage,
                ),
              ),
            ],
          ),
        ),
      );
    }
    final canLoadMore = _items.length < _total;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (widget.headerBuilder != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: widget.headerBuilder!(context, _total, _extra),
            ),
          for (final item in _items) widget.itemBuilder(context, item),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                errorMessage(_error!),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          if (canLoadMore)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(
                key: widget.loadMoreKey,
                onPressed: _loadingMore ? null : () => _load(more: true),
                child: Text(_loadingMore ? 'Loading...' : 'Load more'),
              ),
            ),
        ],
      ),
    );
  }
}
