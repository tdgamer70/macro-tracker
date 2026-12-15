import 'package:flutter/foundation.dart';

import '../data/goals_repository.dart';
import '../models/goals.dart';

class GoalsProvider extends ChangeNotifier {
  GoalsProvider(this._repo) {
    load();
  }

  final GoalsRepository _repo;
  Goals _goals = Goals.defaults;

  Goals get goals => _goals;

  Future<void> load() async {
    _goals = await _repo.load();
    notifyListeners();
  }

  Future<void> save(Goals goals) async {
    _goals = goals;
    notifyListeners();
    await _repo.save(goals);
  }
}
