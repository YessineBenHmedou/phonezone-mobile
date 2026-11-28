import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';

class FactureDetailScreen extends StatefulWidget {
  final int factureId;
  const FactureDetailScreen({super.key, required this.factureId});

  @override
  State<FactureDetailScreen> createState() => _FactureDetailScreenState();
}

class _FactureDetailScreenState extends State<FactureDetailScreen> {
  final ApiService _apiService = ApiService();

  FactureDetail? _detail;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
    });
    final detail = await _apiService.fetchFactureDetail(widget.factureId);
    if (!mounted) return;
    setState(() {
      _detail = detail;
      _loading = false;
    });
  }

  String _statutLabel(String s) {
    switch (s) {
      case 'EN_ATTENTE':
        return 'En attente';
      case 'PAYEE':
        return 'Payée';
      case 'PARTIELLE':
        return 'Partiellement payée';
      case 'ANNULEE':
        return 'Annulée';
      default:
        return s;
    }
  }

  Future<void> _pay() async {
    final f = _detail!.facture;
    final amountController = TextEditingController(text: f.remainingAmount.toStringAsFixed(3));
    String? selectedMode = 'ESPÈCES';
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: const Color(0xFF1E293B),
          title: Text(
            'Régler ${f.code}',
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
                    if (value > f.remainingAmount + 0.001) return 'Dépasse le reste à payer';
                    return null;
                  },
                  decoration: _decoration('Montant (DT)'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: selectedMode,
                  dropdownColor: const Color(0xFF0F172A),
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                  iconEnabledColor: const Color(0xFF818CF8),
                  decoration: _decoration('Mode de paiement'),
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
                  decoration: _decoration('Note (optionnel)'),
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
                final res = await _apiService.payInvoice(
                  widget.factureId,
                  amount: amount,
                  mode: selectedMode ?? 'ESPÈCES',
                  note: noteController.text.trim(),
                );
                if (!mounted) return;
                if (res['success'] == true) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Règlement enregistré ✅'),
                      backgroundColor: Color(0xFF065F46),
                    ),
                  );
                  _load();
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

  InputDecoration _decoration(String hint) {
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

  @override
  Widget build(BuildContext context) {
    if (_loading || _detail == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(backgroundColor: const Color(0xFF1E293B), elevation: 0),
        body: const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1))),
      );
    }
    final d = _detail!;
    final f = d.facture;

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Text(
          f.code,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: const Color(0xFF6366F1),
          backgroundColor: const Color(0xFF1E293B),
          onRefresh: _load,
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
                        Expanded(
                          child: Text(
                            f.code,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: f.factureStatut == 'ANNULEE'
                                ? const Color(0xFF7F1D1D)
                                : f.factureStatut == 'PAYEE'
                                    ? const Color(0xFF065F46)
                                    : const Color(0xFF78350F),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            _statutLabel(f.factureStatut),
                            style: TextStyle(
                              color: f.factureStatut == 'ANNULEE'
                                  ? const Color(0xFFFCA5A5)
                                  : f.factureStatut == 'PAYEE'
                                      ? const Color(0xFF6EE7B7)
                                      : const Color(0xFFFDE68A),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _row('Date', appFormatDate(f.date, withTime: true)),
                    if (f.clientName.isNotEmpty) _row('Client', f.clientName),
                    _row('Caissier', f.caissier),
                    if (f.paymentMethod.isNotEmpty) _row('Moyen', f.paymentMethod),
                    const Divider(color: Color(0xFF334155), height: 20),
                    _row('Sous-total', '${f.subtotal.toStringAsFixed(3)} DT'),
                    _row('Remise', '-${f.discount.toStringAsFixed(3)} DT'),
                    _row('Total TTC', '${f.totalWithTva.toStringAsFixed(3)} DT'),
                    _row('Payé', '${f.amountPaid.toStringAsFixed(3)} DT', color: const Color(0xFF34D399)),
                    if (f.hasRemaining)
                      _row('Reste', '${f.remainingAmount.toStringAsFixed(3)} DT', color: const Color(0xFFFBBF24)),
                  ],
                ),
              ),
              if (f.hasRemaining) ...[
                const SizedBox(height: 14),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF10B981),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: _pay,
                    icon: const Icon(Icons.payments_outlined, color: Colors.white, size: 18),
                    label: const Text(
                      'Régler le reste',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Text(
                'Lignes',
                style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              if (d.lines.isEmpty)
                const Text(
                  'Aucune ligne',
                  style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                )
              else
                ...d.lines.map((l) => _lineCard(l)).toList(),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {Color color = const Color(0xFFCBD5E1)}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }

  Widget _lineCard(FactureLine l) {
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
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l.description,
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
                Text(
                  'Qté: ${l.quantity.toStringAsFixed(0)} × ${l.unitPrice.toStringAsFixed(3)} DT${l.discount > 0 ? '  (remise ${l.discount.toStringAsFixed(3)})' : ''}',
                  style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                ),
              ],
            ),
          ),
          Text(
            '${l.subTotal.toStringAsFixed(3)} DT',
            style: const TextStyle(color: Color(0xFF34D399), fontSize: 12, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}