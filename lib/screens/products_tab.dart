import 'dart:async';
import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import 'add_product_screen.dart';
import 'login_screen.dart';

class ProductsTab extends StatefulWidget {
  const ProductsTab({super.key});

  @override
  State<ProductsTab> createState() => _ProductsTabState();
}

class _ProductsTabState extends State<ProductsTab> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();

  List<ProductItem> _products = [];
  bool _loading = false;
  bool _searched = false;
  String? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadList();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadList({String query = ''}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final results = await _apiService.searchProducts(query);
    if (!mounted) return;

    if (!_apiService.isLoggedIn) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
      return;
    }

    setState(() {
      _loading = false;
      _searched = true;
      _products = results;
    });
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().isEmpty) {
      _loadList();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _loadList(query: value.trim()));
  }

  Future<void> _openProduct(ProductItem product) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddProductScreen(product: product)),
    );
    if (changed == true && mounted) {
      _loadList(query: _searchController.text.trim());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produit mis à jour ✅'),
          backgroundColor: Color(0xFF065F46),
        ),
      );
    }
  }

  Future<void> _openAddProduct() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
    if (created == true && mounted) {
      _loadList(query: _searchController.text.trim());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Produit ajouté au catalogue ✅'),
          backgroundColor: Color(0xFF065F46),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canAdd = _apiService.currentUser?.isAdmin == true;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: const Color(0xFF4F46E5),
        onPressed: canAdd ? _openAddProduct : null,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text(
          'Ajouter',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Catalogue Produits',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Recherchez un article par nom, code-barres ou référence.',
                    style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onChanged: _onSearchChanged,
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: 'Rechercher un produit...',
                      hintStyle: const TextStyle(color: Color(0xFF64748B)),
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B)),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, color: Color(0xFF64748B), size: 18),
                              onPressed: () {
                                _searchController.clear();
                                _onSearchChanged('');
                              },
                            )
                          : null,
                      filled: true,
                      fillColor: const Color(0xFF1E293B),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
                      ),
                    ),
                  ),
                  if (!canAdd) ...[
                    const SizedBox(height: 10),
                    const Row(
                      children: [
                        Icon(Icons.info_outline, color: Color(0xFFF59E0B), size: 15),
                        SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Seul un administrateur peut ajouter des produits.',
                            style: TextStyle(color: Color(0xFFF59E0B), fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            Expanded(
              child: _buildBody(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1)));
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, color: Color(0xFFF43F5E), size: 36),
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 13)),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                onPressed: () => _loadList(query: _searchController.text.trim()),
                icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
                label: const Text('Réessayer', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ),
      );
    }
    if (_products.isEmpty) {
      return _searched
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.search_off, color: Color(0xFF475569), size: 44),
                    SizedBox(height: 12),
                    Text(
                      'Aucun produit trouvé',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Essayez un autre nom, code-barres ou référence.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          : const Center(
              child: Text(
                'Catalogue vide',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 13),
              ),
            );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 90),
      itemCount: _products.length,
      separatorBuilder: (_, index) => const SizedBox(height: 10),
      itemBuilder: (ctx, index) => _productCard(_products[index]),
    );
  }

  Widget _productCard(ProductItem p) {
    final lowStock = p.stockQuantity <= 5;

    return InkWell(
      onTap: _apiService.currentUser?.isAdmin == true ? () => _openProduct(p) : null,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF334155)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.inventory_2, color: Color(0xFF818CF8), size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    p.category.isNotEmpty
                        ? p.category
                        : (p.barcode != null && p.barcode!.isNotEmpty ? 'Code: ${p.barcode}' : '—'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                  ),
                  if (p.barcode != null && p.barcode!.isNotEmpty && p.category.isNotEmpty)
                    Text(
                      'Code: ${p.barcode}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                    ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: lowStock ? const Color(0xFF7F1D1D) : const Color(0xFF065F46),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              lowStock ? Icons.warning_amber : Icons.check_circle,
                              color: lowStock ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                              size: 12,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Stock: ${p.stockQuantity.toStringAsFixed(0)}',
                              style: TextStyle(
                                color: lowStock ? const Color(0xFFFCA5A5) : const Color(0xFF6EE7B7),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '${p.sellingPrice.toStringAsFixed(3)} DT HT',
                  style: const TextStyle(
                    color: Color(0xFF34D399),
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                if (p.tvaRate > 0) ...[
                  const SizedBox(height: 2),
                  Text(
                    '${p.sellingPriceTtc.toStringAsFixed(3)} TTC (${p.tvaRate.toStringAsFixed(0)}% TVA)',
                    style: const TextStyle(
                      color: Color(0xFF818CF8),
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                    ),
                  ),
                ],
                if (_apiService.currentUser?.isAdmin == true) ...[
                  const SizedBox(height: 4),
                  const Icon(Icons.edit, color: Color(0xFF64748B), size: 14),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}