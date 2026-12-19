import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../models/diary.dart';
import '../../models/food.dart';
import 'barcode_scan_screen.dart';
import 'food_detail_screen.dart';
import 'recipe_builder_screen.dart';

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
  List<Food> _favorites = [];

  FoodRepository get _repo => context.read<FoodRepository>();

  @override
  void initState() {
    super.initState();
    _loadLibrary();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadLibrary() async {
    final favorites = await _repo.favorites();
    final recents = await _repo.recents();
    if (mounted) {
      setState(() {
        _favorites = favorites;
        _recents = recents;
      });
    }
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
    _loadLibrary(); // favorites / recents may have changed
  }

  Future<void> _scanBarcode() async {
    final food = await Navigator.of(context).push<Food>(MaterialPageRoute(
      builder: (_) => const BarcodeScanScreen(),
    ));
    if (food != null && mounted) _openDetail(food);
  }

  Future<void> _createRecipe() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RecipeBuilderScreen(meal: widget.meal),
    ));
    _loadLibrary(); // the new recipe shows up as a custom food
  }

  @override
  Widget build(BuildContext context) {
    final showLibrary = _controller.text.trim().isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text('Add to ${widget.meal.label}'),
        actions: [
          IconButton(
            tooltip: 'Create recipe',
            icon: const Icon(Icons.menu_book_outlined),
            onPressed: _createRecipe,
          ),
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
          if (_error != null && !showLibrary)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_error!,
                  textAlign: TextAlign.center,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.outline)),
            ),
          Expanded(
            child: showLibrary ? _library() : _searchResults(),
          ),
        ],
      ),
    );
  }

  Widget _searchResults() {
    return ListView.separated(
      itemCount: _results.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) => _foodTile(_results[i]),
    );
  }

  Widget _library() {
    if (_favorites.isEmpty && _recents.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            'Search for a food, scan a barcode,\nor build a recipe to get started.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.outline),
          ),
        ),
      );
    }
    return ListView(
      children: [
        if (_favorites.isNotEmpty) ...[
          _header('Favorites'),
          for (final f in _favorites) _foodTile(f, favorite: true),
        ],
        if (_recents.isNotEmpty) ...[
          _header('Recent foods'),
          for (final f in _recents) _foodTile(f),
        ],
      ],
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .labelLarge
                ?.copyWith(fontWeight: FontWeight.w700)),
      );

  Widget _foodTile(Food food, {bool favorite = false}) {
    return ListTile(
      leading: favorite
          ? const Icon(Icons.star, color: Colors.amber, size: 20)
          : null,
      title: Text(food.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle:
          Text(food.subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: _SourceChip(food.source),
      onTap: () => _openDetail(food),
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
