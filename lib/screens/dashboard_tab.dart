import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import 'categories_tab.dart';
import 'clients_tab.dart';
import 'factures_tab.dart';
import 'login_screen.dart';
import 'phones_tab.dart';
import 'products_tab.dart';
import 'repairs_tab.dart';

class DashboardTab extends StatefulWidget {
  const DashboardTab({super.key});

  @override
  State<DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<DashboardTab> {
  final ApiService _apiService = ApiService();

  DashboardSummary? _summary;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    final summary = await _apiService.fetchDashboard();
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
      if (summary != null) {
        _summary = summary;
      } else {
        _error = 'Impossible de charger les statistiques. Vérifiez la connexion au PC.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: const Color(0xFF818CF8),
          backgroundColor: const Color(0xFF1E293B),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Bienvenue 👋',
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _apiService.currentUser?.fullName.isNotEmpty == true
                              ? _apiService.currentUser!.fullName
                              : 'Opérateur',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _loading ? null : _load,
                    tooltip: 'Actualiser',
                    icon: const Icon(Icons.refresh, color: Color(0xFF818CF8)),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Tableau de bord en temps réel',
                style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
              ),
              const SizedBox(height: 18),

              if (_loading)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 60),
                  child: Center(
                    child: CircularProgressIndicator(color: Color(0xFF6366F1)),
                  ),
                )
              else if (_error != null)
                _buildError()
              else if (_summary != null)
                Column(
                  children: [
                    _statCard(
                      icon: Icons.point_of_sale,
                      color: const Color(0xFF10B981),
                      label: 'Ventes du jour',
                      value: '${_formatMoney(_summary!.salesToday)} DT',
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _statCard(
                            icon: Icons.receipt_long,
                            color: const Color(0xFF818CF8),
                            label: 'Opérations',
                            value: '${_summary!.transactionsToday}',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _statCard(
                            icon: Icons.inventory_2,
                            color: const Color(0xFFF59E0B),
                            label: 'Produits',
                            value: '${_summary!.totalProducts}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _statCard(
                            icon: Icons.warning_amber,
                            color: _summary!.lowStockCount > 0 ? const Color(0xFFEF4444) : const Color(0xFF10B981),
                            label: 'Alertes stock',
                            value: '${_summary!.lowStockCount}',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _statCard(
                            icon: Icons.build_circle,
                            color: const Color(0xFFF43F5E),
                            label: 'SAV en cours',
                            value: '${_summary!.activeRepairs}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: _statCard(
                            icon: Icons.phone_android,
                            color: const Color(0xFF34D399),
                            label: 'Téléphones en stock',
                            value: '${_summary!.phonesInStock}',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _statCard(
                            icon: Icons.wifi,
                            color: const Color(0xFF60A5FA),
                            label: 'Connexion PC',
                            value: 'En ligne',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _infoBanner(),
                    const SizedBox(height: 20),
                    const Text(
                      'Modules',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Gérez le catalogue, les clients, les crédits, les factures et le SAV.',
                      style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                    ),
                    const SizedBox(height: 14),
                    GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 1.45,
                      children: [
                        _moduleTile(
                          icon: Icons.people,
                          color: const Color(0xFF60A5FA),
                          label: 'Clients & Crédits',
                          onTap: () => _openModule(const ClientsTab(), 'Clients & Crédits'),
                        ),
                        _moduleTile(
                          icon: Icons.receipt_long,
                          color: const Color(0xFF10B981),
                          label: 'Factures',
                          onTap: () => _openModule(const FacturesTab(), 'Factures'),
                        ),
                        _moduleTile(
                          icon: Icons.build_circle,
                          color: const Color(0xFFF43F5E),
                          label: 'SAV / Réparations',
                          onTap: () => _openModule(const RepairsTab(), 'SAV - Réparations'),
                        ),
                        _moduleTile(
                          icon: Icons.smartphone,
                          color: const Color(0xFF34D399),
                          label: 'Téléphones',
                          onTap: () => _openModule(const PhonesTab(), 'Téléphones Occase'),
                        ),
                        _moduleTile(
                          icon: Icons.category,
                          color: const Color(0xFFF59E0B),
                          label: 'Catégories',
                          onTap: () => _openModule(const CategoriesTab(), 'Catégories'),
                        ),
                        _moduleTile(
                          icon: Icons.inventory_2,
                          color: const Color(0xFF818CF8),
                          label: 'Produits',
                          onTap: () => _openModule(const ProductsTab(), 'Catalogue Produits'),
                        ),
                      ],
                    ),
                  ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF4C1D24),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFBE123C)),
      ),
      child: Column(
        children: [
          const Icon(Icons.cloud_off, color: Color(0xFFF43F5E), size: 32),
          const SizedBox(height: 10),
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFFFFE4E6), fontSize: 13),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: _load,
            icon: const Icon(Icons.refresh, color: Colors.white, size: 18),
            label: const Text('Réessayer', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  void _openModule(Widget tab, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: const Color(0xFF0F172A),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1E293B),
            elevation: 0,
            title: Text(
              title,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          body: tab,
        ),
      ),
    );
  }

  Widget _moduleTile({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF334155)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const Spacer(),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: Color(0xFF818CF8), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Les statistiques proviennent du PC PhoneZone en temps réel. '
              'Utilisez l\'onglet Produits pour rechercher ou ajouter des articles.',
              style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  String _formatMoney(double value) {
    return value.toStringAsFixed(3);
  }
}