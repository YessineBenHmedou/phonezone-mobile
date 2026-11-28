import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import 'client_form_screen.dart';
import 'facture_detail_screen.dart';

class ClientDetailScreen extends StatefulWidget {
  final ClientItem client;
  const ClientDetailScreen({super.key, required this.client});

  @override
  State<ClientDetailScreen> createState() => _ClientDetailScreenState();
}

class _ClientDetailScreenState extends State<ClientDetailScreen> {
  final ApiService _apiService = ApiService();

  ClientDetail? _detail;
  List<FactureItem> _factures = [];
  List<CreditMovementItem> _movements = [];
  bool _loadingFactures = true;
  bool _loadingMovements = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    _loadDetail();
    _loadFactures();
    _loadMovements();
  }

  Future<void> _loadDetail() async {
    final detail = await _apiService.fetchClientDetail(widget.client.id);
    if (!mounted) return;
    setState(() {
      _detail = detail;
    });
  }

  Future<void> _loadFactures() async {
    final factures = await _apiService.fetchClientFactures(widget.client.id);
    if (!mounted) return;
    setState(() {
      _factures = factures;
      _loadingFactures = false;
    });
  }

  Future<void> _loadMovements() async {
    final movements = await _apiService.fetchClientMovements(widget.client.id);
    if (!mounted) return;
    setState(() {
      _movements = movements;
      _loadingMovements = false;
    });
  }

  double get _currentCredit =>
      _detail?.currentCredit ?? widget.client.currentCredit;
  double get _maxCredit =>
      _detail?.maxCreditLimit ?? widget.client.maxCreditLimit;
  bool get _overLimit => _detail?.overLimit ?? widget.client.overLimit;

  Future<void> _showPaymentDialog({
    required String title,
    required double maxAmount,
    required Future<Map<String, dynamic>> Function(double amount, String mode, String note) onPay,
  }) async {
    final amountController = TextEditingController(text: maxAmount.toStringAsFixed(3));
    String? selectedMode = 'ESPÈCES';
    final formKey = GlobalKey<FormState>();
    final noteController = TextEditingController();

    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text(
            title,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
          ),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: amountController,
                  autofocus: true,
                  style: const TextStyle(color: Colors.white),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  validator: (v) {
                    final value = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                    if (value == null || value <= 0) return 'Montant invalide';
                    if (value > maxAmount + 0.001) return 'Dépasse le solde restant';
                    return null;
                  },
                  decoration: _dialogDecoration('Montant (DT)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedMode,
                  dropdownColor: const Color(0xFF0F172A),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  iconEnabledColor: const Color(0xFF818CF8),
                  decoration: _dialogDecoration('Mode de paiement'),
                  items: const [
                    DropdownMenuItem(value: 'ESPÈCES', child: Text('Espèces')),
                    DropdownMenuItem(value: 'CARTE', child: Text('Carte bancaire')),
                    DropdownMenuItem(value: 'CHEQUE', child: Text('Chèque')),
                    DropdownMenuItem(value: 'VIREMENT', child: Text('Virement')),
                  ],
                  onChanged: (v) => setDialogState(() => selectedMode = v),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: noteController,
                  style: const TextStyle(color: Colors.white),
                  decoration: _dialogDecoration('Note (optionnel)'),
                  textInputAction: TextInputAction.done,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Annuler', style: TextStyle(color: Color(0xFF94A3B8))),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF10B981)),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final amount = double.parse(amountController.text.trim().replaceAll(',', '.'));
                Navigator.of(ctx).pop(true);
                final res = await onPay(amount, selectedMode ?? 'ESPÈCES', noteController.text.trim());
                if (!mounted) return;
                if (res['success'] == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Règlement enregistré ✅'),
                      backgroundColor: Color(0xFF065F46),
                    ),
                  );
                  _loadAll();
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(res['error']?.toString() ?? 'Règlement impossible'),
                      backgroundColor: const Color(0xFF7F1D1D),
                    ),
                  );
                }
              },
              child: const Text('Régler', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _dialogDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 13),
      filled: true,
      fillColor: const Color(0xFF0F172A),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
    );
  }

  Future<void> _addCredit() async {
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          'Ajouter du crédit',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: amountController,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final value = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                  if (value == null || value <= 0) return 'Montant invalide';
                  return null;
                },
                decoration: _dialogDecoration('Montant du crédit (DT)'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: descriptionController,
                style: const TextStyle(color: Colors.white),
                decoration: _dialogDecoration('Description (optionnel)'),
                textInputAction: TextInputAction.done,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final amount = double.parse(amountController.text.trim().replaceAll(',', '.'));
              Navigator.of(ctx).pop(true);
              if (!mounted) return;
              final res = await _apiService.addDirectCredit(
                widget.client.id,
                amount: amount,
                description: descriptionController.text.trim(),
              );
              if (!mounted) return;
              if (res['success'] == true) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Crédit ajouté ✅'),
                    backgroundColor: Color(0xFF065F46),
                  ),
                );
                _loadAll();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res['error']?.toString() ?? 'Impossible d\'ajouter le crédit'),
                    backgroundColor: const Color(0xFF7F1D1D),
                  ),
                );
              }
            },
            child: const Text('Ajouter', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Future<void> _edit() async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ClientFormScreen(client: widget.client)),
    );
    if (changed == true && mounted) {
      _loadDetail();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Client mis à jour ✅'),
          backgroundColor: Color(0xFF065F46),
        ),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          'Supprimer ce client ?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        content: const Text(
          'Suppression impossible si le client possède des factures ou des mouvements.',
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
    final res = await _apiService.deleteClient(widget.client.id);
    if (!mounted) return;
    if (res['success'] == true) {
      Navigator.of(context).pop(true);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? 'Impossible de supprimer ce client'),
          backgroundColor: const Color(0xFF7F1D1D),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final canWrite = _apiService.currentUser?.isAdmin == true;
    final c = widget.client;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Text(
          c.nom,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          if (canWrite) ...[
            IconButton(
              tooltip: 'Modifier',
              onPressed: _edit,
              icon: const Icon(Icons.edit, color: Color(0xFF818CF8)),
            ),
            IconButton(
              tooltip: 'Supprimer',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline, color: Color(0xFFF87171)),
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFF6366F1),
          backgroundColor: const Color(0xFF1E293B),
          onRefresh: _loadAll,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.person, color: Color(0xFF818CF8), size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            c.nom,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _infoRow(Icons.phone, c.telephone),
                    if (c.cin != null && c.cin!.isNotEmpty)
                      _infoRow(Icons.badge_outlined, 'CIN: ${c.cin}'),
                    const Divider(color: Color(0xFF334155), height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _stat('Crédit actuel', '${_currentCredit.toStringAsFixed(3)} DT',
                            const Color(0xFFFBBF24)),
                        _stat('Plafond', '${_maxCredit.toStringAsFixed(3)} DT',
                            const Color(0xFF94A3B8)),
                        _stat('Dépensé', '${(_detail?.totalSpent ?? 0).toStringAsFixed(3)}',
                            const Color(0xFF34D399)),
                      ],
                    ),
                    if (_overLimit) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF7F1D1D),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFFBE123C)),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.warning_amber, color: Color(0xFFFCA5A5), size: 14),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Dépassement du plafond de crédit !',
                                style: TextStyle(color: Color(0xffFCA5A5), fontSize: 11, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (_currentCredit > 0)
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: () => _showPaymentDialog(
                            title: 'Encaisser le crédit',
                            maxAmount: _currentCredit,
                            onPay: (amount, mode, note) => _apiService.payClientCredit(
                              widget.client.id,
                              amount: amount,
                              mode: mode,
                              note: note,
                            ),
                          ),
                          icon: const Icon(Icons.payments_outlined, color: Colors.white, size: 18),
                          label: const Text(
                            'Encaisser',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                  if (_currentCredit > 0 && canWrite) const SizedBox(width: 10),
                  if (canWrite)
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFF59E0B),
                            side: const BorderSide(color: const Color(0xFFB45309)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onPressed: _addCredit,
                          icon: const Icon(Icons.add_card, size: 18),
                          label: const Text(
                            'Ajouter crédit',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              _sectionTitle('Factures (${_factures.length})'),
              const SizedBox(height: 10),
              if (_loadingFactures)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF6366F1))),
                )
              else if (_factures.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Aucune facture pour ce client',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                )
              else
                ..._factures.map((f) => _factureCard(f)).toList(),
              const SizedBox(height: 20),
              _sectionTitle('Mouvements de crédit (${_movements.length})'),
              const SizedBox(height: 10),
              if (_loadingMovements)
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator(color: Color(0xFF6366F1))),
                )
              else if (_movements.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                    'Aucun mouvement de crédit',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                  ),
                )
              else
                ..._movements.map((m) => _movementCard(m)).toList(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, color: Color(0xFF64748B), size: 14),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(color: Color(0xFFCBD5E1), fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 13,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _sectionTitle(String text) {
    return Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _factureCard(FactureItem f) {
    final remaining = f.hasRemaining;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: InkWell(
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => FactureDetailScreen(factureId: f.id)),
          );
          _loadFactures();
          _loadDetail();
        },
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.receipt_long, color: Color(0xFF818CF8), size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    f.code,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    appFormatDate(f.date),
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Total: ${f.totalWithTva.toStringAsFixed(3)} DT',
                    style: const TextStyle(color: Color(0xFF34D399), fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  if (remaining)
                    Text(
                      'Reste: ${f.remainingAmount.toStringAsFixed(3)} DT',
                      style: const TextStyle(color: Color(0xFFFBBF24), fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                ],
              ),
            ),
            if (remaining) ...[
              const SizedBox(width: 6),
              SizedBox(
                height: 32,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () => _showPaymentDialog(
                    title: 'Régler la facture ${f.code}',
                    maxAmount: f.remainingAmount,
                    onPay: (amount, mode, note) => _apiService.payInvoice(
                      f.id,
                      amount: amount,
                      mode: mode,
                      note: note,
                    ),
                  ),
                  child: const Text(
                    'Régler',
                    style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ] else
              const Icon(Icons.check_circle, color: Color(0xFF34D399), size: 18),
          ],
        ),
      ),
    );
  }

  Widget _movementCard(CreditMovementItem m) {
    final isPayment = m.isPayment;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF334155)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: (isPayment ? const Color(0xFF065F46) : const Color(0xFF7F1D1D))
                  .withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isPayment ? Icons.arrow_downward : Icons.trending_up,
              color: isPayment ? const Color(0xFF34D399) : const Color(0xFFFBBF24),
              size: 14,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  m.type,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                if (m.description.isNotEmpty)
                  Text(
                    m.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                  ),
                Text(
                  appFormatDate(m.date, withTime: true),
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${isPayment ? '-' : '+'}${m.amount.toStringAsFixed(3)} DT',
                style: TextStyle(
                  color: isPayment ? const Color(0xFF34D399) : const Color(0xFFFBBF24),
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                'Solde: ${m.balanceAfter.toStringAsFixed(3)}',
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 10),
              ),
            ],
          ),
        ],
      ),
    );
  }
}