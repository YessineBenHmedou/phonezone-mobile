import 'package:flutter/material.dart';
import '../models/app_models.dart';
import '../services/api_service.dart';
import 'repair_form_screen.dart';

class RepairDetailScreen extends StatefulWidget {
  final int repairId;
  const RepairDetailScreen({super.key, required this.repairId});

  @override
  State<RepairDetailScreen> createState() => _RepairDetailScreenState();
}

class _RepairDetailScreenState extends State<RepairDetailScreen> {
  final ApiService _apiService = ApiService();

  RepairItem? _repair;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
    });
    final repair = await _apiService.fetchRepair(widget.repairId);
    if (!mounted) return;
    setState(() {
      _repair = repair;
      _loading = false;
    });
  }

  Future<void> _changeStatus() async {
    final r = _repair;
    if (r == null || _busy) return;
    final statuses = [
      ('RECEIVED', 'Reçu'),
      ('IN_REPARATION', 'En réparation'),
      ('READY', 'Prêt à livrer'),
      ('DELIVERED', 'Livré'),
    ];

    final selected = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          'Changer le statut',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        children: statuses
            .map((e) => SimpleDialogOption(
                  onPressed: () => Navigator.of(ctx).pop(e.$1),
                  child: Row(
                    children: [
                      Icon(
                        e.$1 == r.status
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color: e.$1 == r.status
                            ? const Color(0xFF818CF8)
                            : const Color(0xFF64748B),
                        size: 16,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        e.$2,
                        style: TextStyle(
                          color: e.$1 == r.status ? Colors.white : const Color(0xFF94A3B8),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ))
            .toList(),
      ),
    );
    if (selected == null || selected == r.status || !mounted) return;

    setState(() => _busy = true);
    final res = await _apiService.updateRepairStatus(r.id, selected);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      _load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Statut mis à jour ✅'),
          backgroundColor: Color(0xFF065F46),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? 'Erreur de mise à jour'),
          backgroundColor: const Color(0xFF7F1D1D),
        ),
      );
    }
  }

  Future<void> _annul() async {
    final r = _repair;
    if (r == null || r.status == 'ANNULÉ' || _busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        title: const Text(
          'Annuler cette réparation ?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
        ),
        content: const Text(
          'La réparation sera marquée comme annulée.',
          style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Retour', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFBE123C)),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Annuler la réparation', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    final res = await _apiService.annulRepair(r.id);
    if (!mounted) return;
    setState(() => _busy = false);
    if (res['success'] == true) {
      _load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Réparation annulée'),
          backgroundColor: Color(0xFF7F1D1D),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(res['error']?.toString() ?? 'Erreur d\'annulation'),
          backgroundColor: const Color(0xFF7F1D1D),
        ),
      );
    }
  }

  Future<void> _edit() async {
    final r = _repair;
    if (r == null) return;
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RepairFormScreen(repair: r)),
    );
    if (changed == true && mounted) {
      _load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Réparation mise à jour ✅'),
          backgroundColor: Color(0xFF065F46),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _repair == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0F172A),
        appBar: AppBar(backgroundColor: const Color(0xFF1E293B), elevation: 0),
        body: const Center(child: CircularProgressIndicator(color: Color(0xFF6366F1))),
      );
    }
    final r = _repair!;
    final cancelled = r.status == 'ANNULÉ';

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        title: Text(
          r.repairNumber,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        actions: [
          IconButton(
            tooltip: 'Modifier',
            onPressed: _busy ? null : _edit,
            icon: const Icon(Icons.edit, color: Color(0xFF818CF8)),
          ),
        ],
      ),
      body: SafeArea(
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
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: cancelled
                              ? const Color(0xFF7F1D1D)
                              : switch (r.status) {
                                  'DELIVERED' => const Color(0xFF065F46),
                                  _ => const Color(0xFF4F46E5),
                                },
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          cancelled
                              ? 'Annulé'
                              : r.status == 'DELIVERED'
                                  ? r.statusLabel
                                  : r.statusLabel,
                          style: TextStyle(
                            color: cancelled
                                ? const Color(0xFFFCA5A5)
                                : r.status == 'DELIVERED'
                                    ? const Color(0xFF6EE7B7)
                                    : Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Reçu le ${appFormatDate(r.receivedAt, withTime: true)}',
                          style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ],
                  ),
                  const Divider(color: Color(0xFF334155), height: 22),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F172A),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.person, color: Color(0xFF818CF8), size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.customerName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (r.customerPhone.isNotEmpty)
                                Text(
                                  r.customerPhone,
                                  style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _row('Appareil', '${r.deviceBrand} ${r.deviceModel}'),
                  if (r.color.isNotEmpty) _row('Couleur', r.color),
                  if (r.serialNumber.isNotEmpty) _row('Série / IMEI', r.serialNumber),
                  const Divider(color: Color(0xFF334155), height: 22),
                  _row('Panne', r.problemDescription),
                  if (r.diagnosis.isNotEmpty) _row('Diagnostic', r.diagnosis),
                  const Divider(color: Color(0xFF334155), height: 22),
                  if (r.estimatedPrice > 0) _row('Prix estimé', '${r.estimatedPrice.toStringAsFixed(3)} DT'),
                  if (r.estimatedPriceHt > 0) _row('Est. HT', '${r.estimatedPriceHt.toStringAsFixed(3)} DT'),
                  if (r.repairCost > 0) _row('Coût pièces', '${r.repairCost.toStringAsFixed(3)} DT'),
                  if (r.finalPrice > 0) _row('Prix final', '${r.finalPrice.toStringAsFixed(3)} DT'),
                  _row('Acompte', '${r.advancePaid.toStringAsFixed(3)} DT'),
                  if (r.remainingBalance > 0)
                    _row('Reste', '${r.remainingBalance.toStringAsFixed(3)} DT', color: const Color(0xFFFBBF24)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (!cancelled)
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4F46E5),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _busy ? null : _changeStatus,
                        icon: const Icon(Icons.sync, color: Colors.white, size: 18),
                        label: const Text(
                          'Changer statut',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                if (!cancelled && r.status != 'DELIVERED') const SizedBox(width: 10),
                if (!cancelled && r.status != 'DELIVERED')
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFF87171),
                          side: const BorderSide(color: const Color(0xFF7F1D1D)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: _busy ? null : _annul,
                        icon: Icon(
                          _busy ? Icons.hourglass_top : Icons.cancel_outlined,
                          size: 18,
                        ),
                        label: const Text('Annuler', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {Color color = const Color(0xFFCBD5E1)}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}