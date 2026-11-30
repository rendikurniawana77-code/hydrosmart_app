import 'package:flutter/material.dart';

// TODO: sesuaikan path import model prediksi Anda
// import '../models/harvest_prediction.dart';

class HarvestPredictionCard
    extends
        StatelessWidget {
  /// Ganti `dynamic` dengan tipe model Anda (mis. HarvestPrediction?)
  final dynamic prediction;
  final int currentHst;
  final DateTime? plantingDate;

  const HarvestPredictionCard({
    super.key,
    required this.prediction,
    required this.currentHst,
    required this.plantingDate,
  });

  static const _green = Color(
    0xFF059669,
  );
  static const _blue = Color(
    0xFF0284C7,
  );
  static const _ink = Color(
    0xFF1E293B,
  );

  static const _months = [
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

  DateTime?
  _parse(
    String? v,
  ) =>
      v ==
          null
      ? null
      : DateTime.tryParse(
          v,
        );

  String
  _short(
    DateTime? d,
  ) =>
      d ==
          null
      ? '—'
      : '${d.day} ${_months[d.month - 1]}';

  String _long(
    DateTime d,
  ) => '${_days[d.weekday - 1]}, ${d.day} ${_monthsFull[d.month - 1]} ${d.year}';

  @override
  Widget build(
    BuildContext context,
  ) {
    final p = prediction;
    final day =
        (p?.dayIndex ??
                currentHst)
            as num;
    final estDay =
        p?.estimatedHarvestDay
            as num?;
    final rangeStart =
        (p?.rangeStartDay ??
                estDay ??
                day)
            as num;
    final rangeEnd =
        (p?.rangeEndDay ??
                estDay ??
                day)
            as num;

    final estDate = _parse(
      p?.estimatedHarvestDate
          as String?,
    );
    final startDate = _parse(
      p?.rangeStartDate
          as String?,
    );
    final endDate = _parse(
      p?.rangeEndDate
          as String?,
    );
    final readiness =
        (p?.readinessPercent
                as num?)
            ?.toDouble();

    final remaining =
        estDay ==
            null
        ? null
        : (estDay -
                  day)
              .ceil();
    final timelineEnd =
        [
          day.toDouble(),
          rangeEnd.toDouble(),
          1.0,
        ].reduce(
          (
            a,
            b,
          ) =>
              a >
                  b
              ? a
              : b,
        ) *
        1.08;

    return Container(
      padding: const EdgeInsets.fromLTRB(
        14,
        14,
        14,
        14,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          20,
        ),
        border: Border.all(
          color: _blue.withValues(
            alpha: 0.14,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: _blue.withValues(
              alpha: 0.08,
            ),
            blurRadius: 14,
            offset: const Offset(
              0,
              5,
            ),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _ring(
                readiness,
              ),
              const SizedBox(
                width: 14,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.event_available,
                          size: 14,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(
                          width: 5,
                        ),
                        Text(
                          'Perkiraan panen',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      estDate ==
                              null
                          ? (p ==
                                    null
                                ? 'Menunggu data'
                                : 'Belum ada estimasi')
                          : _long(
                              estDate,
                            ),
                      style: const TextStyle(
                        fontSize: 18,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                    const SizedBox(
                      height: 4,
                    ),
                    Text(
                      remaining ==
                              null
                          ? 'Output tampil setelah sistem cerdas mengirim data.'
                          : remaining >
                                0
                          ? 'Sekitar $remaining hari lagi.'
                                '${startDate != null && endDate != null ? ' Kemungkinan antara ${_short(startDate)} dan ${_short(endDate)}.' : ''}'
                          : 'Sudah masuk waktu panen.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 18,
          ),
          _timeline(
            day: day.toDouble(),
            end: timelineEnd,
            rangeStart: rangeStart.toDouble(),
            rangeEnd: rangeEnd.toDouble(),
            harvest: estDay?.toDouble(),
            hasPrediction:
                p !=
                null,
          ),
          const SizedBox(
            height: 8,
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _label(
                  'Hari ke-1 (tanam)',
                  plantingDate ==
                          null
                      ? 'Belum diatur'
                      : _short(
                          plantingDate,
                        ),
                  CrossAxisAlignment.start,
                ),
              ),
              Expanded(
                child: _label(
                  'Sekarang',
                  'hari ke-${day.toInt()}',
                  CrossAxisAlignment.center,
                ),
              ),
              Expanded(
                child: _label(
                  'Rentang panen',
                  p ==
                          null
                      ? 'Menunggu'
                      : '${_short(startDate)} – ${_short(endDate)}',
                  CrossAxisAlignment.end,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _ring(
    double? readiness,
  ) {
    final v =
        ((readiness ??
                    0) /
                100)
            .clamp(
              0.0,
              1.0,
            );
    return SizedBox(
      width: 84,
      height: 84,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: 1,
              strokeWidth: 9,
              color: _green.withValues(
                alpha: 0.12,
              ),
            ),
          ),
          SizedBox.expand(
            child: CircularProgressIndicator(
              value: v,
              strokeWidth: 9,
              color: _green.withValues(
                alpha: 0.8,
              ),
              backgroundColor: Colors.transparent,
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                readiness ==
                        null
                    ? '—'
                    : '${readiness.toStringAsFixed(0)}%',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              Text(
                'siap panen',
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget
  _label(
    String title,
    String sub,
    CrossAxisAlignment align,
  ) => Column(
    crossAxisAlignment: align,
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: _ink,
        ),
      ),
      const SizedBox(
        height: 2,
      ),
      Text(
        sub,
        style: TextStyle(
          fontSize: 10,
          color: Colors.grey.shade600,
        ),
      ),
    ],
  );

  Widget _timeline({
    required double day,
    required double end,
    required double rangeStart,
    required double rangeEnd,
    required double? harvest,
    required bool hasPrediction,
  }) {
    const pad = 11.0; // ruang agar penanda tidak terpotong
    return LayoutBuilder(
      builder:
          (
            context,
            c,
          ) {
            final usable =
                c.maxWidth -
                pad *
                    2;
            double
            x(
              double d,
            ) =>
                pad +
                usable *
                    (d /
                            end)
                        .clamp(
                          0.0,
                          1.0,
                        );

            final nowX = x(
              day,
            );
            final startX = x(
              rangeStart,
            );
            final endX = x(
              rangeEnd,
            );
            final capsuleW =
                (endX -
                        startX)
                    .clamp(
                      14.0,
                      c.maxWidth,
                    );

            return SizedBox(
              height: 26,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.centerLeft,
                children: [
                  // track
                  Positioned(
                    left: pad,
                    right: pad,
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFFE7F3F8,
                        ),
                        borderRadius: BorderRadius.circular(
                          20,
                        ),
                      ),
                    ),
                  ),
                  // progres tanam -> sekarang
                  Positioned(
                    left: pad,
                    width:
                        (nowX -
                                pad)
                            .clamp(
                              0.0,
                              usable,
                            ),
                    child: Container(
                      height: 10,
                      decoration: BoxDecoration(
                        color: _blue.withValues(
                          alpha: 0.85,
                        ),
                        borderRadius: BorderRadius.circular(
                          20,
                        ),
                      ),
                    ),
                  ),
                  // rentang panen: kapsul hijau BERGARIS (outline)
                  if (hasPrediction)
                    Positioned(
                      left: startX,
                      width: capsuleW,
                      child: Container(
                        height: 18,
                        decoration: BoxDecoration(
                          color: _green.withValues(
                            alpha: 0.10,
                          ),
                          borderRadius: BorderRadius.circular(
                            20,
                          ),
                          border: Border.all(
                            color: _green.withValues(
                              alpha: 0.75,
                            ),
                            width: 1.6,
                          ),
                        ),
                      ),
                    ),
                  // hari panen: lingkaran hijau PENUH
                  if (hasPrediction &&
                      harvest !=
                          null)
                    Positioned(
                      left:
                          x(
                            harvest,
                          ) -
                          8,
                      child: Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: _green,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _green.withValues(
                                alpha: 0.4,
                              ),
                              blurRadius: 6,
                            ),
                          ],
                        ),
                      ),
                    ),
                  // penanda posisi sekarang
                  Positioned(
                    left:
                        nowX -
                        2,
                    child: Container(
                      width: 4,
                      height: 24,
                      decoration: BoxDecoration(
                        color: const Color(
                          0xFF075985,
                        ),
                        borderRadius: BorderRadius.circular(
                          4,
                        ),
                      ),
                    ),
                  ),
                  // penanda hari pertama tanam (hari ke-1)
                  Positioned(
                    left: 0,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _blue,
                          width: 2,
                        ),
                      ),
                      child: const Icon(
                        Icons.eco,
                        size: 12,
                        color: _green,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
    );
  }
}
