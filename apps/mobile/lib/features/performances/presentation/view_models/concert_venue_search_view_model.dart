import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/concert_venue.dart';

enum VenueSearchStatus { idle, waiting, loading, ready, failure }

class ConcertVenueSearchViewModel extends ChangeNotifier {
  ConcertVenueSearchViewModel(this._search);

  final VenueSearch _search;
  Timer? _debounce;
  var _generation = 0;
  var _nextPage = 1;
  var query = '';
  var status = VenueSearchStatus.idle;
  var items = <ConcertVenue>[];
  var totalCount = 0;
  var hasNext = false;

  void changeQuery(String input) {
    final keyword = input.trim();
    if (keyword == query) return;
    _generation++;
    _debounce?.cancel();
    query = keyword;
    _nextPage = 1;
    items = [];
    totalCount = 0;
    hasNext = false;
    status = keyword.isEmpty
        ? VenueSearchStatus.idle
        : VenueSearchStatus.waiting;
    notifyListeners();
    if (keyword.isNotEmpty) {
      _debounce = Timer(const Duration(milliseconds: 350), load);
    }
  }

  void submit(String input) {
    changeQuery(input);
    if (status == VenueSearchStatus.waiting) load();
  }

  Future<void> load() async {
    if (query.isEmpty || status == VenueSearchStatus.loading) return;
    if (status == VenueSearchStatus.ready && !hasNext) return;
    _debounce?.cancel();
    final generation = _generation;
    status = VenueSearchStatus.loading;
    notifyListeners();
    try {
      final result = await _search(query, _nextPage);
      if (_generation != generation) return;
      items = [...items, ...result.items];
      totalCount = result.totalCount;
      hasNext = result.hasNext;
      _nextPage++;
      status = VenueSearchStatus.ready;
    } catch (_) {
      if (_generation != generation) return;
      status = VenueSearchStatus.failure;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _debounce?.cancel();
    super.dispose();
  }
}
