import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../providers/hydrosmart_provider.dart';

// ====== KONFIGURASI (sesuai SRS v2.2) ======
const String
kRoot = 'hydrosmart'; // node induk (Tabel 3.1)
const String
kUnitId = 'HYDROSMART-DFT-001'; // cadangan bila hydrosmart/meta/unit_id belum ada (3.4B)
const int
kQrVersion = 1; // QR format v1: {"v":1,"unit":"..."}
const double
kLevelLow = 30; // batas bawah pompa (FR-03, nilai awal)
const double
kLevelHigh = 60; // batas atas pompa (FR-03, nilai awal)
const double
kLevelCritical = 15; // [TBD] di bawah ini dianggap kritis
const double
kTdsMin = 800; // di bawah ini peringatan (sama dengan target Dashboard 800-1400 ppm)
const double
kTdsMax = 1400; // di atas ini peringatan (sama dengan target Dashboard 800-1400 ppm)
const Duration
kStaleAfter = Duration(
  seconds: 30,
); // FR-25
// ===========================================

enum _Status {
  normal,
  warning,
  critical,
}

class _QrException
    implements
        Exception {
  final String message;
  _QrException(
    this.message,
  );
}

class _Telemetry {
  final double? level;
  final double? tds;
  final bool? pompa;
  final String? mode;
  final String? waktuRaw;

  _Telemetry({
    this.level,
    this.tds,
    this.pompa,
    this.mode,
    this.waktuRaw,
  });

  static double? _num(
    dynamic v,
  ) {
    if (v
        is num)
      return v.toDouble();
    if (v
        is String)
      return double.tryParse(
        v,
      );
    return null;
  }

  static bool? _bool(
    dynamic v,
  ) {
    if (v
        is bool)
      return v;
    if (v
        is num)
      return v !=
          0;
    if (v
        is String) {
      final s = v.toLowerCase();
      if (s ==
              'true' ||
          s ==
              'on' ||
          s ==
              '1')
        return true;
      if (s ==
              'false' ||
          s ==
              'off' ||
          s ==
              '0')
        return false;
    }
    return null;
  }

  factory _Telemetry.fromMap(
    Map<
      dynamic,
      dynamic
    >
    m,
  ) => _Telemetry(
    level: _num(
      m['level'],
    ),
    tds: _num(
      m['tds'],
    ),
    pompa: _bool(
      m['pompa'],
    ),
    mode: m['mode']?.toString(),
    waktuRaw: m['waktu']?.toString(),
  );
}

class _HarvestInfo {
  final int? hst;
  final DateTime? estimatedDate;
  final DateTime? rangeStartDate;
  final DateTime? rangeEndDate;
  final int? remainingDays;
  final double? readinessPercent;
  final bool hasPrediction;

  const _HarvestInfo({
    this.hst,
    this.estimatedDate,
    this.rangeStartDate,
    this.rangeEndDate,
    this.remainingDays,
    this.readinessPercent,
    this.hasPrediction = false,
  });
}

class ARMonitoringScreen
    extends
        StatefulWidget {
  const ARMonitoringScreen({
    super.key,
  });

  @override
  State<
    ARMonitoringScreen
  >
  createState() => _ARMonitoringScreenState();
}

class _ARMonitoringScreenState
    extends
        State<
          ARMonitoringScreen
        >
    with
        SingleTickerProviderStateMixin {
  // FR-21: hanya memindai QR
  final MobileScannerController _camera = MobileScannerController(
    formats: const [
      BarcodeFormat.qrCode,
    ],
  );

  late final AnimationController _growthController;
  Timer? _introHoldTimer;
  bool _showingPlantAnim = false;

  StreamSubscription<
    DatabaseEvent
  >?
  _dataSub;
  StreamSubscription<
    DatabaseEvent
  >?
  _connSub;
  Timer? _ticker;

  String? _unitId;
  String? _error; // pesan penolakan QR (FR-21)
  String? _dataError;
  bool _validating = false;
  bool _simulation = false; // FR-30

  _Telemetry? _data;
  DateTime _lastChange = DateTime.now(); // terakhir data berubah/diterima
  bool _firebaseConnected = true;

  DateTime _lastQrSeen = DateTime.fromMillisecondsSinceEpoch(
    0,
  );
  Rect? _qrRect;
  Size _viewSize = Size.zero;

  static const _monthsShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];
  static const _monthsFull = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  static const _days = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  bool get _qrVisible =>
      DateTime.now().difference(
        _lastQrSeen,
      ) <
      const Duration(
        milliseconds: 1500,
      );
  bool get _active =>
      _unitId !=
      null;

  @override
  void initState() {
    super.initState();
    _growthController =
        AnimationController(
          vsync: this,
          duration: const Duration(
            milliseconds: 2600,
          ),
        )..addStatusListener(
          _onGrowthStatusChanged,
        );

    // Menyegarkan tampilan: menyembunyikan model 2D saat QR hilang (FR-26)
    // dan memeriksa data tertunda (FR-25).
    _ticker = Timer.periodic(
      const Duration(
        milliseconds: 500,
      ),
      (
        _,
      ) {
        if (!mounted) return;
        setState(() {
          if (!_qrVisible &&
              _error !=
                  null)
            _error = null;
        });
      },
    );
  }

  void _onGrowthStatusChanged(
    AnimationStatus status,
  ) {
    if (status ==
        AnimationStatus.completed) {
      _introHoldTimer?.cancel();
      _introHoldTimer = Timer(
        const Duration(
          milliseconds: 450,
        ),
        () {
          if (!mounted ||
              !_active)
            return;
          setState(
            () => _showingPlantAnim = false,
          );
        },
      );
    }
  }

  void _startPlantIntro() {
    _introHoldTimer?.cancel();
    _showingPlantAnim = true;
    _growthController.forward(
      from: 0.0,
    );
  }

  void _finishPlantIntroNow() {
    _introHoldTimer?.cancel();
    _growthController.stop();
    if (mounted) {
      setState(
        () => _showingPlantAnim = false,
      );
    }
  }

  @override
  void dispose() {
    _introHoldTimer?.cancel();
    _growthController.removeStatusListener(
      _onGrowthStatusChanged,
    );
    _growthController.dispose();
    _ticker?.cancel();
    _stopListening(); // FR-28: listener dilepas saat keluar
    _camera.dispose();
    super.dispose();
  }

  // ---------- Validasi QR (FR-21) ----------
  String _parseQr(
    String raw,
  ) {
    dynamic j;
    try {
      j = jsonDecode(
        raw,
      );
    } catch (
      _
    ) {
      throw _QrException(
        'Format QR tidak dikenali (bukan QR HydroSmart)',
      );
    }
    if (j
        is! Map)
      throw _QrException(
        'Format QR tidak dikenali',
      );
    if (j['v'] !=
        kQrVersion) {
      throw _QrException(
        'Versi QR tidak dikenal: ${j['v']}',
      );
    }
    final unit = j['unit'];
    if (unit
            is! String ||
        !RegExp(
          r'^[A-Za-z0-9_-]{1,64}$',
        ).hasMatch(
          unit,
        )) {
      throw _QrException(
        'ID unit pada QR tidak valid',
      );
    }
    return unit;
  }

  Future<
    void
  >
  _validateAndStart(
    String raw,
  ) async {
    _validating = true;
    try {
      final unit = _parseQr(
        raw,
      );

      // Cocokkan dengan hydrosmart/meta/unit_id; bila belum ada, pakai kUnitId.
      String expected = kUnitId;
      try {
        final snap = await FirebaseDatabase.instance
            .ref(
              '$kRoot/meta/unit_id',
            )
            .get()
            .timeout(
              const Duration(
                seconds: 5,
              ),
            );
        if (snap.exists &&
            snap.value
                is String)
          expected =
              snap.value
                  as String;
      } catch (
        _
      ) {
        // meta belum ada / belum boleh dibaca: pakai konfigurasi aplikasi
      }
      if (unit !=
          expected) {
        throw _QrException(
          'ID unit "$unit" tidak terdaftar',
        );
      }
      if (!mounted) return;
      _startListening(
        unit,
      );
    } on _QrException catch (
      e
    ) {
      if (mounted)
        setState(
          () => _error = e.message,
        );
    } finally {
      _validating = false;
    }
  }

  // ---------- Listener real time (FR-22, FR-23) ----------
  void _startListening(
    String unit,
  ) {
    _stopListening();
    setState(() {
      _unitId = unit;
      _error = null;
      _dataError = null;
      _data = null;
      _simulation = false;
      _lastChange = DateTime.now();
      _startPlantIntro();
    });

    // Hanya membaca (FR-27): tidak ada set/update/push ke Firebase.
    _dataSub = FirebaseDatabase.instance
        .ref(
          '$kRoot/terbaru',
        )
        .onValue
        .listen(
          (
            event,
          ) {
            if (!mounted) return;
            final v = event.snapshot.value;
            setState(() {
              if (v
                  is Map) {
                final t = _Telemetry.fromMap(
                  v,
                );
                // Data dianggap "baru" bila field waktu berubah (tahan beda jam HP/ESP32)
                if (_data ==
                        null ||
                    t.waktuRaw ==
                        null ||
                    t.waktuRaw !=
                        _data!.waktuRaw) {
                  _lastChange = DateTime.now();
                }
                _data = t;
                _dataError = null;
              } else {
                _data = null;
                _dataError = 'Node $kRoot/terbaru kosong';
              }
            });
          },
          onError:
              (
                e,
              ) {
                if (mounted)
                  setState(
                    () => _dataError = 'Gagal membaca Firebase: $e',
                  );
              },
        );

    _connSub = FirebaseDatabase.instance
        .ref(
          '.info/connected',
        )
        .onValue
        .listen((
          event,
        ) {
          if (mounted)
            setState(
              () => _firebaseConnected =
                  event.snapshot.value ==
                  true,
            );
        });
  }

  void _stopListening() {
    _dataSub?.cancel();
    _connSub?.cancel();
    _dataSub = null;
    _connSub = null;
  }

  void _reset() {
    _introHoldTimer?.cancel();
    _growthController.reset();
    _stopListening();
    setState(() {
      _unitId = null;
      _error = null;
      _dataError = null;
      _data = null;
      _simulation = false;
      _showingPlantAnim = false;
      _qrRect = null;
      _lastQrSeen = DateTime.fromMillisecondsSinceEpoch(
        0,
      );
    });
  }

  // Hanya untuk pengembangan (Tabel 6.1); data diberi tanda SIMULASI (FR-30)
  void _startSimulation() {
    _stopListening();
    setState(() {
      _unitId = 'SIMULASI';
      _simulation = true;
      _error = null;
      _dataError = null;
      _data = _Telemetry(
        level: 45,
        tds: 850,
        pompa: false,
        mode: 'auto',
        waktuRaw: 'simulasi',
      );
      _lastChange = DateTime.now();
      _startPlantIntro();
    });
  }

  // ---------- Deteksi QR ----------
  void _onDetect(
    BarcodeCapture capture,
  ) {
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw ==
              null ||
          raw.isEmpty)
        continue;

      _lastQrSeen = DateTime.now();
      _updateQrRect(
        b,
        capture.size,
      );

      if (!_active &&
          !_validating) {
        _validateAndStart(
          raw,
        );
      } else if (mounted) {
        setState(
          () {},
        );
      }
      return;
    }
  }

  // Posisi QR di layar (preview memakai BoxFit.cover)
  void _updateQrRect(
    Barcode b,
    Size img,
  ) {
    final c = b.corners;
    if (c.isEmpty ||
        _viewSize ==
            Size.zero ||
        img.isEmpty)
      return;
    final scale = math.max(
      _viewSize.width /
          img.width,
      _viewSize.height /
          img.height,
    );
    final dx =
        (_viewSize.width -
            img.width *
                scale) /
        2;
    final dy =
        (_viewSize.height -
            img.height *
                scale) /
        2;
    double minX = double.infinity, minY = double.infinity;
    double maxX = -double.infinity, maxY = -double.infinity;
    for (final p in c) {
      final x =
          p.dx *
              scale +
          dx;
      final y =
          p.dy *
              scale +
          dy;
      minX = math.min(
        minX,
        x,
      );
      minY = math.min(
        minY,
        y,
      );
      maxX = math.max(
        maxX,
        x,
      );
      maxY = math.max(
        maxY,
        y,
      );
    }
    _qrRect = Rect.fromLTRB(
      minX,
      minY,
      maxX,
      maxY,
    );
  }

  // ---------- Prediksi panen dari HydroSmartProvider (Dashboard) ----------
  HydroSmartProvider? _watchProvider(
    BuildContext context,
  ) {
    try {
      return context
          .watch<
            HydroSmartProvider
          >();
    } catch (
      _
    ) {
      return null;
    }
  }

  DateTime? _parseDate(
    dynamic v,
  ) {
    if (v
        is DateTime)
      return v;
    if (v
        is String)
      return DateTime.tryParse(
        v,
      );
    return null;
  }

  String _shortDate(
    DateTime d,
  ) => '${d.day} ${_monthsShort[d.month - 1]}';

  String _longDate(
    DateTime d,
  ) => '${_days[d.weekday - 1]}, ${d.day} ${_monthsFull[d.month - 1]} ${d.year}';

  _HarvestInfo _resolveHarvestInfo(
    HydroSmartProvider? provider,
  ) {
    final dynamic p = provider?.harvestPrediction;
    final plantingDate = provider?.plantingStartDate;

    if (p !=
        null) {
      final num day =
          (p.dayIndex ??
                  provider?.currentHst ??
                  0)
              as num;
      final num? estDay =
          p.estimatedHarvestDay
              as num?;
      final estDate = _parseDate(
        p.estimatedHarvestDate,
      );
      final startDate = _parseDate(
        p.rangeStartDate,
      );
      final endDate = _parseDate(
        p.rangeEndDate,
      );
      final readiness =
          (p.readinessPercent
                  as num?)
              ?.toDouble();
      final remaining =
          estDay ==
              null
          ? null
          : (estDay -
                    day)
                .ceil();

      return _HarvestInfo(
        hst: day.toInt(),
        estimatedDate: estDate,
        rangeStartDate: startDate,
        rangeEndDate: endDate,
        remainingDays: remaining,
        readinessPercent: readiness,
        hasPrediction: true,
      );
    }

    if (plantingDate !=
            null &&
        provider !=
            null) {
      return _HarvestInfo(
        hst: provider.currentHst,
        hasPrediction: false,
      );
    }

    // Fallback tampilan simulasi bila data prediksi di Dashboard belum ada
    if (_simulation) {
      final now = DateTime.now();
      final est = now.add(
        const Duration(
          days: 7,
        ),
      );
      return _HarvestInfo(
        hst: 18,
        estimatedDate: est,
        rangeStartDate: now.add(
          const Duration(
            days: 5,
          ),
        ),
        rangeEndDate: now.add(
          const Duration(
            days: 9,
          ),
        ),
        remainingDays: 7,
        readinessPercent: 72,
        hasPrediction: true,
      );
    }

    return const _HarvestInfo();
  }

  // ---------- Status & alarm (FR-23, FR-24, FR-25) ----------
  bool get _stale =>
      !_simulation &&
      DateTime.now().difference(
            _lastChange,
          ) >
          kStaleAfter;

  List<
    String
  >
  _alarms(
    _Telemetry d,
  ) {
    final a =
        <
          String
        >[];
    if (d.level !=
        null) {
      if (d.level! <
          kLevelCritical) {
        a.add(
          'Level air kritis (${d.level!.toStringAsFixed(0)}%)',
        );
      } else if (d.level! <
          kLevelLow) {
        a.add(
          'Level air di bawah batas bawah (${kLevelLow.toStringAsFixed(0)}%)',
        );
      }
    }
    if (d.tds !=
        null) {
      if (d.tds! <
          kTdsMin)
        a.add(
          'TDS rendah',
        );
      if (d.tds! >
          kTdsMax)
        a.add(
          'TDS tinggi',
        );
    }
    if (_stale)
      a.add(
        'Data tertunda',
      );
    return a;
  }

  _Status _statusOf(
    _Telemetry d,
  ) {
    if (d.level !=
            null &&
        d.level! <
            kLevelCritical)
      return _Status.critical;
    if (_alarms(
      d,
    ).isNotEmpty)
      return _Status.warning;
    return _Status.normal;
  }

  Color
  _statusColor(
    _Status s,
  ) => switch (s) {
    _Status.normal => const Color(
      0xFF059669,
    ),
    _Status.warning => const Color(
      0xFFD97706,
    ),
    _Status.critical => const Color(
      0xFFDC2626,
    ),
  };

  String
  _statusLabel(
    _Status s,
  ) => switch (s) {
    _Status.normal => 'NORMAL',
    _Status.warning => 'PERINGATAN',
    _Status.critical => 'KRITIS',
  };

  IconData
  _statusIcon(
    _Status s,
  ) => switch (s) {
    _Status.normal => Icons.check_circle,
    _Status.warning => Icons.warning_amber_rounded,
    _Status.critical => Icons.error,
  };

  // ---------- UI ----------
  @override
  Widget build(
    BuildContext context,
  ) {
    final provider = _watchProvider(
      context,
    );
    final harvest = _resolveHarvestInfo(
      provider,
    );

    return Scaffold(
      body: LayoutBuilder(
        builder:
            (
              context,
              constraints,
            ) {
              _viewSize = Size(
                constraints.maxWidth,
                constraints.maxHeight,
              );
              final showOverlay =
                  _active &&
                  (_qrVisible ||
                      _simulation);

              return Stack(
                children: [
                  // 1. Kamera (FR-20: pesan bila izin ditolak / pemindai tidak tersedia)
                  MobileScanner(
                    controller: _camera,
                    onDetect: _onDetect,
                    errorBuilder:
                        (
                          context,
                          error,
                        ) => _CameraError(
                          error: error,
                          onBack: _exit,
                        ),
                  ),

                  // 2. Kotak di sekitar QR yang terbaca
                  if (_qrVisible &&
                      _qrRect !=
                          null)
                    Positioned.fromRect(
                      rect: _qrRect!.inflate(
                        6,
                      ),
                      child: IgnorePointer(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: _active
                                  ? const Color(
                                      0xFF059669,
                                    )
                                  : const Color(
                                      0xFF38BDF8,
                                    ),
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(
                              12,
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 3. Petunjuk / status di atas
                  Positioned(
                    top: 20,
                    left: 20,
                    right: 20,
                    child: SafeArea(
                      child: _buildTopBar(),
                    ),
                  ),

                  // 4. Animasi tanaman tumbuh -> lalu Model 2D informasi di atas posisi QR (FR-22, FR-26)
                  if (showOverlay)
                    _buildOverlayPositioned(
                      harvest,
                    ),

                  // 5. Tombol simulasi hanya di mode debug
                  if (kDebugMode &&
                      !_active)
                    Positioned(
                      bottom: 30,
                      left: 20,
                      right: 20,
                      child: ElevatedButton.icon(
                        onPressed: _startSimulation,
                        icon: const Icon(
                          Icons.bug_report,
                          size: 18,
                        ),
                        label: const Text(
                          'Simulasi (hanya pengembangan)',
                        ),
                      ),
                    ),
                ],
              );
            },
      ),
    );
  }

  void _exit() {
    _reset();
    Navigator.of(
      context,
    ).maybePop();
  }

  Widget _buildTopBar() {
    final String title;
    final String subtitle;
    final IconData icon;
    final Color color;

    if (_error !=
        null) {
      title = 'QR ditolak';
      subtitle = _error!;
      icon = Icons.block;
      color = const Color(
        0xFFDC2626,
      );
    } else if (_active &&
        (_qrVisible ||
            _simulation)) {
      title = _showingPlantAnim
          ? 'AR Aktif · Pertumbuhan Tanaman'
          : 'QR Unit Terdeteksi';
      subtitle = 'Unit: $_unitId';
      icon = _showingPlantAnim
          ? Icons.eco
          : Icons.check_circle;
      color = const Color(
        0xFF059669,
      );
    } else {
      title = 'Arahkan kamera ke QR';
      subtitle = _active
          ? 'QR tidak terlihat (unit: $_unitId)'
          : 'Pindai QR pada bak tanam';
      icon = Icons.qr_code_scanner;
      color = const Color(
        0xFF38BDF8,
      );
    }

    return Container(
      padding: const EdgeInsets.all(
        12,
      ),
      decoration: BoxDecoration(
        color: Colors.black.withValues(
          alpha: 0.7,
        ),
        borderRadius: BorderRadius.circular(
          12,
        ),
        border: Border.all(
          color: Colors.white24,
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: color,
          ),
          const SizedBox(
            width: 12,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                  ),
                  overflow: TextOverflow.ellipsis,
                  maxLines: 2,
                ),
              ],
            ),
          ),
          // FR-28: keluar kapan saja
          IconButton(
            tooltip: 'Keluar dari Scan QR',
            icon: const Icon(
              Icons.close,
              color: Colors.white,
            ),
            onPressed: _exit,
          ),
        ],
      ),
    );
  }

  Widget _buildOverlayPositioned(
    _HarvestInfo harvest,
  ) {
    const double panelWidth = 300;
    final rect = _qrRect;
    final maxLeft = math.max(
      8.0,
      _viewSize.width -
          panelWidth -
          8,
    );

    final content = AnimatedSwitcher(
      duration: const Duration(
        milliseconds: 420,
      ),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder:
          (
            child,
            anim,
          ) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale:
                  Tween<
                        double
                      >(
                        begin: 0.92,
                        end: 1.0,
                      )
                      .animate(
                        anim,
                      ),
              child: child,
            ),
          ),
      child: _showingPlantAnim
          ? _buildPlantGrowthCard(
              harvest,
            )
          : _buildPanel(
              harvest,
            ),
    );

    if (rect ==
            null ||
        _simulation) {
      return Positioned(
        bottom: 48,
        left:
            ((_viewSize.width -
                        panelWidth) /
                    2)
                .clamp(
                  8.0,
                  maxLeft,
                ),
        width: panelWidth,
        child: content,
      );
    }

    final left =
        (rect.center.dx -
                panelWidth /
                    2)
            .clamp(
              8.0,
              maxLeft,
            );
    final spaceAbove = rect.top;
    final spaceBelow =
        _viewSize.height -
        rect.bottom;

    if (spaceAbove >
        340) {
      return Positioned(
        bottom:
            _viewSize.height -
            rect.top +
            12,
        left: left,
        width: panelWidth,
        child: content,
      );
    }
    if (spaceBelow >
        340) {
      return Positioned(
        top:
            rect.bottom +
            12,
        left: left,
        width: panelWidth,
        child: content,
      );
    }
    return Positioned(
      bottom: 24,
      left: left,
      width: panelWidth,
      child: content,
    );
  }

  // ---------- Kartu Animasi Tanaman Tumbuh ----------
  Widget _buildPlantGrowthCard(
    _HarvestInfo harvest,
  ) {
    return GestureDetector(
      key: const ValueKey(
        'plant_growth_anim',
      ),
      onTap: _finishPlantIntroNow,
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          14,
          12,
          14,
          12,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              const Color(
                0xFF064E3B,
              ).withValues(
                alpha: 0.92,
              ),
              const Color(
                0xFF0F172A,
              ).withValues(
                alpha: 0.92,
              ),
            ],
          ),
          borderRadius: BorderRadius.circular(
            20,
          ),
          border: Border.all(
            color:
                const Color(
                  0xFF34D399,
                ).withValues(
                  alpha: 0.5,
                ),
            width: 1.4,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black38,
              blurRadius: 14,
              offset: Offset(
                0,
                6,
              ),
            ),
          ],
        ),
        child: AnimatedBuilder(
          animation: _growthController,
          builder:
              (
                context,
                _,
              ) {
                final t = _growthController.value;
                final String stageLabel;
                if (t <
                    0.35) {
                  stageLabel = 'Menumbuhkan akar & tunas...';
                } else if (t <
                    0.78) {
                  stageLabel = 'Tanaman kangkung bertumbuh...';
                } else {
                  stageLabel = 'Menyiapkan data monitoring...';
                }

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.eco,
                          color: Color(
                            0xFF34D399,
                          ),
                          size: 16,
                        ),
                        const SizedBox(
                          width: 6,
                        ),
                        const Expanded(
                          child: Text(
                            'Kangkung DFT · AR Visual',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (harvest.hst !=
                            null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  const Color(
                                    0xFF10B981,
                                  ).withValues(
                                    alpha: 0.25,
                                  ),
                              borderRadius: BorderRadius.circular(
                                10,
                              ),
                              border: Border.all(
                                color:
                                    const Color(
                                      0xFF34D399,
                                    ).withValues(
                                      alpha: 0.5,
                                    ),
                              ),
                            ),
                            child: Text(
                              '${harvest.hst} HST',
                              style: const TextStyle(
                                color: Color(
                                  0xFFA7F3D0,
                                ),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(
                      height: 6,
                    ),
                    SizedBox(
                      width: 240,
                      height: 176,
                      child: CustomPaint(
                        painter: _HydroPlantPainter(
                          progress: t,
                        ),
                      ),
                    ),
                    const SizedBox(
                      height: 6,
                    ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(
                        6,
                      ),
                      child: LinearProgressIndicator(
                        value: t,
                        minHeight: 5,
                        backgroundColor: Colors.white.withValues(
                          alpha: 0.14,
                        ),
                        valueColor:
                            const AlwaysStoppedAnimation<
                              Color
                            >(
                              Color(
                                0xFF34D399,
                              ),
                            ),
                      ),
                    ),
                    const SizedBox(
                      height: 6,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          stageLabel,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 10.5,
                          ),
                        ),
                        Text(
                          '${(t * 100).round()}%',
                          style: const TextStyle(
                            color: Color(
                              0xFF6EE7B7,
                            ),
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
        ),
      ),
    );
  }

  // ---------- Kotak Informasi AR ----------
  Widget _buildPanel(
    _HarvestInfo harvest,
  ) {
    final d = _data;

    // Badge koneksi (FR-25, FR-30)
    String badge;
    Color badgeColor;
    if (_simulation) {
      badge = 'SIMULASI';
      badgeColor = const Color(
        0xFF7C3AED,
      );
    } else if (!_firebaseConnected) {
      badge = 'OFFLINE';
      badgeColor = const Color(
        0xFFDC2626,
      );
    } else if (_stale) {
      badge = 'DATA TERTUNDA';
      badgeColor = const Color(
        0xFFD97706,
      );
    } else {
      badge = 'LIVE';
      badgeColor = const Color(
        0xFF0284C7,
      );
    }

    return Container(
      key: const ValueKey(
        'info_panel',
      ),
      padding: const EdgeInsets.all(
        14,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(
          alpha: 0.94,
        ),
        borderRadius: BorderRadius.circular(
          18,
        ),
        boxShadow: const [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 10,
            offset: Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '🌿 HydroSmart Scan QR',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(
                      0xFF059669,
                    ),
                    fontSize: 13,
                  ),
                ),
              ),
              InkWell(
                onTap: () => setState(
                  _startPlantIntro,
                ),
                borderRadius: BorderRadius.circular(
                  8,
                ),
                child: const Padding(
                  padding: EdgeInsets.all(
                    4,
                  ),
                  child: Tooltip(
                    message: 'Putar ulang animasi tanaman',
                    child: Icon(
                      Icons.replay,
                      size: 16,
                      color: Color(
                        0xFF059669,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(
                width: 4,
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: badgeColor,
                  borderRadius: BorderRadius.circular(
                    8,
                  ),
                ),
                child: Text(
                  badge,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const Divider(
            height: 14,
          ),
          if (_dataError !=
              null)
            Text(
              _dataError!,
              style: const TextStyle(
                color: Colors.red,
                fontSize: 12,
              ),
            )
          else if (d ==
              null)
            const Padding(
              padding: EdgeInsets.all(
                8,
              ),
              child: Center(
                child: CircularProgressIndicator(),
              ),
            )
          else
            ..._buildData(
              d,
              harvest,
            ),
        ],
      ),
    );
  }

  List<
    Widget
  >
  _buildData(
    _Telemetry d,
    _HarvestInfo harvest,
  ) {
    final status = _statusOf(
      d,
    );
    final color = _statusColor(
      status,
    );
    final alarms = _alarms(
      d,
    );

    return [
      // Status memakai ikon + teks, tidak hanya warna (NFR-20)
      Row(
        children: [
          Icon(
            _statusIcon(
              status,
            ),
            color: color,
            size: 18,
          ),
          const SizedBox(
            width: 6,
          ),
          Text(
            _statusLabel(
              status,
            ),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ],
      ),
      const SizedBox(
        height: 10,
      ),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _metric(
            'TDS',
            d.tds ==
                    null
                ? '-'
                : '${d.tds!.toStringAsFixed(0)} ppm',
            color,
          ),
          _metric(
            'Level Air',
            d.level ==
                    null
                ? '-'
                : '${d.level!.toStringAsFixed(0)}%',
            color,
          ),
          _metric(
            'Pompa',
            d.pompa ==
                    null
                ? '-'
                : (d.pompa!
                      ? 'ON'
                      : 'OFF'),
            const Color(
              0xFF0284C7,
            ),
          ),
        ],
      ),
      const SizedBox(
        height: 8,
      ),
      if (d.level !=
          null)
        _levelBar(
          d.level!,
          color,
        ), // FR-29
      const SizedBox(
        height: 6,
      ),
      Text(
        'Mode: ${d.mode ?? '-'}',
        style: const TextStyle(
          fontSize: 11,
          color: Colors.black54,
        ),
      ),
      const SizedBox(
        height: 8,
      ),
      // FR-22: Informasi HST & prediksi panen dari halaman Dashboard
      _buildHarvestBox(
        harvest,
      ),
      if (alarms.isNotEmpty) ...[
        const SizedBox(
          height: 6,
        ),
        for (final a in alarms)
          Padding(
            padding: const EdgeInsets.only(
              top: 2,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.notifications_active,
                  size: 13,
                  color: color,
                ),
                const SizedBox(
                  width: 4,
                ),
                Expanded(
                  child: Text(
                    a,
                    style: TextStyle(
                      fontSize: 11,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
      const SizedBox(
        height: 6,
      ),
      Text(
        'Data terakhir: ${_lastDataText(d)}',
        style: const TextStyle(
          fontSize: 10,
          color: Colors.black45,
        ),
      ),
    ];
  }

  Widget _buildHarvestBox(
    _HarvestInfo harvest,
  ) {
    const green = Color(
      0xFF059669,
    );
    const ink = Color(
      0xFF1E293B,
    );

    final String dateText;
    if (harvest.estimatedDate !=
        null) {
      dateText = _longDate(
        harvest.estimatedDate!,
      );
    } else if (harvest.hasPrediction) {
      dateText = 'Belum ada estimasi';
    } else {
      dateText = 'Menunggu data prediksi';
    }

    final String detailText;
    if (harvest.remainingDays !=
        null) {
      final hstPart =
          harvest.hst !=
              null
          ? 'Hari ke-${harvest.hst} · '
          : '';
      detailText =
          harvest.remainingDays! >
              0
          ? '${hstPart}Sekitar ${harvest.remainingDays} hari lagi'
          : '${hstPart}Sudah masuk waktu panen';
    } else if (harvest.hst !=
        null) {
      detailText = 'Hari ke-${harvest.hst} (HST) · Menunggu estimasi panen';
    } else {
      detailText = 'Tersinkron dengan halaman Dashboard';
    }

    final hasRange =
        harvest.rangeStartDate !=
            null &&
        harvest.rangeEndDate !=
            null;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: green.withValues(
          alpha: 0.08,
        ),
        borderRadius: BorderRadius.circular(
          12,
        ),
        border: Border.all(
          color: green.withValues(
            alpha: 0.22,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.event_available,
                size: 14,
                color: green,
              ),
              const SizedBox(
                width: 5,
              ),
              const Expanded(
                child: Text(
                  'Perkiraan Panen',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: green,
                  ),
                ),
              ),
              if (harvest.readinessPercent !=
                  null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: green,
                    borderRadius: BorderRadius.circular(
                      8,
                    ),
                  ),
                  child: Text(
                    '${harvest.readinessPercent!.toStringAsFixed(0)}% siap',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(
            height: 3,
          ),
          Text(
            dateText,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(
            height: 2,
          ),
          Text(
            detailText,
            style: const TextStyle(
              fontSize: 10.5,
              color: Colors.black87,
            ),
          ),
          if (hasRange) ...[
            const SizedBox(
              height: 2,
            ),
            Text(
              'Rentang panen: ${_shortDate(harvest.rangeStartDate!)} – ${_shortDate(harvest.rangeEndDate!)}',
              style: const TextStyle(
                fontSize: 10,
                color: Colors.black54,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _lastDataText(
    _Telemetry d,
  ) {
    if (_simulation) return 'simulasi';
    final w = d.waktuRaw;
    if (w !=
        null) {
      final n = num.tryParse(
        w,
      );
      if (n !=
          null) {
        final ms =
            n >
                1e12
            ? n.toInt()
            : (n *
                      1000)
                  .toInt();
        final t = DateTime.fromMillisecondsSinceEpoch(
          ms,
        );
        if (t.year >=
            2020) {
          return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
        }
      }
      return w;
    }
    final t = _lastChange;
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';
  }

  Widget _levelBar(
    double level,
    Color color,
  ) {
    final f =
        (level /
                100)
            .clamp(
              0.0,
              1.0,
            );
    return LayoutBuilder(
      builder:
          (
            context,
            c,
          ) {
            final w = c.maxWidth;
            return SizedBox(
              height: 16,
              child: Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(
                        6,
                      ),
                    ),
                  ),
                  Container(
                    width:
                        w *
                        f,
                    decoration: BoxDecoration(
                      color: color.withValues(
                        alpha: 0.75,
                      ),
                      borderRadius: BorderRadius.circular(
                        6,
                      ),
                    ),
                  ),
                  // Garis batas bawah dan atas
                  Positioned(
                    left:
                        w *
                        kLevelLow /
                        100,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: Colors.black87,
                    ),
                  ),
                  Positioned(
                    left:
                        w *
                        kLevelHigh /
                        100,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: Colors.black87,
                    ),
                  ),
                ],
              ),
            );
          },
    );
  }

  Widget _metric(
    String label,
    String value,
    Color color,
  ) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: Colors.grey,
          ),
        ),
        const SizedBox(
          height: 2,
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }
}

// ---------- Painter Animasi Pertumbuhan Tanaman Hidroponik (Kangkung DFT) ----------
class _HydroPlantPainter
    extends
        CustomPainter {
  final double progress;

  const _HydroPlantPainter({
    required this.progress,
  });

  double
  _interval(
    double start,
    double end,
  ) =>
      ((progress -
                  start) /
              (end -
                  start))
          .clamp(
            0.0,
            1.0,
          );

  @override
  void paint(
    Canvas canvas,
    Size size,
  ) {
    final w = size.width;
    final h = size.height;
    final cx =
        w *
        0.5;
    final potTopY =
        h *
        0.70;
    final potBottomY =
        h *
        0.81;
    final waterY =
        h *
        0.77;

    // 1. Cahaya latar lembut di belakang tanaman
    final glowAlpha =
        (0.28 *
                Curves.easeOut.transform(
                  _interval(
                    0.15,
                    0.95,
                  ),
                ))
            .clamp(
              0.0,
              1.0,
            );
    if (glowAlpha >
        0) {
      final glowPaint = Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(
                  0xFF34D399,
                ).withValues(
                  alpha: glowAlpha,
                ),
                const Color(
                  0xFF38BDF8,
                ).withValues(
                  alpha:
                      glowAlpha *
                      0.35,
                ),
                Colors.transparent,
              ],
            ).createShader(
              Rect.fromCircle(
                center: Offset(
                  cx,
                  h *
                      0.45,
                ),
                radius:
                    w *
                    0.44,
              ),
            );
      canvas.drawCircle(
        Offset(
          cx,
          h *
              0.45,
        ),
        w *
            0.44,
        glowPaint,
      );
    }

    // 2. Permukaan air nutrisi DFT & riak air
    final waterAppear = Curves.easeOutCubic.transform(
      _interval(
        0.0,
        0.25,
      ),
    );
    if (waterAppear >
        0) {
      final basinRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(
            cx,
            waterY +
                12,
          ),
          width:
              w *
              0.80 *
              waterAppear,
          height: 30,
        ),
        const Radius.circular(
          14,
        ),
      );
      final waterPaint = Paint()
        ..shader =
            LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(
                  0xFF38BDF8,
                ).withValues(
                  alpha: 0.42,
                ),
                const Color(
                  0xFF0284C7,
                ).withValues(
                  alpha: 0.65,
                ),
              ],
            ).createShader(
              basinRect.outerRect,
            );
      canvas.drawRRect(
        basinRect,
        waterPaint,
      );

      // Riak air di sekitar netpot
      final ripplePhase =
          (progress *
              2.2) %
          1.0;
      final ripplePaint = Paint()
        ..color =
            const Color(
              0xFFBAE6FD,
            ).withValues(
              alpha:
                  ((1.0 -
                              ripplePhase) *
                          0.45 *
                          waterAppear)
                      .clamp(
                        0.0,
                        1.0,
                      ),
            )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(
            cx,
            waterY +
                2,
          ),
          width:
              44 +
              ripplePhase *
                  68,
          height:
              9 +
              ripplePhase *
                  10,
        ),
        ripplePaint,
      );
    }

    // 3. Akar putih yang tumbuh ke dalam air nutrisi
    final rootT = Curves.easeOutCubic.transform(
      _interval(
        0.08,
        0.46,
      ),
    );
    if (rootT >
        0) {
      final rootPaint = Paint()
        ..color =
            const Color(
              0xFFE2E8F0,
            ).withValues(
              alpha: 0.85,
            )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round;

      final rootOffsets = [
        -12.0,
        -6.0,
        0.0,
        6.0,
        12.0,
      ];
      for (
        int i = 0;
        i <
            rootOffsets.length;
        i++
      ) {
        final dx = rootOffsets[i];
        final len =
            (18.0 +
                (i.isEven
                    ? 7.0
                    : 3.0)) *
            rootT;
        final wave =
            math.sin(
              progress *
                      math.pi *
                      2 +
                  i,
            ) *
            2.5;
        final path = Path()
          ..moveTo(
            cx +
                dx *
                    0.6,
            potBottomY -
                2,
          )
          ..quadraticBezierTo(
            cx +
                dx +
                wave,
            potBottomY +
                len *
                    0.55,
            cx +
                dx *
                    1.15 -
                wave *
                    0.6,
            potBottomY +
                len,
          );
        canvas.drawPath(
          path,
          rootPaint,
        );
      }
    }

    // 4. Netpot hidroponik
    final potScale = Curves.easeOutBack
        .transform(
          _interval(
            0.0,
            0.22,
          ),
        )
        .clamp(
          0.0,
          1.15,
        );
    if (potScale >
        0) {
      canvas.save();
      canvas.translate(
        cx,
        potTopY,
      );
      canvas.scale(
        potScale,
        potScale,
      );

      final potPath = Path()
        ..moveTo(
          -22,
          0,
        )
        ..lineTo(
          22,
          0,
        )
        ..lineTo(
          15,
          potBottomY -
              potTopY,
        )
        ..lineTo(
          -15,
          potBottomY -
              potTopY,
        )
        ..close();

      canvas.drawPath(
        potPath,
        Paint()
          ..color = const Color(
            0xFF334155,
          ),
      );

      // Bibir atas netpot
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(
            -25,
            -4,
            50,
            6,
          ),
          const Radius.circular(
            3,
          ),
        ),
        Paint()
          ..color = const Color(
            0xFF475569,
          ),
      );

      // Garis jaring netpot
      final slotPaint = Paint()
        ..color =
            const Color(
              0xFF94A3B8,
            ).withValues(
              alpha: 0.4,
            )
        ..strokeWidth = 1.2;
      for (final x in [
        -10.0,
        0.0,
        10.0,
      ]) {
        canvas.drawLine(
          Offset(
            x,
            3,
          ),
          Offset(
            x *
                0.75,
            potBottomY -
                potTopY -
                2,
          ),
          slotPaint,
        );
      }
      canvas.restore();
    }

    // Goyangan halus alami tanaman
    final sway =
        math.sin(
          progress *
              math.pi *
              3,
        ) *
        2.5 *
        _interval(
          0.35,
          1.0,
        );

    // 5. Batang utama & cabang kangkung
    final mainStemT = Curves.easeOutCubic.transform(
      _interval(
        0.14,
        0.60,
      ),
    );
    final leftStemT = Curves.easeOutCubic.transform(
      _interval(
        0.24,
        0.68,
      ),
    );
    final rightStemT = Curves.easeOutCubic.transform(
      _interval(
        0.28,
        0.72,
      ),
    );

    Offset mainTip = Offset(
      cx,
      potTopY,
    );
    Offset leftTip = Offset(
      cx,
      potTopY,
    );
    Offset rightTip = Offset(
      cx,
      potTopY,
    );

    if (mainStemT >
        0) {
      mainTip = _drawGrowingStem(
        canvas: canvas,
        start: Offset(
          cx,
          potTopY -
              2,
        ),
        control: Offset(
          cx -
              4 +
              sway *
                  0.5,
          h *
              0.48,
        ),
        end: Offset(
          cx +
              sway,
          h *
              0.22,
        ),
        t: mainStemT,
        strokeWidth: 4.2,
        color: const Color(
          0xFF10B981,
        ),
      );
    }

    if (leftStemT >
        0) {
      leftTip = _drawGrowingStem(
        canvas: canvas,
        start: Offset(
          cx -
              2,
          potTopY -
              6,
        ),
        control: Offset(
          cx -
              22 +
              sway *
                  0.4,
          h *
              0.54,
        ),
        end: Offset(
          cx -
              40 +
              sway *
                  0.9,
          h *
              0.34,
        ),
        t: leftStemT,
        strokeWidth: 3.3,
        color: const Color(
          0xFF059669,
        ),
      );
    }

    if (rightStemT >
        0) {
      rightTip = _drawGrowingStem(
        canvas: canvas,
        start: Offset(
          cx +
              2,
          potTopY -
              6,
        ),
        control: Offset(
          cx +
              24 +
              sway *
                  0.4,
          h *
              0.52,
        ),
        end: Offset(
          cx +
              42 +
              sway *
                  0.9,
          h *
              0.32,
        ),
        t: rightStemT,
        strokeWidth: 3.3,
        color: const Color(
          0xFF059669,
        ),
      );
    }

    // 6. Daun-daun kangkung mekar bertahap
    // Daun bawah pada batang utama
    if (mainStemT >
        0.45) {
      final nodeLower = _quadPoint(
        Offset(
          cx,
          potTopY -
              2,
        ),
        Offset(
          cx -
              4 +
              sway *
                  0.5,
          h *
              0.48,
        ),
        Offset(
          cx +
              sway,
          h *
              0.22,
        ),
        0.48,
      );
      _drawKangkungLeaf(
        canvas,
        nodeLower,
        -math.pi *
            0.76,
        34,
        13,
        _interval(
          0.36,
          0.66,
        ),
        const Color(
          0xFF10B981,
        ),
      );
      _drawKangkungLeaf(
        canvas,
        nodeLower,
        -math.pi *
            0.24,
        34,
        13,
        _interval(
          0.40,
          0.70,
        ),
        const Color(
          0xFF34D399,
        ),
      );
    }

    // Daun cabang kiri
    if (leftStemT >
        0.6) {
      _drawKangkungLeaf(
        canvas,
        leftTip,
        -math.pi *
            0.80,
        38,
        14,
        _interval(
          0.48,
          0.78,
        ),
        const Color(
          0xFF10B981,
        ),
      );
      _drawKangkungLeaf(
        canvas,
        leftTip,
        -math.pi *
            0.52,
        32,
        12,
        _interval(
          0.54,
          0.84,
        ),
        const Color(
          0xFF34D399,
        ),
      );
    }

    // Daun cabang kanan
    if (rightStemT >
        0.6) {
      _drawKangkungLeaf(
        canvas,
        rightTip,
        -math.pi *
            0.20,
        38,
        14,
        _interval(
          0.50,
          0.80,
        ),
        const Color(
          0xFF10B981,
        ),
      );
      _drawKangkungLeaf(
        canvas,
        rightTip,
        -math.pi *
            0.48,
        32,
        12,
        _interval(
          0.56,
          0.86,
        ),
        const Color(
          0xFF34D399,
        ),
      );
    }

    // Pucuk daun atas (mahkota)
    if (mainStemT >
        0.75) {
      _drawKangkungLeaf(
        canvas,
        mainTip,
        -math.pi *
            0.66,
        36,
        13.5,
        _interval(
          0.58,
          0.88,
        ),
        const Color(
          0xFF34D399,
        ),
      );
      _drawKangkungLeaf(
        canvas,
        mainTip,
        -math.pi *
            0.34,
        36,
        13.5,
        _interval(
          0.60,
          0.90,
        ),
        const Color(
          0xFF34D399,
        ),
      );
      _drawKangkungLeaf(
        canvas,
        mainTip,
        -math.pi *
            0.50,
        34,
        13,
        _interval(
          0.65,
          0.94,
        ),
        const Color(
          0xFF6EE7B7,
        ),
      );
    }

    // 7. Partikel kilau kesegaran saat tanaman selesai tumbuh
    final sparkleT = _interval(
      0.62,
      1.0,
    );
    if (sparkleT >
        0) {
      final sparkles = [
        Offset(
          cx -
              56,
          h *
                  0.28 -
              sparkleT *
                  10,
        ),
        Offset(
          cx +
              58,
          h *
                  0.26 -
              sparkleT *
                  12,
        ),
        Offset(
          cx -
              26,
          h *
                  0.14 -
              sparkleT *
                  8,
        ),
        Offset(
          cx +
              30,
          h *
                  0.16 -
              sparkleT *
                  9,
        ),
        Offset(
          cx,
          h *
                  0.08 -
              sparkleT *
                  6,
        ),
      ];
      for (
        int i = 0;
        i <
            sparkles.length;
        i++
      ) {
        final alpha =
            (math.sin(
                      sparkleT *
                          math.pi,
                    ) *
                    0.9)
                .clamp(
                  0.0,
                  1.0,
                );
        final r =
            2.2 +
            (i.isEven
                ? 1.4
                : 0.6);
        final p = Paint()
          ..color =
              (i.isEven
                      ? const Color(
                          0xFFA7F3D0,
                        )
                      : const Color(
                          0xFF7DD3FC,
                        ))
                  .withValues(
                    alpha: alpha,
                  );
        canvas.drawCircle(
          sparkles[i],
          r,
          p,
        );
      }
    }
  }

  Offset _quadPoint(
    Offset p0,
    Offset p1,
    Offset p2,
    double t,
  ) {
    final u =
        1 -
        t;
    return Offset(
      u *
              u *
              p0.dx +
          2 *
              u *
              t *
              p1.dx +
          t *
              t *
              p2.dx,
      u *
              u *
              p0.dy +
          2 *
              u *
              t *
              p1.dy +
          t *
              t *
              p2.dy,
    );
  }

  Offset _drawGrowingStem({
    required Canvas canvas,
    required Offset start,
    required Offset control,
    required Offset end,
    required double t,
    required double strokeWidth,
    required Color color,
  }) {
    final steps = 18;
    final path = Path()
      ..moveTo(
        start.dx,
        start.dy,
      );
    Offset last = start;
    for (
      int i = 1;
      i <=
          steps;
      i++
    ) {
      final f =
          (i /
              steps) *
          t;
      last = _quadPoint(
        start,
        control,
        end,
        f,
      );
      path.lineTo(
        last.dx,
        last.dy,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
    return last;
  }

  void _drawKangkungLeaf(
    Canvas canvas,
    Offset origin,
    double angle,
    double length,
    double width,
    double rawProgress,
    Color color,
  ) {
    if (rawProgress <=
        0)
      return;
    final scale = Curves.easeOutBack
        .transform(
          rawProgress,
        )
        .clamp(
          0.0,
          1.2,
        );

    canvas.save();
    canvas.translate(
      origin.dx,
      origin.dy,
    );
    canvas.rotate(
      angle,
    );
    canvas.scale(
      scale,
      scale,
    );

    // Bentuk daun kangkung meruncing (lanceolate / arrow)
    final leafPath = Path()
      ..moveTo(
        0,
        0,
      )
      ..cubicTo(
        length *
            0.22,
        -width *
            0.95,
        length *
            0.65,
        -width *
            0.55,
        length,
        0,
      )
      ..cubicTo(
        length *
            0.65,
        width *
            0.55,
        length *
            0.22,
        width *
            0.95,
        0,
        0,
      )
      ..close();

    canvas.drawPath(
      leafPath,
      Paint()..color = color,
    );

    // Tulang daun di tengah
    canvas.drawLine(
      const Offset(
        2,
        0,
      ),
      Offset(
        length *
            0.82,
        0,
      ),
      Paint()
        ..color =
            const Color(
              0xFFD1FAE5,
            ).withValues(
              alpha: 0.65,
            )
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round,
    );

    canvas.restore();
  }

  @override
  bool
  shouldRepaint(
    covariant _HydroPlantPainter oldDelegate,
  ) =>
      oldDelegate.progress !=
      progress;
}

class _CameraError
    extends
        StatelessWidget {
  final MobileScannerException error;
  final VoidCallback onBack;
  const _CameraError({
    required this.error,
    required this.onBack,
  });

  @override
  Widget build(
    BuildContext context,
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.no_photography,
            color: Colors.white70,
            size: 48,
          ),
          const SizedBox(
            height: 12,
          ),
          Text(
            denied
                ? 'Izin kamera ditolak. Aktifkan izin kamera di pengaturan HP untuk memakai Scan QR.'
                : 'Pemindai QR tidak tersedia di perangkat ini.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
            ),
          ),
          const SizedBox(
            height: 16,
          ),
          OutlinedButton(
            onPressed: onBack,
            child: const Text(
              'Kembali ke aplikasi',
            ),
          ),
        ],
      ),
    );
  }
}
