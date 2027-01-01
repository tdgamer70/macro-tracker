import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/food_repository.dart';
import '../../models/diary.dart';
import '../../models/food.dart';
import 'barcode_scan_screen.dart';
import 'food_detail_screen.dart';
import 'manual_entry_screen.dart';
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
  bool _failed = false;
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
        _failed = false;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final results = await _repo.search(query);
      if (!_isCurrent(query)) return;
      setState(() {
        _results = results;
        _loading = false;
      });
    } catch (e) {
      if (!_isCurrent(query)) return;
      setState(() {
        _results = [];
        _loading = false;
        _failed = true;
      });
    }
  }

  /// False once the text has changed, so a slow answer to an earlier search
  /// can't replace the results of a newer one.
  bool _isCurrent(String query) =>
      mounted && _controller.text.trim() == query;

  Future<void> _openDetail(Food food) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => FoodDetailScreen(food: food, meal: widget.meal),
    ));
    _loadLibrary();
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
    _loadLibrary();
  }

  Future<void> _addManually({String? prefill}) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ManualEntryScreen(meal: widget.meal, prefillName: prefill),
    ));
    _loadLibrary();
  }

  Future<void> _reportMissing(String query) async {
    await _repo.reportMissingFood(query);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text('Thanks — noted "$query" so we can add it later.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final showLibrary = _controller.text.trim().isEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text('Add to ${widget.meal.label}'),
        actions: [
          IconButton(
            tooltip: 'Scan barcode',
            icon: const Icon(Icons.barcode_reader),
            onPressed: _scanBarcode,
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'recipe') _createRecipe();
              if (v == 'manual') _addManually();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'recipe',
                child: ListTile(
                    leading: Icon(Icons.menu_book_outlined),
                    title: Text('Create a recipe')),
              ),
              PopupMenuItem(
                value: 'manual',
                child: ListTile(
                    leading: Icon(Icons.edit_note),
                    title: Text('Add macros manually')),
              ),
            ],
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
              onSubmitted: (value) {
                _debounce?.cancel();
                _runSearch(value.trim());
              },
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
          Expanded(
            child: showLibrary ? _library() : _searchResults(),
          ),
        ],
      ),
    );
  }

  Widget _searchResults() {
    final query = _controller.text.trim();
    if (_loading && _results.isEmpty) return const SizedBox.shrink();
    if (_failed) {
      return _centered(
          'Search failed. Check your connection and try again.');
    }
    if (_results.isEmpty) return _noResults(query);
    return ListView.separated(
      itemCount: _results.length + 1,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (_, i) {
        if (i == _results.length) return _resultsFooter(query);
        return _foodTile(_results[i]);
      },
    );
  }

  /// Appended under a populated results list for when the right item isn't here.
  Widget _resultsFooter(String query) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
      child: Column(
        children: [
          Text("Not seeing what you're looking for?",
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.outline)),
          const SizedBox(height: 12),
          _fallbackButtons(query),
        ],
      ),
    );
  }

  /// Shown when a search returns nothing: offer the two fallbacks.
  Widget _noResults(String query) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
      children: [
        Icon(Icons.search_off,
            size: 40, color: theme.colorScheme.outline),
        const SizedBox(height: 12),
        Text('No matches for "$query"',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(
          "It might not be in the database yet — but you can still log it.",
          textAlign: TextAlign.center,
          style:
              theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.outline),
        ),
        const SizedBox(height: 20),
        _fallbackButtons(query),
      ],
    );
  }

  /// The two fallbacks for "can't find it": manual entry + report missing.
  Widget _fallbackButtons(String query) {
    return Column(
      children: [
        FilledButton.icon(
          onPressed: () => _addManually(prefill: query),
          icon: const Icon(Icons.edit_note),
          label: const Text('Add these macros manually'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _reportMissing(query),
          icon: const Icon(Icons.flag_outlined),
          label: const Text('Report it missing'),
          style:
              OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        ),
      ],
    );
  }

  Widget _centered(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(text,
              textAlign: TextAlign.center,
              style:
                  TextStyle(color: Theme.of(context).colorScheme.outline)),
        ),
      );

  Widget _library() {
    if (_favorites.isEmpty && _recents.isEmpty) {
      return _centered(
          'Search for a food, scan a barcode,\nor build a recipe to get started.');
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
