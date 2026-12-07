import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/hydrosmart_provider.dart';
import '../widgets/history_analytics_card.dart';
import '../widgets/harvest_prediction_card.dart';
import '../widgets/batch_calendar_dialog.dart';

class DashboardScreen
    extends
        StatefulWidget {
  const DashboardScreen({
    super.key,
  });

  @override
  State<
    DashboardScreen
  >
  createState() => _DashboardScreenState();
}

class _DashboardScreenState
    extends
        State<
          DashboardScreen
        > {
  static const _green = Color(
    0xFF059669,
  );
  static const _blue = Color(
    0xFF0284C7,
  );
  static const _ink = Color(
    0xFF1E293B,
  );

  @override
  Widget build(
    BuildContext context,
  ) {
    final provider = context
        .watch<
          HydroSmartProvider
        >();
    final canControl =
        provider.currentRole !=
        UserRole.penampil;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        12,
        16,
        8,
      ),
      child: SingleChildScrollView(
        physics: const ClampingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildStatusCard(
              provider,
              canControl: canControl,
            ),
            const SizedBox(
              height: 10,
            ),
            HarvestPredictionCard(
              prediction: provider.harvestPrediction,
              currentHst: provider.currentHst,
              plantingDate: provider.plantingStartDate,
            ),
            const SizedBox(
              height: 10,
            ),
            _buildTopPanel(
              provider,
            ),
            const SizedBox(
              height: 16,
            ),
            HistoryAnalyticsCard(
              samples: provider.history,
              range: provider.historyRange,
              loading: provider.historyLoading,
              error: provider.historyError,
              onRangeChanged: provider.loadHistoryRange,
              onRefresh: provider.refreshHistory,
            ),
            const SizedBox(
              height: 10,
            ),
            _buildPlantingDateInput(
              provider,
              canEdit: canControl,
            ),
            const SizedBox(
              height: 16,
            ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────── STATUS CARD (ringkas) ─────────────────────────
  Widget _buildStatusCard(
    HydroSmartProvider provider, {
    required bool canControl,
  }) {
    final sensor = provider.sensorData;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            _green,
            _blue,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(
          18,
        ),
        boxShadow: [
          BoxShadow(
            color: _blue.withValues(
              alpha: 0.3,
            ),
            blurRadius: 10,
            offset: const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(
                  6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: 0.2,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.wifi,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              Expanded(
                child: Text(
                  sensor.isOnline
                      ? 'ESP32 ONLINE'
                      : 'ESP32 OFFLINE',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(
                    20,
                  ),
                ),
                child: Text(
                  sensor.mode,
                  style: TextStyle(
                    color:
                        sensor.mode ==
                            'AUTO'
                        ? _green
                        : _blue,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 8,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Kangkung DFT · ${provider.currentHst} HST',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (canControl) ...[
            const SizedBox(
              height: 8,
            ),
            _buildControlPanel(
              provider,
            ),
          ],
        ],
      ),
    );
  }

  // ───────────────────────── MONITORING SENSOR ─────────────────────────
  Widget _buildTopPanel(
    HydroSmartProvider provider,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        12,
        6,
        12,
        10,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          18,
        ),
        border: Border.all(
          color: _blue.withValues(
            alpha: 0.12,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(
              2,
              4,
              2,
              8,
            ),
            child: Text(
              'Monitoring Sensor DFT',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: _ink,
              ),
            ),
          ),
          _buildSensorPage(
            provider,
          ),
        ],
      ),
    );
  }

  Widget _buildSensorPage(
    HydroSmartProvider provider,
  ) {
    final sensor = provider.sensorData;
    final lowWater =
        sensor.waterLevelPct <
        provider.minWaterLevel;
    final pumpOn = sensor.pumpStatus.contains(
      'ON',
    );

    return Column(
      children: [
        SizedBox(
          height: 132,
          child: Row(
            children: [
              Expanded(
                child: _sensorCard(
                  'Nutrisi TDS',
                  '${sensor.tdsPpm.toStringAsFixed(0)} ppm',
                  Icons.bolt,
                  _blue,
                  'Target: 600 - 800 ppm',
                ),
              ),
              const SizedBox(
                width: 10,
              ),
              Expanded(
                child: _sensorCard(
                  'Level Air',
                  '${sensor.waterLevelPct.toStringAsFixed(1)}%',
                  Icons.water_drop,
                  lowWater
                      ? Colors.redAccent
                      : _green,
                  'Batas: ${provider.minWaterLevel.toInt()}% - ${provider.maxWaterLevel.toInt()}%',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(
          height: 8,
        ),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            color:
                (pumpOn
                        ? _green
                        : Colors.grey)
                    .withValues(
                      alpha: 0.08,
                    ),
            borderRadius: BorderRadius.circular(
              12,
            ),
          ),
          child: Row(
            children: [
              Icon(
                Icons.power,
                size: 16,
                color: pumpOn
                    ? _green
                    : Colors.grey,
              ),
              const SizedBox(
                width: 8,
              ),
              const Text(
                'Status Pompa',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
              const Spacer(),
              Text(
                sensor.pumpStatus,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: pumpOn
                      ? _green
                      : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _sensorCard(
    String title,
    String value,
    IconData icon,
    Color color,
    String sub,
  ) {
    return Container(
      padding: const EdgeInsets.all(
        12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          16,
        ),
        border: Border.all(
          color: color.withValues(
            alpha: 0.2,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(
              alpha: 0.06,
            ),
            blurRadius: 10,
            offset: const Offset(
              0,
              4,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(
                  5,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: 0.1,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 16,
                ),
              ),
            ],
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
          ),
          Text(
            sub,
            style: const TextStyle(
              fontSize: 10,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────── TANGGAL TANAM (MANUAL) ───────────────────────
  Widget _buildPlantingDateInput(
    HydroSmartProvider provider, {
    required bool canEdit,
  }) {
    final date = provider.plantingStartDate;
    final isAdmin =
        provider.currentRole.name.toLowerCase() ==
        'admin';
    return Container(
      padding: const EdgeInsets.fromLTRB(
        14,
        12,
        14,
        12,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          16,
        ),
        border: Border.all(
          color: _green.withValues(
            alpha: 0.18,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: _green.withValues(
                alpha: 0.1,
              ),
              borderRadius: BorderRadius.circular(
                11,
              ),
            ),
            child: const Icon(
              Icons.eco,
              color: _green,
              size: 20,
            ),
          ),
          const SizedBox(
            width: 10,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Hari Pertama Penanaman',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: _ink,
                  ),
                ),
                const SizedBox(
                  height: 3,
                ),
                Text(
                  date ==
                          null
                      ? 'Tanggal belum diatur'
                      : 'Hari ke-1 · ${_formatDate(date)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: isAdmin
                ? 'Atur tanggal tanam & panen'
                : 'Lihat kalender tanam',
            onPressed: () => showBatchCalendarDialog(
              context,
              isAdmin: isAdmin,
            ),
            icon: const Icon(
              Icons.edit_calendar_outlined,
            ),
            color: _green,
          ),
        ],
      ),
    );
  }

  String _formatDate(
    DateTime date,
  ) {
    const months = [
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
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  // ─────────────────── PANEL KONTROL: AUTO <-> MANUAL ───────────────────
  Widget _buildControlPanel(
    HydroSmartProvider provider,
  ) {
    final isManual =
        provider.sensorData.mode ==
        'MANUAL';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _modeButton(
                label: 'AUTO',
                icon: Icons.autorenew,
                selected: !isManual,
                color: _green,
                enabled: true,
                onTap: () => provider.setMode(
                  'AUTO',
                ),
              ),
            ),
            const SizedBox(
              width: 8,
            ),
            Expanded(
              child: _modeButton(
                label: 'MANUAL',
                icon: Icons.touch_app,
                selected: isManual,
                color: _blue,
                enabled: true,
                onTap: () => provider.setMode(
                  'MANUAL',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(
          height: 6,
        ),
        _NutrisiCard(
          provider: provider,
          enabled: isManual,
        ),
        const SizedBox(
          height: 6,
        ),
        _AirCard(
          provider: provider,
          enabled: isManual,
        ),
        if (!isManual)
          const Padding(
            padding: EdgeInsets.only(
              top: 6,
            ),
            child: Text(
              'Tombol dikunci saat mode AUTO. Ganti ke MANUAL untuk mengontrol pompa.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 10,
                color: Colors.white70,
              ),
            ),
          ),
      ],
    );
  }

  Widget _modeButton({
    required String label,
    required IconData icon,
    required bool selected,
    required Color color,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return OutlinedButton.icon(
      onPressed: enabled
          ? onTap
          : null,
      icon: Icon(
        icon,
        size: 16,
      ),
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
        ),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: selected
            ? Colors.white
            : color,
        backgroundColor: selected
            ? color
            : Colors.white,
        side: BorderSide(
          color: color,
        ),
        padding: const EdgeInsets.symmetric(
          vertical: 6,
        ),
        minimumSize: const Size(
          0,
          34,
        ),
        visualDensity: VisualDensity.compact,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            10,
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════
//  WIDGET KONTROL POMPA (versi ringkas)
// ════════════════════════════════════════════════════════════════════
const _kGreen = Color(
  0xFF059669,
);
const _kBlue = Color(
  0xFF0284C7,
);
const _kInk = Color(
  0xFF1E293B,
);

class _PumpShell
    extends
        StatelessWidget {
  const _PumpShell({
    required this.active,
    required this.enabled,
    required this.color,
    required this.child,
  });
  final bool active;
  final bool enabled;
  final Color color;
  final Widget child;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Opacity(
      opacity: enabled
          ? 1
          : 0.6,
      child: AnimatedContainer(
        duration: const Duration(
          milliseconds: 200,
        ),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: active
              ? Color.alphaBlend(
                  color.withValues(
                    alpha: 0.12,
                  ),
                  Colors.white,
                )
              : Colors.white,
          borderRadius: BorderRadius.circular(
            14,
          ),
          border: Border.all(
            color: active
                ? color
                : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _StatusPill
    extends
        StatelessWidget {
  const _StatusPill({
    required this.text,
    required this.active,
    required this.color,
  });
  final String text;
  final bool active;
  final Color color;

  @override
  Widget build(
    BuildContext context,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 8,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: active
            ? color
            : Colors.grey.shade200,
        borderRadius: BorderRadius.circular(
          10,
        ),
      ),
      child: Text(
        text,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: active
              ? Colors.white
              : Colors.grey.shade700,
        ),
      ),
    );
  }
}

class _PowerButton
    extends
        StatelessWidget {
  const _PowerButton({
    required this.active,
    required this.enabled,
    required this.color,
    required this.onTap,
    this.progress,
  });
  final bool active;
  final bool enabled;
  final Color color;
  final VoidCallback onTap;
  final double? progress; // null = tanpa cincin

  @override
  Widget build(
    BuildContext context,
  ) {
    return SizedBox(
      width: 46,
      height: 46,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (progress !=
              null)
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 2.5,
                color: color,
                backgroundColor: color.withValues(
                  alpha: 0.15,
                ),
              ),
            ),
          Material(
            color: active
                ? color
                : Colors.grey.shade200,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: enabled
                  ? onTap
                  : null,
              child: SizedBox(
                width: 38,
                height: 38,
                child: Icon(
                  Icons.power_settings_new,
                  size: 22,
                  color: active
                      ? Colors.white
                      : (enabled
                            ? Colors.grey.shade700
                            : Colors.grey.shade400),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── AIR BAKU ─────────────────────────
class _AirCard
    extends
        StatelessWidget {
  const _AirCard({
    required this.provider,
    required this.enabled,
  });
  final HydroSmartProvider provider;
  final bool enabled;

  @override
  Widget build(
    BuildContext context,
  ) {
    final on = provider.pumpAir;
    return _PumpShell(
      active: on,
      enabled: enabled,
      color: _kGreen,
      child: Row(
        children: [
          const Text(
            'Air baku',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: _kInk,
            ),
          ),
          const SizedBox(
            width: 8,
          ),
          _StatusPill(
            text: on
                ? 'Menyala'
                : 'Mati',
            active: on,
            color: _kGreen,
          ),
          const Spacer(),
          _PowerButton(
            active: on,
            enabled: enabled,
            color: _kGreen,
            onTap: provider.togglePumpAir,
          ),
        ],
      ),
    );
  }
}

// ───────────────────── NUTRISI A + B (dengan durasi) ─────────────────────
class _NutrisiCard
    extends
        StatefulWidget {
  const _NutrisiCard({
    required this.provider,
    required this.enabled,
  });
  final HydroSmartProvider provider;
  final bool enabled;

  @override
  State<
    _NutrisiCard
  >
  createState() => _NutrisiCardState();
}

class _NutrisiCardState
    extends
        State<
          _NutrisiCard
        > {
  static const _presets = [
    5,
    10,
    15,
    20,
  ];
  Timer? _timer;
  int _left = 0;
  bool _wasOn = false;
  bool _custom = false;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(
    covariant _NutrisiCard oldWidget,
  ) {
    super.didUpdateWidget(
      oldWidget,
    );
    _syncTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Hitung mundur lokal mengikuti status pompa_nutrisi dari Firebase.
  // Pompa dimatikan oleh ESP32 (atau tombol), lalu tampilan ikut berubah.
  void _syncTimer() {
    final on = widget.provider.pumpNutrisi;
    if (on &&
        !_wasOn) {
      _left = widget.provider.nutrisiNilai;
      _timer?.cancel();
      _timer = Timer.periodic(
        const Duration(
          seconds: 1,
        ),
        (
          _,
        ) {
          if (!mounted) return;
          setState(
            () => _left =
                _left >
                    0
                ? _left -
                      1
                : 0,
          );
        },
      );
    } else if (!on &&
        _wasOn) {
      _timer?.cancel();
      _left = 0;
    }
    _wasOn = on;
  }

  @override
  Widget build(
    BuildContext context,
  ) {
    final p = widget.provider;
    final on = p.pumpNutrisi;
    final dur = p.nutrisiNilai;
    final canEditDur =
        widget.enabled &&
        !on;
    final customSel =
        _custom ||
        !_presets.contains(
          dur,
        );
    final progress =
        on &&
            dur >
                0
        ? (_left /
                  dur)
              .clamp(
                0.0,
                1.0,
              )
        : 0.0;

    return _PumpShell(
      active: on,
      enabled: widget.enabled,
      color: _kBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Nutrisi A + B',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: _kInk,
                ),
              ),
              const SizedBox(
                width: 8,
              ),
              Flexible(
                child: _StatusPill(
                  text: on
                      ? 'Menyala · $_left dtk'
                      : 'Mati',
                  active: on,
                  color: _kBlue,
                ),
              ),
              const Spacer(),
              _PowerButton(
                active: on,
                enabled: widget.enabled,
                color: _kBlue,
                progress: on
                    ? progress
                    : 0,
                onTap: p.togglePumpNutrisi,
              ),
            ],
          ),
          const SizedBox(
            height: 6,
          ),
          Container(
            padding: const EdgeInsets.all(
              2,
            ),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(
                10,
              ),
            ),
            child: Row(
              children: [
                for (final s in _presets)
                  _seg(
                    '${s}s',
                    selected:
                        !customSel &&
                        dur ==
                            s,
                    enabled: canEditDur,
                    onTap: () {
                      setState(
                        () => _custom = false,
                      );
                      p.setNutrisiDurasi(
                        s,
                      );
                    },
                  ),
                _seg(
                  'Custom',
                  selected: customSel,
                  enabled: canEditDur,
                  onTap: () => setState(
                    () => _custom = true,
                  ),
                ),
              ],
            ),
          ),
          if (customSel) ...[
            const SizedBox(
              height: 6,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _stepBtn(
                  Icons.remove,
                  canEditDur &&
                      dur >
                          1,
                  () => p.setNutrisiDurasi(
                    dur -
                        1,
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$dur',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: _kInk,
                          ),
                        ),
                        TextSpan(
                          text: ' detik',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                _stepBtn(
                  Icons.add,
                  canEditDur &&
                      dur <
                          300,
                  () => p.setNutrisiDurasi(
                    dur +
                        1,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _seg(
    String label, {
    required bool selected,
    required bool enabled,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: enabled
            ? onTap
            : null,
        child: AnimatedContainer(
          duration: const Duration(
            milliseconds: 150,
          ),
          padding: const EdgeInsets.symmetric(
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: selected
                ? Colors.white
                : Colors.transparent,
            borderRadius: BorderRadius.circular(
              8,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected
                  ? _kInk
                  : Colors.grey.shade600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBtn(
    IconData icon,
    bool enabled,
    VoidCallback onTap,
  ) {
    return IconButton.filledTonal(
      onPressed: enabled
          ? onTap
          : null,
      icon: Icon(
        icon,
      ),
      iconSize: 18,
      visualDensity: VisualDensity.compact,
    );
  }
}
