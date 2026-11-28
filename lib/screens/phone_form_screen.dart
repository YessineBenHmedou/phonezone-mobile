import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../widgets/barcode_scanner_modal.dart';

class PhoneFormScreen extends StatefulWidget {
  final PhoneItem? phone;
  const PhoneFormScreen({super.key, this.phone});

  @override
  State<PhoneFormScreen> createState() => _PhoneFormScreenState();
}

class _PhoneFormScreenState extends State<PhoneFormScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  final _imeiController = TextEditingController();
  final _imei2Controller = TextEditingController();
  final _serialController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _storageController = TextEditingController();
  final _ramController = TextEditingController();
  final _colorController = TextEditingController();
  final _purchaseController = TextEditingController();
  final _sellingController = TextEditingController();
  final _minSellingController = TextEditingController();
  final _tvaController = TextEditingController();

  String _condition = 'NEW';
  String? _status;

  File? _localPhoto;
  String? _serverPhotoPath;
  bool _uploadingPhoto = false;
  final ImagePicker _photoPicker = ImagePicker();

  bool _submitting = false;
  String? _error;

  bool get _isEdit => widget.phone != null;

  static const _conditions = [
    ('NEW', 'Neuf'),
    ('LIKE_NEW', 'Comme neuf'),
    ('USED_GOOD', 'Bon Ã©tat'),
    ('USED_FAIR', 'UsagÃ©'),
    ('REFURBISHED', 'Remis Ã  neuf'),
  ];

  static const _statuses = [
    ('IN_STOCK', 'En Stock'),
    ('RESERVED', 'RÃ©servÃ©'),
    ('SOLD', 'Vendu'),
    ('RETURNED', 'RetournÃ©'),
  ];

  @override
  void initState() {
    super.initState();
    final p = widget.phone;
    if (p != null) {
      _imeiController.text = p.imei;
      _imei2Controller.text = p.imei2;
      _serialController.text = p.serialNumber;
      _brandController.text = p.brand;
      _modelController.text = p.model;
      _storageController.text = p.storage;
      _ramController.text = p.ram;
      _colorController.text = p.color;
      _purchaseController.text = _fmt(p.purchasePrice);
      _sellingController.text = _fmt(p.sellingPrice);
      _minSellingController.text = _fmt(p.minSellingPrice);
      if (p.tvaRate > 0) _tvaController.text = _fmt(p.tvaRate);
      if (p.imagePath.isNotEmpty) _serverPhotoPath = p.imagePath;
      _condition = p.condition;
      _status = p.status;
    }
  }

  String _fmt(double v) {
    if (v == 0) return '';
    final s = v.toStringAsFixed(3);
    return s.endsWith('.000') ? v.toStringAsFixed(0) : s;
  }

  @override
  void dispose() {
    _imeiController.dispose();
    _imei2Controller.dispose();
    _serialController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _storageController.dispose();
    _ramController.dispose();
    _colorController.dispose();
    _purchaseController.dispose();
    _sellingController.dispose();
    _minSellingController.dispose();
    _tvaController.dispose();
    super.dispose();
  }

  double? _parse(String text) {
    final clean = text.trim().replaceAll(',', '.');
    if (clean.isEmpty) return null;
    return double.tryParse(clean);
  }

  /// Aperçu TTC en direct : prix vente HT × (1 + TVA/100).
  String? _ttcPreview() {
    final ht = _parse(_sellingController.text);
    final tva = _parse(_tvaController.text) ?? 0;
    if (ht == null || tva <= 0) return null;
    return '≈ ${(ht * (1 + tva / 100)).toStringAsFixed(3)} DT TTC';
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? picked = await _photoPicker.pickImage(
        source: source,
        imageQuality: 88,
        maxWidth: 1600,
        maxHeight: 1600,
      );
      if (picked == null || !mounted) return;
      setState(() {
        _localPhoto = File(picked.path);
        _uploadingPhoto = true;
        _error = null;
      });
      final path = await _apiService.uploadProductPhoto(_localPhoto!);
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        if (path != null && path.isNotEmpty) {
          _serverPhotoPath = path;
        } else {
          _error = 'Envoi photo échoué — vérifiez la connexion au PC.';
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploadingPhoto = false;
        _error = 'Photo impossible : $e';
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final imei = _imeiController.text.trim();
    final imei2 = _imei2Controller.text.trim();

    Map<String, dynamic> result;
    if (_isEdit) {
      result = await _apiService.updatePhone(
        widget.phone!.id,
        imei: imei,
        imei2: imei2,
        serialNumber: _serialController.text.trim(),
        brand: _brandController.text.trim(),
        model: _modelController.text.trim(),
        storage: _storageController.text.trim(),
        ram: _ramController.text.trim(),
        color: _colorController.text.trim(),
        condition: _condition,
        purchasePrice: _parse(_purchaseController.text),
        sellingPrice: _parse(_sellingController.text),
        minSellingPrice: _parse(_minSellingController.text),
        tvaRate: _parse(_tvaController.text),
        imagePath: _serverPhotoPath,
      );
      if (result['success'] == true && _status != null && _status != widget.phone!.status) {
        await _apiService.updatePhoneStatus(widget.phone!.id, _status!);
      }
    } else {
      result = await _apiService.createPhone(
        imei: imei,
        imei2: imei2,
        serialNumber: _serialController.text.trim(),
        brand: _brandController.text.trim(),
        model: _modelController.text.trim(),
        storage: _storageController.text.trim(),
        ram: _ramController.text.trim(),
        color: _colorController.text.trim(),
        condition: _condition,
        purchasePrice: _parse(_purchaseController.text) ?? 0,
        sellingPrice: _parse(_sellingController.text) ?? 0,
        minSellingPrice: _parse(_minSellingController.text) ?? 0,
        tvaRate: _parse(_tvaController.text) ?? 0,
        imagePath: _serverPhotoPath ?? '',
      );
    }

    if (!mounted) return;
    setState(() => _submitting = false);
    if (result['success'] == true) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _error = result['error']?.toString() ?? 'Erreur lors de l\'enregistrement');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Text(
          _isEdit ? 'Modifier le TÃ©lÃ©phone' : 'Nouveau TÃ©lÃ©phone',
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _label('IMEI 1'),
                    _field(
                      controller: _imeiController,
                      hint: 'Ex: 356789101234567',
                      keyboardType: TextInputType.number,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.qr_code_scanner, color: Color(0xFF818CF8)),
                        tooltip: 'Scanner IMEI 1',
                        onPressed: () async {
                          final code = await BarcodeScannerModal.scan(context, title: 'Scanner IMEI 1');
                          if (code != null && code.isNotEmpty && mounted) {
                            setState(() => _imeiController.text = code);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    _label('IMEI 2 (Dual SIM)'),
                    _field(
                      controller: _imei2Controller,
                      hint: 'Ex: 356789101234568',
                      keyboardType: TextInputType.number,
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.qr_code_scanner, color: Color(0xFF818CF8)),
                        tooltip: 'Scanner IMEI 2',
                        onPressed: () async {
                          final code = await BarcodeScannerModal.scan(context, title: 'Scanner IMEI 2');
                          if (code != null && code.isNotEmpty && mounted) {
                            setState(() => _imei2Controller.text = code);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    _label('NÂ° de sÃ©rie'),
                    _field(controller: _serialController, hint: 'Optionnel'),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Marque *'),
                              _field(
                                controller: _brandController,
                                hint: 'Ex: iPhone',
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('ModÃ¨le *'),
                              _field(
                                controller: _modelController,
                                hint: 'Ex: 13 Pro',
                                validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Stockage'),
                              _field(controller: _storageController, hint: 'Ex: 256 Go'),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('RAM'),
                              _field(controller: _ramController, hint: 'Ex: 6 Go'),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _label('Couleur'),
                    _field(controller: _colorController, hint: 'Ex: Bleu Sierra'),
                    const SizedBox(height: 16),
                    _label('Ã‰tat *'),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: DropdownButtonFormField<String>(
                        initialValue: _condition,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF1E293B),
                        style: const TextStyle(color: Colors.white, fontSize: 14),
                        iconEnabledColor: const Color(0xFF818CF8),
                        decoration: _dropdownDecoration(),
                        items: _conditions
                            .map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2)))
                            .toList(),
                        onChanged: (v) => setState(() => _condition = v ?? 'NEW'),
                      ),
                    ),
                    if (_isEdit) ...[
                      const SizedBox(height: 16),
                      _label('Statut *'),
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: DropdownButtonFormField<String>(
                          initialValue: _status,
                          isExpanded: true,
                          dropdownColor: const Color(0xFF1E293B),
                          style: const TextStyle(color: Colors.white, fontSize: 14),
                          iconEnabledColor: const Color(0xFF818CF8),
                          decoration: _dropdownDecoration(),
                          items: _statuses
                              .map((e) =>
                                  DropdownMenuItem(value: e.$1, child: Text(e.$2)))
                              .toList(),
                          onChanged: (v) => setState(() => _status = v),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Prix achat (DT)'),
                              _field(
                                controller: _purchaseController,
                                hint: 'Ex: 1800.000',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Prix vente *'),
                              _field(
                                controller: _sellingController,
                                hint: 'Ex: 2400.000',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: (_) => setState(() {}),
                                validator: (v) =>
                                    (v == null || (double.tryParse(v.trim().replaceAll(',', '.')) ?? -1) < 0)
                                        ? 'Prix invalide'
                                        : null,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _label('Prix min. vente (DT)'),
                    _field(
                      controller: _minSellingController,
                      hint: 'Ex: 2100.000',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('TVA % (vide = 0)'),
                              _field(
                                controller: _tvaController,
                                hint: 'Ex: 19',
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                onChanged: (_) => setState(() {}),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _label('Prix TTC'),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF0F172A),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: const Color(0xFF334155)),
                                ),
                                child: Text(
                                  _ttcPreview() ?? '—',
                                  style: const TextStyle(
                                    color: Color(0xFF34D399),
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _label('Photo (appareil photo ou galerie)'),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFF334155)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: _localPhoto != null
                                ? Image.file(_localPhoto!, fit: BoxFit.cover)
                                : const Icon(Icons.smartphone, color: Color(0xFF64748B), size: 32),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (_uploadingPhoto)
                                  const Text('Envoi vers le PC...',
                                      style: TextStyle(color: Color(0xFFF59E0B), fontSize: 12))
                                else if (_serverPhotoPath != null)
                                  const Text('✓ Photo enregistrée sur le PC',
                                      style: TextStyle(color: Color(0xFF34D399), fontSize: 12))
                                else
                                  const Text('Aucune photo',
                                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12)),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _uploadingPhoto ? null : () => _pickPhoto(ImageSource.camera),
                                        icon: const Icon(Icons.camera_alt, size: 16),
                                        label: const Text('Caméra', style: TextStyle(fontSize: 12)),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton.icon(
                                        onPressed: _uploadingPhoto ? null : () => _pickPhoto(ImageSource.gallery),
                                        icon: const Icon(Icons.photo_library, size: 16),
                                        label: const Text('Galerie', style: TextStyle(fontSize: 12)),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF4C1D24),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFBE123C)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Color(0xFFF43F5E), size: 20),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(color: Color(0xFFFFE4E6), fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    SizedBox(
                      height: 50,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : const Icon(Icons.check, color: Colors.white),
                        label: Text(
                          _submitting ? 'Enregistrement...' : (_isEdit ? 'Enregistrer les Modifications' : 'Enregistrer le TÃ©lÃ©phone'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Le tÃ©lÃ©phone sera ajoutÃ© au stock de tÃ©lÃ©phones occases de PhoneZone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF94A3B8),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  InputDecoration _dropdownDecoration() {
    return InputDecoration(
      hintText: 'Choisir',
      hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: const OutlineInputBorder(borderSide: BorderSide.none),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      onChanged: onChanged,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
        filled: true,
        fillColor: const Color(0xFF0F172A),
        suffixIcon: suffixIcon,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFBE123C)),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFBE123C), width: 2),
        ),
        errorStyle: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 11),
      ),
    );
  }
}
