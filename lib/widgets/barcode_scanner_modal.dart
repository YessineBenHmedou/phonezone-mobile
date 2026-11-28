import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

class BarcodeScannerModal extends StatefulWidget {
  final String title;
  const BarcodeScannerModal({super.key, this.title = 'Scanner le code-barres / IMEI'});

  static Future<String?> scan(BuildContext context, {String title = 'Scanner le code-barres / IMEI'}) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BarcodeScannerModal(title: title),
    );
  }

  @override
  State<BarcodeScannerModal> createState() => _BarcodeScannerModalState();
}

class _BarcodeScannerModalState extends State<BarcodeScannerModal> with WidgetsBindingObserver {
  MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    facing: CameraFacing.back,
  );

  bool _checkingPermission = true;
  bool _permissionGranted = false;
  bool _scanned = false;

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
      _controller.dispose();
    } catch (_) {}

    setState(() {
      _controller = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
      );
      _scanned = false;
    });
  }

  Future<void> _requestCameraPermission() async {
    if (!mounted) return;
    setState(() => _checkingPermission = true);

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

  void _onDetect(BarcodeCapture capture) {
    if (_scanned) return;
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue?.trim();
      if (code != null && code.isNotEmpty) {
        _scanned = true;
        try {
          _controller.stop();
        } catch (_) {}
        Navigator.of(context).pop(code);
        break;
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    try {
      _controller.dispose();
    } catch (_) {}
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.75;

    return Container(
      height: height,
      decoration: const BoxDecoration(
        color: Color(0xFF1E293B),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Drag handle & Header
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 8),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF475569),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.qr_code_scanner, color: Color(0xFF818CF8)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(color: Color(0xFF334155), height: 1),

          // Camera Viewport
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (_checkingPermission)
                  const Center(
                    child: CircularProgressIndicator(color: Color(0xFF6366F1)),
                  )
                else if (!_permissionGranted)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.no_photography_outlined, color: Color(0xFF818CF8), size: 40),
                          const SizedBox(height: 12),
                          const Text(
                            'Caméra désactivée',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                            onPressed: _requestCameraPermission,
                            child: const Text('Autoriser la caméra', style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  MobileScanner(
                    controller: _controller,
                    onDetect: _onDetect,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, child) {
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
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF4F46E5)),
                              onPressed: _recreateScanner,
                              child: const Text('Réessayer', style: TextStyle(color: Colors.white)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                // Reticle
                if (_permissionGranted && !_checkingPermission)
                  Container(
                    width: 250,
                    height: 160,
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFF6366F1), width: 2.5),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6366F1).withValues(alpha: 0.25),
                          blurRadius: 16,
                        ),
                      ],
                    ),
                  ),

                // Bottom Controls
                if (_permissionGranted && !_checkingPermission)
                  Positioned(
                    bottom: 20,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton.filledTonal(
                          icon: const Icon(Icons.flash_on, color: Colors.white),
                          onPressed: () async {
                            try {
                              await _controller.toggleTorch();
                            } catch (_) {}
                          },
                          tooltip: 'Lampe',
                        ),
                        const SizedBox(width: 16),
                        IconButton.filledTonal(
                          icon: const Icon(Icons.cameraswitch, color: Colors.white),
                          onPressed: () async {
                            try {
                              await _controller.switchCamera();
                            } catch (_) {}
                          },
                          tooltip: 'Changer',
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
