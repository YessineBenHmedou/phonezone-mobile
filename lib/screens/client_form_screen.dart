import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';

class ClientFormScreen extends StatefulWidget {
  final ClientItem? client;
  const ClientFormScreen({super.key, this.client});

  @override
  State<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends State<ClientFormScreen> {
  final ApiService _apiService = ApiService();
  final _formKey = GlobalKey<FormState>();

  final _nomController = TextEditingController();
  final _telephoneController = TextEditingController();
  final _cinController = TextEditingController();
  final _emailController = TextEditingController();
  final _maxCreditController = TextEditingController();

  bool _submitting = false;
  String? _error;

  bool get _isEdit => widget.client != null;

  @override
  void initState() {
    super.initState();
    final c = widget.client;
    if (c != null) {
      _nomController.text = c.nom;
      _telephoneController.text = c.telephone;
      _cinController.text = c.cin ?? '';
      _maxCreditController.text = c.maxCreditLimit.toStringAsFixed(3);
    }
  }

  @override
  void dispose() {
    _nomController.dispose();
    _telephoneController.dispose();
    _cinController.dispose();
    _emailController.dispose();
    _maxCreditController.dispose();
    super.dispose();
  }

  double? _parse(String text) {
    final clean = text.trim().replaceAll(',', '.');
    if (clean.isEmpty) return null;
    return double.tryParse(clean);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final nom = _nomController.text.trim();
    final telephone = _telephoneController.text.trim();
    final maxCredit = _parse(_maxCreditController.text) ?? 0;

    Map<String, dynamic> result;
    if (_isEdit) {
      result = await _apiService.updateClient(
        widget.client!.id,
        nom: nom,
        telephone: telephone,
        cin: _cinController.text.trim(),
        maxCreditLimit: maxCredit,
      );
    } else {
      result = await _apiService.createClient(
        nom: nom,
        telephone: telephone,
        cin: _cinController.text.trim(),
        email: _emailController.text.trim(),
        maxCreditLimit: maxCredit,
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
    final canWrite = _apiService.currentUser?.isAdmin == true;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Text(
          _isEdit ? 'Modifier le Client' : 'Nouveau Client',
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
                    _label('Nom complet *'),
                    _field(
                      controller: _nomController,
                      hint: 'Ex: Ahmed Ben Salah',
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Le nom est obligatoire' : null,
                    ),
                    const SizedBox(height: 16),
                    _label('TÃ©lÃ©phone *'),
                    _field(
                      controller: _telephoneController,
                      hint: 'Ex: 22 123 456',
                      keyboardType: TextInputType.phone,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Le tÃ©lÃ©phone est obligatoire' : null,
                    ),
                    const SizedBox(height: 16),
                    _label('CIN'),
                    _field(
                      controller: _cinController,
                      hint: 'Ex: 09876543',
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                    ),
                    if (!_isEdit) ...[
                      const SizedBox(height: 16),
                      _label('Email'),
                      _field(
                        controller: _emailController,
                        hint: 'Ex: ahmed@mail.com',
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ],
                    const SizedBox(height: 16),
                    _label('Plafond de crÃ©dit (DT)'),
                    _field(
                      controller: _maxCreditController,
                      hint: 'Ex: 500.000',
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    ),
                    if (_isEdit)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'CrÃ©dit actuel : les rÃ¨glements se font depuis la fiche client.',
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 11),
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
                    if (canWrite)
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
                            _submitting ? 'Enregistrement...' : 'Enregistrer le Client',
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

  Widget _field({
    required TextEditingController controller,
    required String hint,
    String? Function(String?)? validator,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      style: const TextStyle(color: Colors.white, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
        filled: true,
        fillColor: const Color(0xFF0F172A),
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
