import 'package:flutter/material.dart';
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/state/app_session.dart';

Future<FoodItem?> showCreateFoodDialog(BuildContext context) {
  return showDialog<FoodItem>(
    context: context,
    builder: (_) => const _CreateFoodDialog(),
  );
}

class _CreateFoodDialog extends StatefulWidget {
  const _CreateFoodDialog();

  @override
  State<_CreateFoodDialog> createState() => _CreateFoodDialogState();
}

class _CreateFoodDialogState extends State<_CreateFoodDialog> {
  final _barcodeCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _kcalCtrl = TextEditingController();
  final _proteinCtrl = TextEditingController();
  final _carbsCtrl = TextEditingController();
  final _fatsCtrl = TextEditingController();
  final _unitNameCtrl = TextEditingController();
  final _unitGramsCtrl = TextEditingController();

  double? _fiberPer100g;
  double? _sugarPer100g;
  bool _fetchingBarcode = false;
  bool _saving = false;

  @override
  void dispose() {
    _barcodeCtrl.dispose();
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _kcalCtrl.dispose();
    _proteinCtrl.dispose();
    _carbsCtrl.dispose();
    _fatsCtrl.dispose();
    _unitNameCtrl.dispose();
    _unitGramsCtrl.dispose();
    super.dispose();
  }

  double? _parse(TextEditingController c) =>
      double.tryParse(c.text.trim().replaceAll(',', '.'));

  Future<void> _lookupBarcode() async {
    final code = _barcodeCtrl.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wpisz kod kreskowy EAN.')),
      );
      return;
    }

    setState(() => _fetchingBarcode = true);
    try {
      final session = SessionScope.read(context);
      final off = await session.macroApi.getOpenFoodFactsByBarcode(code);
      if (!mounted) return;
      setState(() {
        _nameCtrl.text = off.name;
        _brandCtrl.text = off.brand ?? '';
        _kcalCtrl.text = off.caloriesPer100g.toStringAsFixed(1);
        _proteinCtrl.text = off.proteinPer100g.toStringAsFixed(1);
        _carbsCtrl.text = off.carbsPer100g.toStringAsFixed(1);
        _fatsCtrl.text = off.fatsPer100g.toStringAsFixed(1);
        _fiberPer100g = off.fiberPer100g;
        _sugarPer100g = off.sugarPer100g;
        if (off.servingQuantityGrams != null && off.servingQuantityGrams! > 0) {
          _unitNameCtrl.text = 'porcja';
          _unitGramsCtrl.text = off.servingQuantityGrams!.toStringAsFixed(0);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pobrano z Open Food Facts: ${off.name}')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _fetchingBarcode = false);
    }
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    final kcal = _parse(_kcalCtrl);
    final p = _parse(_proteinCtrl);
    final c = _parse(_carbsCtrl);
    final f = _parse(_fatsCtrl);

    if (name.isEmpty || kcal == null || p == null || c == null || f == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Podaj nazwę oraz makroskładniki na 100 g.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final session = SessionScope.read(context);
      final created = await session.macroApi.createFood(
        name: name,
        brand: _brandCtrl.text,
        barcode: _barcodeCtrl.text,
        caloriesPer100g: kcal,
        proteinPer100g: p,
        carbsPer100g: c,
        fatsPer100g: f,
        fiberPer100g: _fiberPer100g,
        sugarPer100g: _sugarPer100g,
        defaultUnitName: _unitNameCtrl.text,
        defaultUnitGrams: _parse(_unitGramsCtrl),
      );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nowy produkt w bazie'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 380,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _barcodeCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Kod EAN (opcjonalnie)',
                        hintText: 'np. 3017620422003',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _fetchingBarcode ? null : _lookupBarcode,
                    icon: _fetchingBarcode
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.cloud_download_outlined, size: 18),
                    label: const Text('Z OFF'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nazwa produktu *',
                  hintText: 'np. Serek wiejski lekki',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _brandCtrl,
                decoration: const InputDecoration(
                  labelText: 'Marka (opcjonalnie)',
                  hintText: 'np. Piątnica',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _kcalCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'kcal / 100g *'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _proteinCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Białko / 100g *'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _carbsCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Węgle / 100g *'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _fatsCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Tłuszcz / 100g *'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _unitNameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Jednostka (opcj.)',
                        hintText: 'np. opakowanie',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _unitGramsCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Gramatura jedn.',
                        hintText: 'np. 200',
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Anuluj'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Dodaj produkt'),
        ),
      ],
    );
  }
}
