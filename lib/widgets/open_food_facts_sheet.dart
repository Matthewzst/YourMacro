import 'package:flutter/material.dart';
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';
import 'package:your_macro/widgets/macro_summary_card.dart';

Future<FoodItem?> showOpenFoodFactsSheet(
  BuildContext context, {
  String? initialQuery,
}) {
  return showModalBottomSheet<FoodItem>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _OpenFoodFactsSheet(initialQuery: initialQuery),
  );
}

class _OpenFoodFactsSheet extends StatefulWidget {
  final String? initialQuery;

  const _OpenFoodFactsSheet({this.initialQuery});

  @override
  State<_OpenFoodFactsSheet> createState() => _OpenFoodFactsSheetState();
}

class _OpenFoodFactsSheetState extends State<_OpenFoodFactsSheet> {
  late final TextEditingController _queryCtrl;
  List<OpenFoodFactsProduct> _results = const [];
  bool _searching = false;
  bool _hasSearched = false;
  String? _importingKey;
  String? _error;

  @override
  void initState() {
    super.initState();
    _queryCtrl = TextEditingController(text: widget.initialQuery ?? '');
    if (_queryCtrl.text.trim().length >= 2) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runSearch());
    }
  }

  @override
  void dispose() {
    _queryCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final q = _queryCtrl.text.trim();
    if (q.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wpisz nazwę produktu (min. 2 znaki) lub kod EAN.'),
        ),
      );
      return;
    }

    setState(() {
      _searching = true;
      _hasSearched = true;
      _error = null;
    });

    try {
      final session = SessionScope.read(context);
      final items = await session.macroApi.searchOpenFoodFacts(q);
      if (!mounted) return;
      setState(() {
        _results = items;
        _searching = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Błąd połączenia z Open Food Facts: $e';
        _searching = false;
      });
    }
  }

  Future<void> _importItem(OpenFoodFactsProduct item, int index) async {
    final key = '${item.barcode ?? item.name}_$index';
    setState(() => _importingKey = key);
    try {
      final session = SessionScope.read(context);
      final food = await session.macroApi.importOpenFoodFactsProduct(item);
      if (!mounted) return;
      Navigator.of(context).pop(food);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _importingKey = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 18,
        right: 18,
        top: 16,
        bottom: bottomInset + 18,
      ),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.80,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primeColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.public,
                    color: AppColors.primeAccent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Open Food Facts',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Szukaj po nazwie produktu lub wpisz kod kreskowy EAN',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryCtrl,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _runSearch(),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.qr_code_scanner),
                      hintText: 'np. Skyr Piątnica lub 3017620422003',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton.icon(
                  onPressed: _searching ? null : _runSearch,
                  icon: const Icon(Icons.search, size: 18),
                  label: const Text('Szukaj'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _searching
                  ? const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text(
                            'Pobieranie produktów z Open Food Facts...',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                color: AppColors.warning,
                                size: 36,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _error!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : !_hasSearched
                          ? const Center(
                              child: Text(
                                'Wpisz nazwę produktu lub kod kreskowy EAN i kliknij „Szukaj”.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            )
                          : _results.isEmpty
                              ? const Center(
                                  child: Text(
                                    'Brak wyników w Open Food Facts dla podanego zapytania.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  itemCount: _results.length,
                                  itemBuilder: (ctx, index) {
                                    final item = _results[index];
                                    final key =
                                        '${item.barcode ?? item.name}_$index';
                                    final isImporting = _importingKey == key;

                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(bottom: 10),
                                      child: Card(
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          item.name,
                                                          style: const TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 15,
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 2,
                                                        ),
                                                        Text(
                                                          [
                                                            if (item.brand !=
                                                                    null &&
                                                                item.brand!
                                                                    .isNotEmpty)
                                                              item.brand!,
                                                            if (item.barcode !=
                                                                    null &&
                                                                item.barcode!
                                                                    .isNotEmpty)
                                                              'EAN: ${item.barcode}',
                                                          ].join(' · '),
                                                          style:
                                                              const TextStyle(
                                                            fontSize: 12,
                                                            color: AppColors
                                                                .textSecondary,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  ElevatedButton(
                                                    style: ElevatedButton
                                                        .styleFrom(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 14,
                                                        vertical: 8,
                                                      ),
                                                    ),
                                                    onPressed:
                                                        _importingKey != null
                                                            ? null
                                                            : () => _importItem(
                                                                item, index),
                                                    child: isImporting
                                                        ? const SizedBox(
                                                            width: 16,
                                                            height: 16,
                                                            child:
                                                                CircularProgressIndicator(
                                                              strokeWidth: 2,
                                                              color:
                                                                  Colors.white,
                                                            ),
                                                          )
                                                        : Text(
                                                            item.isAlreadyInDatabase
                                                                ? 'Wybierz'
                                                                : 'Importuj',
                                                          ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              const Text(
                                                'Wartości na 100 g:',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              MacroBadgesRow(
                                                calories: item.caloriesPer100g,
                                                protein: item.proteinPer100g,
                                                carbs: item.carbsPer100g,
                                                fats: item.fatsPer100g,
                                              ),
                                              if (item.servingSizeLabel !=
                                                      null ||
                                                  item.fiberPer100g != null) ...[
                                                const SizedBox(height: 6),
                                                Text(
                                                  [
                                                    if (item.servingSizeLabel !=
                                                        null)
                                                      'Porcja: ${item.servingSizeLabel}',
                                                    if (item.fiberPer100g !=
                                                        null)
                                                      'Błonnik: ${item.fiberPer100g!.toStringAsFixed(1)}g',
                                                    if (item.sugarPer100g !=
                                                        null)
                                                      'Cukry: ${item.sugarPer100g!.toStringAsFixed(1)}g',
                                                  ].join(' · '),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
            ),
          ],
        ),
      ),
    );
  }
}
