import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';

class CategoryFormScreen extends StatefulWidget {
  final CategoryItem? category;
  const CategoryFormScreen({super.key, this.category});

  @override
  State<CategoryFormScreen> createState() => _CategoryFormScreenState();
}

class _CategoryFormScreenState extends State<CategoryFormScreen> {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  bool _submitting = false;
  bool _deleting = false;
  String? _error;
  String? _photoPath;
  File? _pendingPhoto;

  bool get _isEdit => widget.category != null;

  @override
  void initState() {
    super.initState();
    final c = widget.category;
    if (c != null) {
      _nameController.text = c.name;
      _descriptionController.text = c.description ?? '';
      _photoPath = c.imagePath;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        imageQuality: 92,
        maxWidth: 1920,
        maxHeight: 1920,
      );
      if (photo != null && mounted) {
        setState(() {
          _pendingPhoto = File(photo.path);
          _photoPath = null;
        });
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'accÃ©der Ã  la camÃ©ra')),
        );
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_submitting) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    String? photoPath = _photoPath;
    if (_pendingPhoto != null) {
      photoPath = await _apiService.uploadProductPhoto(_pendingPhoto!);
    }

    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();

    Map<String, dynamic> result;
    if (_isEdit) {
      result = await _apiService.updateCategory(
        widget.category!.id,
        name: name,
        description: description,
        imagePath: photoPath,
      );
    } else {
      result = await _apiService.createCategory(name: name, description: description);
      if (result['success'] == true && photoPath != null) {
        final created = result['category'];
        final id = (created is Map && created['id'] is num) ? (created['id'] as num).toInt() : null;
        if (id != null) {
          result = await _apiService.updateCategory(id, name: name, description: description, imagePath: photoPath);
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

  Future<void> _deleteCategory() async {
    if (_deleting) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          'Supprimer cette catÃ©gorie ?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        content: const Text(
          'Les produits existants de la catÃ©gorie ne seront pas supprimÃ©s.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFBE123C)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _deleting = true;
      _error = null;
    });
    final result = await _apiService.deleteCategory(widget.category!.id);
    if (!mounted) return;
    setState(() => _deleting = false);
    if (result['success'] == true) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() => _error = result['error']?.toString() ?? 'Impossible de supprimer cette catÃ©gorie');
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
          _isEdit ? 'Modifier la CatÃ©gorie' : 'Nouvelle CatÃ©gorie',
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
                    _label('Nom de la catÃ©gorie *'),
                    TextFormField(
                      controller: _nameController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Le nom est obligatoire' : null,
                      decoration: _decoration('Ex: Chargeurs'),
                    ),
                    const SizedBox(height: 16),
                    _label('Description'),
                    TextFormField(
                      controller: _descriptionController,
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      maxLines: 3,
                      decoration: _decoration('Description de la catÃ©gorie (optionnel)'),
                    ),
                    const SizedBox(height: 16),
                    _label('Photo de la catÃ©gorie'),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F172A),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          if (_pendingPhoto != null)
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                _pendingPhoto!,
                                width: 46,
                                height: 46,
                                fit: BoxFit.cover,
                              ),
                            )
                          else
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: _photoPath != null
                                    ? const Color(0xFF065F46).withValues(alpha: 0.4)
                                    : const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: _photoPath != null
                                      ? const Color(0xFF059669)
                                      : const Color(0xFF334155),
                                ),
                              ),
                              child: Icon(
                                _photoPath != null ? Icons.check : Icons.image_not_supported_outlined,
                                color: _photoPath != null ? const Color(0xFF34D399) : const Color(0xFF475569),
                                size: 20,
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _pendingPhoto != null
                                  ? 'Photo prÃªte Ã  Ãªtre envoyÃ©e'
                                  : (_photoPath != null ? 'Photo enregistrÃ©e' : 'Aucune photo attachÃ©e'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: 'Prendre une photo',
                            onPressed: _submitting ? null : () => _pickPhoto(ImageSource.camera),
                            icon: const Icon(Icons.camera_alt, color: Color(0xFF818CF8)),
                          ),
                          IconButton(
                            tooltip: 'Galerie',
                            onPressed: _submitting ? null : () => _pickPhoto(ImageSource.gallery),
                            icon: const Icon(Icons.photo_library, color: Color(0xFF818CF8)),
                          ),
                          if (_photoPath != null || _pendingPhoto != null)
                            IconButton(
                              tooltip: 'Retirer la photo',
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() {
                                        _photoPath = null;
                                        _pendingPhoto = null;
                                      }),
                              icon: const Icon(Icons.close, color: Color(0xFFF43F5E), size: 18),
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
                    if (canWrite)
                      SizedBox(
                        height: 50,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4F46E5),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: (_submitting || _deleting) ? null : _submit,
                          icon: _submitting
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                )
                              : const Icon(Icons.check, color: Colors.white),
                          label: Text(
                            _submitting ? 'Enregistrement...' : (_isEdit ? 'Enregistrer les Modifications' : 'CrÃ©er la CatÃ©gorie'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    if (_isEdit && canWrite) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFF87171),
                            side: const BorderSide(color: const Color(0xFF7F1D1D)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _deleting ? null : _deleteCategory,
                          icon: _deleting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(color: Color(0xFFF87171), strokeWidth: 2),
                                )
                              : const Icon(Icons.delete_outline, size: 18),
                          label: const Text('Supprimer la CatÃ©gorie'),
                        ),
                      ),
                    ],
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

  InputDecoration _decoration(String hint) {
    return InputDecoration(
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
    );
  }
}
