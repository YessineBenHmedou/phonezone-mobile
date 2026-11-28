import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/scan_response.dart';
import '../services/api_service.dart';

class BarcodeScannerTab extends StatefulWidget {
  final bool isActive;
  const BarcodeScannerTab({super.key, this.isActive = true});

  @override
  State<BarcodeScannerTab> createState() => _BarcodeScannerTabState();
}

class _BarcodeScannerTabState extends State<BarcodeScannerTab> with WidgetsBindingObserver {
  final ApiService _apiService = ApiService();
  MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
  );

  ScanResponse? _lastScan;
  bool _isSending = false;
  DateTime _lastScanTime = DateTime.now().subtract(const Duration(seconds: 10));

  final List<ScanResponse> _scanHistory = [];

  bool _checkingPermission = true;
  bool _permissionGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _requestCameraPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && !_permissionGranted && !_checkingPermission) {
      _requestCameraPermission();
    }
  }

  void _recreateScanner() {
    try {
      _scannerController.dispose();
    } catch (_) {}

    setState(() {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
      );
    });
  }

  Future<void> _requestCameraPermission() async {
    if (!mounted) return;
    setState(() {
      _checkingPermission = true;
    });

    var status = await Permission.camera.status;
    if (!status.isGranted) {
      status = await Permission.camera.request();
    }

    if (!mounted) return;
    setState(() {
      _checkingPermission = false;
      _permissionGranted = status.isGranted;
    });
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    final now = DateTime.now();
    if (now.difference(_lastScanTime).inMilliseconds < 1200 || _isSending) {
      return;
    }

    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code != null && code.isNotEmpty) {
        // Ignore pairing QR codes (URLs) — they are not product barcodes
        final lower = code.toLowerCase();
        if (lower.startsWith('http://') ||
            lower.startsWith('https://') ||
            lower.contains(':8990')) {
          continue;
        }
        _lastScanTime = now;
        _processScan(code);
        break;
      }
    }
  }

  Future<void> _processScan(String code) async {
    setState(() {
      _isSending = true;
    });

    final response = await _apiService.sendScan(code);

    if (mounted) {
      setState(() {
        _isSending = false;
        if (response != null) {
          _lastScan = response;
          _scanHistory.insert(0, response);
          if (_scanHistory.length > 20) {
            _scanHistory.removeLast();
          }
        }
      });
    }
  }

  void _showManualEntryDialog() {
    final textController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text(
          'Saisie manuelle code-barres / IMEI',
          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: textController,
          autofocus: true,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Code EAN, IMEI ou N° SAV...',
            hintStyle: const TextStyle(color: Color(0xFF64748B)),
            filled: true,
            fillColor: const Color(0xFF0F172A),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4F46E5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              final code = textController.text.trim();
              if (code.isNotEmpty) {
                Navigator.pop(ctx);
                _processScan(code);
              }
            },
            child: const Text('Envoyer au PC', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    try {
      _scannerController.dispose();
    } catch (_) {}
    super.dispose();
  }

  Widget _buildCameraPreview() {
    if (!widget.isActive) {
      return Container(
        color: Colors.black,
        alignment: Alignment.center,
        child: const Text('Caméra en pause', style: TextStyle(color: Color(0xFF64748B))),
      );
    }

    if (_checkingPermission) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF6366F1)),
            SizedBox(height: 10),
            Text(
              'Initialisation de la caméra...',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ],
        ),
      );
    }

    if (!_permissionGranted) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography_outlined, color: Color(0xFF818CF8), size: 44),
              const SizedBox(height: 10),
              const Text(
                'Caméra désactivée',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 6),
              const Text(
                'Autorisez la caméra pour scanner les codes-barres.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12),
              ),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                icon: const Icon(Icons.camera_alt, color: Colors.white, size: 18),
                label: const Text('Autoriser la caméra', style: TextStyle(color: Colors.white)),
                onPressed: _requestCameraPermission,
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: openAppSettings,
                child: const Text('Ouvrir les paramètres système', style: TextStyle(color: Color(0xFF818CF8))),
              ),
            ],
          ),
        ),
      );
    }

    return MobileScanner(
      controller: _scannerController,
      onDetect: _onBarcodeDetect,
      fit: BoxFit.cover,
      errorBuilder: (context, error, child) {
        if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
          return const Center(
            child: Text('Permission caméra refusée', style: TextStyle(color: Colors.white70)),
          );
        }
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.videocam_off, color: Colors.white70, size: 36),
              const SizedBox(height: 8),
              Text(
                'Caméra indisponible (${error.errorCode.name})',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              const SizedBox(height: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                icon: const Icon(Icons.refresh, size: 16, color: Colors.white),
                label: const Text('Réessayer', style: TextStyle(color: Colors.white)),
                onPressed: _recreateScanner,
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Column(
          children: [
            // Top Camera Viewport with Overlay
            Expanded(
              flex: 5,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(child: _buildCameraPreview()),
                  // Viewfinder Frame
                  if (_permissionGranted && !_checkingPermission && widget.isActive)
                    Container(
                      width: 260,
                      height: 160,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: _isSending ? const Color(0xFF10B981) : const Color(0xFF6366F1),
                          width: 2.5,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [
                          BoxShadow(
                            color: (_isSending ? const Color(0xFF10B981) : const Color(0xFF6366F1))
                                .withValues(alpha: 0.3),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                    ),
                  // Scan Instruction Banner
                  if (_permissionGranted && !_checkingPermission && widget.isActive)
                    Positioned(
                      top: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: _isSending ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _isSending ? 'Transmission au PC...' : 'Visez le code-barres / QR',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  // Camera Controls
                  if (widget.isActive)
                    Positioned(
                      bottom: 12,
                      right: 12,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildCircleButton(
                            icon: Icons.keyboard,
                            onTap: _showManualEntryDialog,
                            tooltip: 'Saisie manuelle',
                          ),
                          const SizedBox(width: 8),
                          _buildCircleButton(
                            icon: Icons.flash_on,
                            onTap: (!_permissionGranted)
                                ? _requestCameraPermission
                                : () async {
                                    try {
                                      await _scannerController.toggleTorch();
                                    } catch (_) {}
                                  },
                            tooltip: 'Lampe torche',
                          ),
                          const SizedBox(width: 8),
                          _buildCircleButton(
                            icon: Icons.cameraswitch,
                            onTap: (!_permissionGranted)
                                ? _requestCameraPermission
                                : () async {
                                    try {
                                      await _scannerController.switchCamera();
                                    } catch (_) {}
                                  },
                            tooltip: 'Changer de caméra',
                          ),
                          const SizedBox(width: 8),
                          _buildCircleButton(
                            icon: Icons.refresh,
                            onTap: _recreateScanner,
                            tooltip: 'Redémarrer caméra',
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // Bottom Results & History Panel
            Expanded(
              flex: 4,
              child: Container(
                width: double.infinity,
                decoration: const BoxDecoration(
                  color: Color(0xFF1E293B),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  boxShadow: [
                    BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -4)),
                  ],
                ),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'DERNIER ARTICLE SCANNÉ',
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                        if (_lastScan != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: _lastScan!.found
                                  ? const Color(0xFF065F46)
                                  : const Color(0xFF7F1D1D),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              _lastScan!.found ? '✔ Transmis au PC' : 'Non trouvé',
                              style: TextStyle(
                                color: _lastScan!.found ? const Color(0xFF6EE7B7) : const Color(0xFFFCA5A5),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Last Scan Card
                    if (_lastScan != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: _lastScan!.found ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                            width: 1.2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF1E293B),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                _lastScan!.type == 'PHONE'
                                    ? Icons.phone_android
                                    : (_lastScan!.type == 'REPAIR' ? Icons.build : Icons.inventory_2),
                                color: const Color(0xFF818CF8),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _lastScan!.name.isNotEmpty ? _lastScan!.name : _lastScan!.code,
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
                                    'Code: ${_lastScan!.code}  ·  Stock: ${_lastScan!.stock.toStringAsFixed(0)}',
                                    style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 11),
                                  ),
                                ],
                              ),
                            ),
                            if (_lastScan!.price > 0)
                              Text(
                                '${_lastScan!.price.toStringAsFixed(3)} DT',
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14,
                                ),
                              ),
                          ],
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.all(14),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFF334155)),
                        ),
                        child: const Text(
                          'Aucun scan pour le moment.\nVisez un code-barres pour l\'ajouter au panier.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF64748B), fontSize: 12),
                        ),
                      ),

                    const SizedBox(height: 10),
                    const Text(
                      'HISTORIQUE DE LA SESSION',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),

                    // Recent items list
                    Expanded(
                      child: _scanHistory.isEmpty
                          ? const Center(
                              child: Text(
                                'Historique vide',
                                style: TextStyle(color: Color(0xFF475569), fontSize: 11),
                              ),
                            )
                          : ListView.separated(
                              itemCount: _scanHistory.length,
                              separatorBuilder: (_, index) => const Divider(color: Color(0xFF334155), height: 1),
                              itemBuilder: (ctx, index) {
                                final item = _scanHistory[index];
                                return Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    children: [
                                      Text(
                                        '#${index + 1}',
                                        style: const TextStyle(color: Color(0xFF64748B), fontSize: 11),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          item.name.isNotEmpty ? item.name : item.code,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(color: Color(0xFFE2E8F0), fontSize: 12),
                                        ),
                                      ),
                                      if (item.price > 0)
                                        Text(
                                          '${item.price.toStringAsFixed(3)} DT',
                                          style: const TextStyle(
                                            color: Color(0xFF94A3B8),
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCircleButton({
    required IconData icon,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        shape: BoxShape.circle,
      ),
      child: IconButton(
        icon: Icon(icon, color: Colors.white, size: 20),
        onPressed: onTap,
        tooltip: tooltip,
      ),
    );
  }
}
