import 'package:flutter/foundation.dart';

import '../data/weight_repository.dart';
import '../models/weight_entry.dart';

class WeightProvider extends ChangeNotifier {
  WeightProvider(this._repo) {
    load();
  }

  final WeightRepository _repo;
  List<WeightEntry> _entries = [];

  List<WeightEntry> get entries => List.unmodifiable(_entries);
  WeightEntry? get latest => _entries.isEmpty ? null : _entries.first;

  Future<void> load() async {
    _entries = await _repo.all();
    notifyListeners();
  }

  Future<void> upsert(WeightEntry entry) async {
    await _repo.upsert(entry);
    await load();
  }

  Future<void> delete(int id) async {
    await _repo.delete(id);
    await load();
  }
}
