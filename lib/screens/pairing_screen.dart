import 'dart:async';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/api_service.dart';
import 'login_screen.dart';

class PairingScreen extends StatefulWidget {
  const PairingScreen({super.key});

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> with WidgetsBindingObserver {
  final ApiService _apiService = ApiService();
  MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    facing: CameraFacing.back,
  );

  bool _isLoading = false;
  String? _errorMessage;
  bool _scanned = false;

  bool _checkingPermission = true;
  bool _permissionGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkExistingConnection();
    _requestCameraPermission();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && !_permissionGranted && !_checkingPermission) {
      _requestCameraPermission();
    }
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

  void _recreateScanner() {
    try {
      _scannerController.dispose();
    } catch (_) {}

    setState(() {
      _scannerController = MobileScannerController(
        detectionSpeed: DetectionSpeed.normal,
        facing: CameraFacing.back,
      );
      _scanned = false;
    });
  }

  Future<void> _checkExistingConnection() async {
    if (_apiService.isConnected) {
      setState(() => _isLoading = true);
      final ok = await _apiService.ping();
      if (!mounted) return;
      setState(() => _isLoading = false);
      if (ok) {
        _navigateToLogin();
      }
    }
  }

  void _navigateToLogin() {
    try {
      _scannerController.stop();
    } catch (_) {}
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  Future<void> _connect(String rawUrl) async {
    if (_isLoading) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    // Format URL properly if user entered just IP
    String targetUrl = rawUrl.trim();
    if (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://')) {
      if (targetUrl.contains(':')) {
        targetUrl = 'http://$targetUrl';
      } else {
        targetUrl = 'http://$targetUrl:8990';
      }
    }

    final success = await _apiService.testConnection(targetUrl);
    if (!mounted) return;

    if (success) {
      await _apiService.setServerUrl(targetUrl);
      if (mounted) {
        setState(() => _isLoading = false);
        _navigateToLogin();
      }
    } else {
      setState(() {
        _isLoading = false;
        _errorMessage = 'Impossible de joindre le PC sur $targetUrl.\n'
            'Assurez-vous que le PC et le téléphone sont sur le même Wi-Fi.';
        _scanned = false;
      });
    }
  }

  void _onDetect(BarcodeCapture capture) {
    if (_scanned || _isLoading) return;
    for (final barcode in capture.barcodes) {
      final val = barcode.rawValue;
      if (val != null && val.trim().isNotEmpty) {
        _scanned = true;
        _connect(val.trim());
        break;
      }
    }
  }

  void _showManualConnectionDialog() {
    final ipController = TextEditingController(text: _apiService.serverUrl ?? '192.168.1.');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.wifi, color: Color(0xFF818CF8)),
            SizedBox(width: 10),
            Text(
              'Connexion manuelle',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Entrez l\'adresse IP du PC affichée dans PhoneZone :',
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ipController,
              keyboardType: TextInputType.url,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                hintText: 'Ex: 192.168.1.50:8990',
                hintStyle: const TextStyle(color: Color(0xFF64748B)),
                prefixIcon: const Icon(Icons.computer, color: Color(0xFF818CF8)),
                filled: true,
                fillColor: const Color(0xFF0F172A),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF334155)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF4F46E5), width: 2),
                ),
              ),
            ),
          ],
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
              final ip = ipController.text.trim();
              if (ip.isNotEmpty) {
                Navigator.pop(ctx);
                _connect(ip);
              }
            },
            child: const Text('Se connecter', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildScannerStack() {
    if (_checkingPermission) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF6366F1)),
            SizedBox(height: 12),
            Text(
              'Vérification de la caméra...',
              style: TextStyle(color: Colors.white70, fontSize: 13),
            ),
          ],
        ),
      );
    }

    if (!_permissionGranted) {
      return _buildPermissionDenied();
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        MobileScanner(
          controller: _scannerController,
          onDetect: _onDetect,
          fit: BoxFit.cover,
          errorBuilder: (context, error, child) {
            if (error.errorCode == MobileScannerErrorCode.permissionDenied) {
              return _buildPermissionDenied();
            }
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off, color: Colors.white70, size: 40),
                    const SizedBox(height: 10),
                    Text(
                      'Caméra indisponible (${error.errorCode.name})',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                      icon: const Icon(Icons.refresh, size: 18, color: Colors.white),
                      label: const Text('Réessayer', style: TextStyle(color: Colors.white)),
                      onPressed: _recreateScanner,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        // Reticle Overlay
        Container(
          width: 220,
          height: 220,
          decoration: BoxDecoration(
            border: Border.all(
              color: _isLoading ? const Color(0xFFF59E0B) : const Color(0xFF6366F1),
              width: 2.5,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.3),
                blurRadius: 16,
              ),
            ],
          ),
        ),
        Positioned(
          bottom: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: _isLoading ? const Color(0xFFF59E0B) : const Color(0xFF10B981),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _isLoading ? 'Connexion au PC...' : 'Visez le QR code du PC',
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
        if (_isLoading)
          Positioned.fill(
            child: Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Color(0xFF6366F1)),
                    SizedBox(height: 12),
                    Text(
                      'Association du téléphone au PC...',
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildPermissionDenied() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography_outlined, color: Color(0xFF818CF8), size: 48),
            const SizedBox(height: 12),
            const Text(
              'Accès caméra requis',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
            ),
            const SizedBox(height: 6),
            const Text(
              'Autorisez la caméra pour scanner le QR code affiché sur votre PC PhoneZone.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4F46E5),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              icon: const Icon(Icons.camera_alt, color: Colors.white, size: 18),
              label: const Text('Autoriser la caméra',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              onPressed: _requestCameraPermission,
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              icon: const Icon(Icons.settings, size: 16, color: Color(0xFF818CF8)),
              onPressed: openAppSettings,
              label: const Text(
                'Ouvrir les paramètres système',
                style: TextStyle(color: Color(0xFF818CF8)),
              ),
            ),
          ],
        ),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1E293B),
        elevation: 0,
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF4F46E5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 10),
            const Text(
              'PhoneZone Compagnon',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 10),
              const Text(
                'Connexion via QR Code',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Sur le PC PhoneZone, ouvrez la page de connexion et cliquez sur\n'
                '« Se connecter via téléphone » puis scannez le QR code affiché.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),

              if (_errorMessage != null) ...[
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
                          _errorMessage!,
                          style: const TextStyle(color: Color(0xFFFFE4E6), fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
              ],

              // QR Scanner Viewport
              Container(
                height: 340,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFF4F46E5), width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4F46E5).withValues(alpha: 0.2),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: _buildScannerStack(),
                ),
              ),
              const SizedBox(height: 12),

              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.filledTonal(
                    icon: const Icon(Icons.flash_on, color: Colors.white),
                    onPressed: (!_permissionGranted || _isLoading)
                        ? null
                        : () async {
                            try {
                              await _scannerController.toggleTorch();
                            } catch (_) {}
                          },
                    tooltip: 'Lampe torche',
                  ),
                  const SizedBox(width: 12),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.cameraswitch, color: Colors.white),
                    onPressed: (!_permissionGranted || _isLoading)
                        ? null
                        : () async {
                            try {
                              await _scannerController.switchCamera();
                            } catch (_) {}
                          },
                    tooltip: 'Changer de caméra',
                  ),
                  const SizedBox(width: 12),
                  IconButton.filledTonal(
                    icon: const Icon(Icons.refresh, color: Colors.white),
                    onPressed: _recreateScanner,
                    tooltip: 'Redémarrer caméra',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Manual IP fallback button
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF818CF8),
                  side: const BorderSide(color: Color(0xFF4F46E5)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                icon: const Icon(Icons.keyboard, size: 18),
                label: const Text('Entrer l\'adresse IP manuellement'),
                onPressed: _showManualConnectionDialog,
              ),
              const SizedBox(height: 14),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF334155)),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.help_outline, color: Color(0xFF818CF8), size: 20),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Le QR code connecte automatiquement votre téléphone au PC. '
                        'Une fois connecté, vous pourrez vous authentifier avec votre identifiant et mot de passe habituels.',
                        style: TextStyle(color: Color(0xFF94A3B8), fontSize: 12, height: 1.4),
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
}