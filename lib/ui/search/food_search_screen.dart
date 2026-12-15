import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../models/diary.dart';
import '../../models/food.dart';
import 'barcode_scan_screen.dart';
import 'food_detail_screen.dart';

class FoodSearchScreen extends StatefulWidget {
  const FoodSearchScreen({super.key, required this.meal});

  final MealType meal;

  @override
  State<FoodSearchScreen> createState() => _FoodSearchScreenState();
}

class _FoodSearchScreenState extends State<FoodSearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  bool _loading = false;
  String? _error;
  List<Food> _results = [];
  List<Food> _recents = [];

  FoodRepository get _repo => context.read<FoodRepository>();

  @override
  void initState() {
    super.initState();
    _loadRecents();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadRecents() async {
    final recents = await _repo.recents();
    if (mounted) setState(() => _recents = recents);
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      _runSearch(value.trim());
    });
  }

  Future<void> _runSearch(String query) async {
    if (query.isEmpty) {
      setState(() {
        _results = [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await _repo.search(query);
      if (!mounted) return;
      setState(() {
        _results = results;
        _loading = false;
        if (results.isEmpty) _error = 'No matches for "$query"';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Search failed. Check your connection and try again.';
      });
    }
  }

  Future<void> _openDetail(Food food) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FoodDetailScreen(food: food, meal: widget.meal),
    ));
  }

  Future<void> _scanBarcode() async {
    final food = await Navigator.of(context).push<Food>(MaterialPageRoute(
      builder: (_) => const BarcodeScanScreen(),
    ));
    if (food != null && mounted) _openDetail(food);
  }

  @override
  Widget build(BuildContext context) {
    final showRecents = _controller.text.trim().isEmpty;
    final list = showRecents ? _recents : _results;

    return Scaffold(
      appBar: AppBar(
        title: Text('Add to ${widget.meal.label}'),
        actions: [
          IconButton(
            tooltip: 'Scan barcode',
            icon: const Icon(Icons.barcode_reader),
            onPressed: _scanBarcode,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _controller,
              autofocus: true,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Search foods (USDA + Open Food Facts)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _controller.clear();
                          _onChanged('');
                          setState(() {});
                        },
                      ),
              ),
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (showRecents && _recents.isNotEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Recent foods'),
              ),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.outline)),
            ),
          Expanded(
            child: ListView.separated(
              itemCount: list.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final food = list[i];
                return ListTile(
                  title: Text(food.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(food.subtitle,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: _SourceChip(food.source),
                  onTap: () => _openDetail(food),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SourceChip extends StatelessWidget {
  const _SourceChip(this.source);
  final String source;

  @override
  Widget build(BuildContext context) {
    final label = switch (source) {
      'usda' => 'USDA',
      'off' => 'OFF',
      _ => 'Mine',
    };
    return Text(label,
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(color: Theme.of(context).colorScheme.outline));
  }
}
