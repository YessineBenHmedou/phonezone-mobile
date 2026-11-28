import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import '../widgets/barcode_scanner_modal.dart';

class RepairFormScreen extends StatefulWidget {
  final RepairItem? repair;
  const RepairFormScreen({super.key, this.repair});

  @override
  State<RepairFormScreen> createState() => _RepairFormScreenState();
}

class _RepairFormScreenState extends State<RepairFormScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  final _customerNameController = TextEditingController();
  final _customerPhoneController = TextEditingController();
  final _deviceBrandController = TextEditingController();
  final _deviceModelController = TextEditingController();
  final _colorController = TextEditingController();
  final _serialController = TextEditingController();
  final _problemController = TextEditingController();
  final _diagnosisController = TextEditingController();
  final _estimatedController = TextEditingController();
  final _estimatedHtController = TextEditingController();
  final _repairCostController = TextEditingController();
  final _minSellingController = TextEditingController();
  final _advanceController = TextEditingController();
  final _tvaController = TextEditingController();

  bool _submitting = false;
  String? _error;
  bool _syncingPrices = false;

  static const int maxPhotos = 6;
  final ImagePicker _photoPicker = ImagePicker();
  final List<File> _newPhotos = [];
  List<RepairPhotoItem> _serverPhotos = [];
  bool _uploadingPhotos = false;
  String? _photoError;

  bool get _isEdit => widget.repair != null;

  @override
  void initState() {
    super.initState();
    final r = widget.repair;
    if (r != null) {
      _customerNameController.text = r.customerName;
      _customerPhoneController.text = r.customerPhone;
      _deviceBrandController.text = r.deviceBrand;
      _deviceModelController.text = r.deviceModel;
      _colorController.text = r.color;
      _serialController.text = r.serialNumber;
      _problemController.text = r.problemDescription;
      _diagnosisController.text = r.diagnosis;
      _estimatedController.text = _fmt(r.estimatedPrice);
      _estimatedHtController.text = _fmt(r.estimatedPriceHt);
      _repairCostController.text = _fmt(r.repairCost);
      _minSellingController.text = _fmt(r.minSellingPrice);
      _advanceController.text = _fmt(r.advancePaid);
      if (r.tvaRate > 0) _tvaController.text = _fmt(r.tvaRate);
      _serverPhotos = List.of(r.photos);
    }
  }

  String _fmt(double v) {
    if (v == 0) return '';
    final s = v.toStringAsFixed(3);
    return s.endsWith('.000') ? v.toStringAsFixed(0) : s;
  }

  @override
  void dispose() {
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _deviceBrandController.dispose();
    _deviceModelController.dispose();
    _colorController.dispose();
    _serialController.dispose();
    _problemController.dispose();
    _diagnosisController.dispose();
    _estimatedController.dispose();
    _estimatedHtController.dispose();
    _repairCostController.dispose();
    _minSellingController.dispose();
    _advanceController.dispose();
    _tvaController.dispose();
    super.dispose();
  }

  double? _parse(String text) {
    final clean = text.trim().replaceAll(',', '.');
    if (clean.isEmpty) return null;
    return double.tryParse(clean);
  }

  double _rate() => _parse(_tvaController.text) ?? 0;

  /// HT saisi → TTC recalculé (le HT fait foi, comme le desktop).
  void _onHtChanged(String _) {
    if (_syncingPrices || !mounted) return;
    final ht = _parse(_estimatedHtController.text);
    if (ht == null) return;
    _syncingPrices = true;
    try {
      final ttc = ht * (1 + _rate() / 100);
      _estimatedController.text = ttc.toStringAsFixed(3);
    } finally {
      _syncingPrices = false;
    }
    setState(() {});
  }

  /// TTC saisi → TVA re-déduite si le HT est présent, sinon HT recalculé.
  void _onTtcChanged(String _) {
    if (_syncingPrices || !mounted) return;
    final ttc = _parse(_estimatedController.text);
    if (ttc == null) return;
    final ht = _parse(_estimatedHtController.text);
    _syncingPrices = true;
    try {
      if (ht != null && ht != 0) {
        var rate = (ttc - ht) * 100 / ht;
        if (rate < 0) rate = 0;
        _tvaController.text = rate.toStringAsFixed(rate == rate.roundToDouble() ? 0 : 2);
      } else {
        final back = ttc / (1 + _rate() / 100);
        _estimatedHtController.text = back.toStringAsFixed(3);
      }
    } finally {
      _syncingPrices = false;
    }
    setState(() {});
  }

  /// TVA saisie → TTC recalculé depuis HT, sinon HT depuis TTC.
  void _onTvaChanged(String _) {
    if (_syncingPrices || !mounted) return;
    final ht = _parse(_estimatedHtController.text);
    final ttc = _parse(_estimatedController.text);
    _syncingPrices = true;
    try {
      if (ht != null) {
        _estimatedController.text = (ht * (1 + _rate() / 100)).toStringAsFixed(3);
      } else if (ttc != null) {
        _estimatedHtController.text = (ttc / (1 + _rate() / 100)).toStringAsFixed(3);
      }
    } finally {
      _syncingPrices = false;
    }
    setState(() {});
  }

  int get _photoCount => _serverPhotos.length + _newPhotos.length;

  Future<void> _addPhotos(ImageSource source) async {
    if (_photoCount >= maxPhotos) {
      setState(() => _photoError = 'Maximum $maxPhotos photos par dossier.');
      return;
    }
    try {
      final remaining = maxPhotos - _photoCount;
      if (source == ImageSource.gallery) {
        final picked = await _photoPicker.pickMultiImage(
          imageQuality: 88,
          maxWidth: 1600,
          maxHeight: 1600,
        );
        if (picked.isEmpty || !mounted) return;
        setState(() {
          _newPhotos.addAll(picked.take(remaining).map((x) => File(x.path)));
          _photoError = null;
        });
      } else {
        final picked = await _photoPicker.pickImage(
          source: ImageSource.camera,
          imageQuality: 88,
          maxWidth: 1600,
          maxHeight: 1600,
        );
        if (picked == null || !mounted) return;
        setState(() {
          _newPhotos.add(File(picked.path));
          _photoError = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoError = 'Photo impossible : $e');
    }
  }

  Future<void> _removeServerPhoto(RepairPhotoItem photo) async {
    setState(() => _photoError = null);
    final ok = await _apiService.deleteRepairPhoto(photo.id);
    if (!mounted) return;
    if (ok) {
      setState(() => _serverPhotos.removeWhere((p) => p.id == photo.id));
    } else {
      setState(() => _photoError = 'Suppression impossible — vérifiez la connexion.');
    }
  }

  /// Envoie les nouvelles photos après enregistrement du dossier. Retourne le nb d'échecs.
  Future<int> _uploadNewPhotos(int repairId) async {
    var failed = 0;
    final pending = List.of(_newPhotos);
    for (final file in pending) {
      setState(() => _uploadingPhotos = true);
      final photoId = await _apiService.uploadRepairPhoto(repairId, file);
      if (!mounted) return failed + pending.length;
      if (photoId != null) {
        setState(() => _newPhotos.remove(file));
      } else {
        failed++;
      }
    }
    if (mounted) setState(() => _uploadingPhotos = false);
    return failed;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    Map<String, dynamic> result;
    if (_isEdit) {
      result = await _apiService.updateRepair(
        widget.repair!.id,
        customerName: _customerNameController.text.trim(),
        customerPhone: _customerPhoneController.text.trim(),
        deviceBrand: _deviceBrandController.text.trim(),
        deviceModel: _deviceModelController.text.trim(),
        color: _colorController.text.trim(),
        serialNumber: _serialController.text.trim(),
        problemDescription: _problemController.text.trim(),
        diagnosis: _diagnosisController.text.trim(),
        estimatedPrice: _parse(_estimatedController.text),
        estimatedPriceHt: _parse(_estimatedHtController.text),
        repairCost: _parse(_repairCostController.text),
        minSellingPrice: _parse(_minSellingController.text),
        advancePaid: _parse(_advanceController.text),
        tvaRate: _parse(_tvaController.text),
      );
      if (result['success'] == true && _newPhotos.isNotEmpty) {
        final failed = await _uploadNewPhotos(widget.repair!.id);
        if (!mounted) return;
        if (failed > 0) {
          setState(() {
            _submitting = false;
            _error = 'Dossier enregistré, mais $failed photo(s) non envoyée(s) — réessayez.';
          });
          return;
        }
      }
    } else {
      result = await _apiService.createRepair(
        customerName: _customerNameController.text.trim(),
        customerPhone: _customerPhoneController.text.trim(),
        deviceBrand: _deviceBrandController.text.trim(),
        deviceModel: _deviceModelController.text.trim(),
        color: _colorController.text.trim(),
        serialNumber: _serialController.text.trim(),
        problemDescription: _problemController.text.trim(),
        diagnosis: _diagnosisController.text.trim(),
        estimatedPrice: _parse(_estimatedController.text) ?? 0,
        estimatedPriceHt: _parse(_estimatedHtController.text) ?? 0,
        repairCost: _parse(_repairCostController.text) ?? 0,
        minSellingPrice: _parse(_minSellingController.text) ?? 0,
        advancePaid: _parse(_advanceController.text) ?? 0,
        tvaRate: _parse(_tvaController.text) ?? 0,
      );
      if (result['success'] == true && _newPhotos.isNotEmpty) {
        final dynamic rawId = result['id'] ?? (result['repair'] is Map ? result['repair']['id'] : null);
        final newId = rawId is num ? rawId.toInt() : int.tryParse('$rawId');
        if (newId != null) {
          final failed = await _uploadNewPhotos(newId);
          if (!mounted) return;
          if (failed > 0) {
            setState(() {
              _submitting = false;
              _error = 'Dossier créé, mais $failed photo(s) non envoyée(s) — rouvrez-le pour réessayer.';
            });
            return;
          }
        }
      }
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
          _isEdit ? 'Modifier la RÃ©paration' : 'Nouvelle RÃ©paration',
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
              _card(
                'Client',
                [
                  _label('Nom du client *'),
                  _field(
                    controller: _customerNameController,
                    hint: 'Ex: Mohamed Trabelsi',
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
                  ),
                  const SizedBox(height: 12),
                  _label('TÃ©lÃ©phone *'),
                  _field(
                    controller: _customerPhoneController,
                    hint: 'Ex: 98 765 432',
                    keyboardType: TextInputType.phone,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _card(
                'Appareil',
                [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Marque *'),
                            _field(
                              controller: _deviceBrandController,
                              hint: 'Ex: Samsung',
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
                              controller: _deviceModelController,
                              hint: 'Ex: Galaxy A54',
                              validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Couleur'),
                            _field(controller: _colorController, hint: 'Ex: Noir'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('N° Série / IMEI'),
                            _field(
                              controller: _serialController,
                              hint: 'Optionnel',
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.qr_code_scanner, color: Color(0xFF818CF8)),
                                tooltip: 'Scanner N° Série / IMEI',
                                onPressed: () async {
                                  final code = await BarcodeScannerModal.scan(context, title: 'Scanner N° Série / IMEI');
                                  if (code != null && code.isNotEmpty && mounted) {
                                    setState(() => _serialController.text = code);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _label('Panne constatÃ©e *'),
                  _field(
                    controller: _problemController,
                    hint: 'Ex: Ã‰cran cassÃ©, batterie gonflÃ©e...',
                    maxLines: 3,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Obligatoire' : null,
                  ),
                  const SizedBox(height: 12),
                  _label('Diagnostic'),
                  _field(
                    controller: _diagnosisController,
                    hint: 'Diagnostic technique (optionnel)',
                    maxLines: 2,
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _card(
                'Prix & Garantie',
                [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Prix estimÃ© (DT)'),
                            _field(
                              controller: _estimatedController,
                              hint: 'Ex: 90.000',
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: _onTtcChanged,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Est. HT (DT)'),
                            _field(
                              controller: _estimatedHtController,
                              hint: 'Ex: 75.000',
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: _onHtChanged,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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
                              onChanged: _onTvaChanged,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Calcul auto'),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0F172A),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Liees : HT - TTC - TVA',
                                style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Coût pièces (DT)'),
                            _field(
                              controller: _repairCostController,
                              hint: 'Ex: 30.000',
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
                            _label('Prix min. vente (DT)'),
                            _field(
                              controller: _minSellingController,
                              hint: 'Ex: 60.000',
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _label('Acompte reÃ§u (DT)'),
                  _field(
                    controller: _advanceController,
                    hint: 'Ex: 20.000',
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ],
              ),
              _card(
                'Photos du dossier ($_photoCount / $maxPhotos)',
                [
                  if (_photoError != null) ...[
                    Text(_photoError!,
                        style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12)),
                    const SizedBox(height: 8),
                  ],
                  if (_photoCount == 0)
                    const Text(
                      'Ajoutez jusqu a 6 photos : facade, dos, panne, IMEI...',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                    ),
                  if (_photoCount > 0) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final p in _serverPhotos)
                          _serverThumb(p),
                        for (final f in _newPhotos)
                          _localThumb(f),
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                  if (_uploadingPhotos)
                    const Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text('Envoi des photos...',
                            style: TextStyle(color: Color(0xFFF59E0B), fontSize: 12)),
                      ],
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_photoCount >= maxPhotos || _uploadingPhotos)
                              ? null
                              : () => _addPhotos(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt, size: 16),
                          label: const Text('Camera', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: (_photoCount >= maxPhotos || _uploadingPhotos)
                              ? null
                              : () => _addPhotos(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library, size: 16),
                          label: const Text('Galerie', style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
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
                    _submitting ? 'Enregistrement...' : (_isEdit ? 'Enregistrer les Modifications' : 'CrÃ©er la RÃ©paration'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'La rÃ©paration sera enregistrÃ©e dans le module SAV de PhoneZone.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _serverThumb(RepairPhotoItem photo) {
    return Stack(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF34D399)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.image, color: Color(0xFF34D399), size: 26),
              if (photo.caption.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    photo.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 10),
                  ),
                ),
            ],
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: InkWell(
            onTap: () => _removeServerPhoto(photo),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Color(0xFFBE123C),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
              ),
              child: const Icon(Icons.close, color: Colors.white, size: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _localThumb(File file) {
    return Stack(
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFF59E0B)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.file(file, fit: BoxFit.cover),
        ),
        Positioned(
          right: 0,
          top: 0,
          child: InkWell(
            onTap: () => setState(() => _newPhotos.remove(file)),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Color(0xFFBE123C),
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
              ),
              child: const Icon(Icons.close, color: Colors.white, size: 14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _card(String title, List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: Color(0xFF818CF8),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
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

  Widget _field({
    required TextEditingController controller,
    required String hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    int maxLines = 1,
    Widget? suffixIcon,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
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
