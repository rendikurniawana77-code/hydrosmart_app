import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../providers/role_provider.dart';

const _green = Color(
  0xFF059669,
);
const _blue = Color(
  0xFF0284C7,
);
const _ink = Color(
  0xFF1E293B,
);

/// Layar awal: pilih masuk sebagai Admin (PIN) atau Penampil (scan QR).
class RoleGateScreen
    extends
        StatelessWidget {
  const RoleGateScreen({
    super.key,
  });

  Future<
    void
  >
  _askAdminPin(
    BuildContext context,
  ) async {
    final role = context
        .read<
          RoleProvider
        >();
    final controller = TextEditingController();
    String? error;

    await showDialog<
      void
    >(
      context: context,
      builder:
          (
            dialogContext,
          ) => StatefulBuilder(
            builder:
                (
                  context,
                  setState,
                ) => AlertDialog(
                  title: const Text(
                    'Masuk sebagai Admin',
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: controller,
                        autofocus: true,
                        obscureText: true,
                        keyboardType: TextInputType.number,
                        maxLength: 6,
                        decoration: InputDecoration(
                          labelText: 'PIN Admin',
                          errorText: error,
                          counterText: '',
                        ),
                        onSubmitted:
                            (
                              _,
                            ) {
                              if (role.loginAdmin(
                                controller.text,
                              )) {
                                Navigator.pop(
                                  dialogContext,
                                );
                              } else {
                                setState(
                                  () => error = 'PIN salah',
                                );
                              }
                            },
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(
                        dialogContext,
                      ),
                      child: const Text(
                        'Batal',
                      ),
                    ),
                    FilledButton(
                      onPressed: () {
                        if (role.loginAdmin(
                          controller.text,
                        )) {
                          Navigator.pop(
                            dialogContext,
                          );
                        } else {
                          setState(
                            () => error = 'PIN salah',
                          );
                        }
                      },
                      child: const Text(
                        'Masuk',
                      ),
                    ),
                  ],
                ),
          ),
    );
    controller.dispose();
  }

  void _openViewerScanner(
    BuildContext context,
  ) {
    Navigator.of(
      context,
    ).push(
      MaterialPageRoute<
        void
      >(
        builder:
            (
              _,
            ) => const ViewerQrScanScreen(),
      ),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(
              24,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 420,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(
                    Icons.eco,
                    size: 64,
                    color: _green,
                  ),
                  const SizedBox(
                    height: 12,
                  ),
                  const Text(
                    'HydroSmart',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(
                    height: 6,
                  ),
                  Text(
                    'Pilih cara masuk',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(
                    height: 28,
                  ),
                  _RoleCard(
                    icon: Icons.admin_panel_settings,
                    color: _green,
                    title: 'Masuk sebagai Admin',
                    subtitle: 'Akses penuh: kontrol pompa, siklus tanam, ambang batas, kalibrasi. Memakai PIN.',
                    onTap: () => _askAdminPin(
                      context,
                    ),
                  ),
                  const SizedBox(
                    height: 14,
                  ),
                  _RoleCard(
                    icon: Icons.qr_code_scanner,
                    color: _blue,
                    title: 'Masuk sebagai Penampil',
                    subtitle: 'Hanya melihat data. Pindai QR Penampil yang diberikan Admin.',
                    onTap: () => _openViewerScanner(
                      context,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleCard
    extends
        StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(
        16,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(
          16,
        ),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(
            16,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(
              16,
            ),
            border: Border.all(
              color: color.withValues(
                alpha: 0.35,
              ),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: 0.12,
                  ),
                  borderRadius: BorderRadius.circular(
                    12,
                  ),
                ),
                child: Icon(
                  icon,
                  color: color,
                ),
              ),
              const SizedBox(
                width: 14,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: color,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Layar pemindai QR Penampil.
class ViewerQrScanScreen
    extends
        StatefulWidget {
  const ViewerQrScanScreen({
    super.key,
  });

  @override
  State<
    ViewerQrScanScreen
  >
  createState() => _ViewerQrScanScreenState();
}

class _ViewerQrScanScreenState
    extends
        State<
          ViewerQrScanScreen
        > {
  final MobileScannerController _camera = MobileScannerController(
    formats: const [
      BarcodeFormat.qrCode,
    ],
  );

  String? _error;
  bool _done = false;
  DateTime _lastTry = DateTime.fromMillisecondsSinceEpoch(
    0,
  );

  void _onDetect(
    BarcodeCapture capture,
  ) {
    if (_done) return;
    if (DateTime.now().difference(
          _lastTry,
        ) <
        const Duration(
          seconds: 2,
        )) {
      return;
    }
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw ==
              null ||
          raw.isEmpty)
        continue;
      _lastTry = DateTime.now();

      final err = context
          .read<
            RoleProvider
          >()
          .loginViewerWithQr(
            raw,
          );
      if (err ==
          null) {
        _done = true;
        if (mounted)
          Navigator.of(
            context,
          ).pop();
      } else if (mounted) {
        setState(
          () => _error = err,
        );
      }
      return;
    }
  }

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Pindai QR Penampil',
        ),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _camera,
            onDetect: _onDetect,
            errorBuilder:
                (
                  context,
                  error,
                ) {
                  final denied =
                      error.errorCode ==
                      MobileScannerErrorCode.permissionDenied;
                  return Container(
                    color: Colors.black,
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(
                      24,
                    ),
                    child: Text(
                      denied
                          ? 'Izin kamera ditolak. Aktifkan izin kamera di pengaturan HP.'
                          : 'Pemindai QR tidak tersedia di perangkat ini.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                      ),
                    ),
                  );
                },
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.white,
                  width: 3,
                ),
                borderRadius: BorderRadius.circular(
                  20,
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 32,
            child: Container(
              padding: const EdgeInsets.all(
                14,
              ),
              decoration: BoxDecoration(
                color:
                    (_error ==
                                null
                            ? Colors.black
                            : Colors.red.shade700)
                        .withValues(
                          alpha: 0.8,
                        ),
                borderRadius: BorderRadius.circular(
                  14,
                ),
              ),
              child: Text(
                _error ??
                    'Arahkan kamera ke QR Penampil HydroSmart',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
