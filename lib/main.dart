import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const QRDemoApp());
}

class QRDemoApp extends StatelessWidget {
  const QRDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'QR Demo',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
        useMaterial3: true,
      ),
      home: const QRHomePage(),
    );
  }
}

class QRHomePage extends StatefulWidget {
  const QRHomePage({super.key});

  @override
  State<QRHomePage> createState() => _QRHomePageState();
}

class _QRHomePageState extends State<QRHomePage> {
  // NOTE: mobile_scanner >=5 removed old ValueListenables (torchState, etc.).
  // In >=6/7, read state from controller.value (MobileScannerState) and listen
  // by treating the controller as a Listenable (AnimatedBuilder below).
  final MobileScannerController controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [BarcodeFormat.qrCode],
    // autoStart may be ignored in some versions; we ensure start() below.
  );

  String? lastValue;
  String status = 'Point your camera at a QR code';
  bool isPaused = false;

  @override
  void initState() {
    super.initState();
    // Start camera safely (newer versions require manual start; calling start
    // twice can throw, so guard with state flags).
    WidgetsBinding.instance.addPostFrameCallback((_) => _ensureStarted());
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _ensureStarted() async {
    try {
      final s = controller.value; // MobileScannerState
      if (!s.isRunning && !s.isStarting) {
        await controller.start();
      }
      setState(() {
        status = 'Scanning…';
        isPaused = false;
      });
    } on MobileScannerException catch (e) {
      setState(() {
        status = 'Camera error: ${e.errorCode}';
      });
    }
  }

  Future<void> _pause() async {
    await controller.pause();
    setState(() {
      isPaused = true;
      status = 'Paused';
    });
  }

  void _onDetect(BarcodeCapture capture) async {
    if (isPaused) return;
    final value = capture.barcodes.firstOrNull?.rawValue;
    if (value == null || value.isEmpty) return;

    setState(() {
      lastValue = value;
      status = 'Scanned!';
    });

    // Pause after first match to avoid duplicate callbacks.
    await _pause();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('QR Scanner (mobile_scanner)'),
        actions: [
          IconButton(
            tooltip: 'Switch Camera',
            onPressed: () => controller.switchCamera(),
            icon: const Icon(Icons.cameraswitch_rounded),
          ),
          // Listen to controller state for torch button
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              final torch = controller.value.torchState; // on/off/unavailable
              final unavailable = torch == TorchState.unavailable;
              return IconButton(
                tooltip: unavailable
                    ? 'Torch Unavailable'
                    : (torch == TorchState.on ? 'Torch Off' : 'Torch On'),
                onPressed: unavailable ? null : () => controller.toggleTorch(),
                icon: Icon(
                  torch == TorchState.on ? Icons.flash_on : Icons.flash_off,
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                MobileScanner(
                  controller: controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Camera error: $error If on iOS Simulator: camera is not available. Use a physical device or the Web demo.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    );
                  },
                ),
                // Simple scan window overlay
                IgnorePointer(
                  child: Center(
                    child: Container(
                      width: 260,
                      height: 260,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 3),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: const [
                          BoxShadow(color: Colors.black45, blurRadius: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              border: const Border(
                top: BorderSide(width: 0.5, color: Colors.black12),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Status: $status'),
                const SizedBox(height: 6),
                SelectableText(
                  'Last value: ${lastValue ?? '—'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    FilledButton.icon(
                      onPressed: isPaused ? _ensureStarted : null,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('Resume scanning'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _pause,
                      icon: const Icon(Icons.pause),
                      label: const Text('Pause'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await controller.stop();
                        setState(() {
                          isPaused = true;
                          status = 'Stopped';
                        });
                      },
                      icon: const Icon(Icons.stop),
                      label: const Text('Stop'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Tip: Try with a QR that points to https://flutter.dev or any text.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
