import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../repositories/batch_aktif_repository.dart';

/// Membuka kalender HST / panen. [isAdmin] = true -> tombol Set HST & Set Panen muncul.
Future<
  void
>
showBatchCalendarDialog(
  BuildContext context, {
  required bool isAdmin,
}) async {
  await initializeDateFormatting(
    'id_ID',
  );
  if (!context.mounted) return;
  await showDialog<
    void
  >(
    context: context,
    builder:
        (
          _,
        ) => _BatchCalendarDialog(
          isAdmin: isAdmin,
        ),
  );
}

class _BatchCalendarDialog
    extends
        StatefulWidget {
  final bool isAdmin;
  const _BatchCalendarDialog({
    required this.isAdmin,
  });

  @override
  State<
    _BatchCalendarDialog
  >
  createState() => _BatchCalendarDialogState();
}

class _BatchCalendarDialogState
    extends
        State<
          _BatchCalendarDialog
        > {
  static const _green = Color(
    0xFF059669,
  );
  static const _blue = Color(
    0xFF0284C7,
  );
  static const _yellow = Color(
    0xFFFACC15,
  );
  static const _ink = Color(
    0xFF1E293B,
  );

  final _repo = BatchAktifRepository();
  StreamSubscription<
    BatchAktif?
  >?
  _sub;

  BatchAktif? _batch;
  late final DateTime _today = Wib.today();
  late DateTime _selected = _today;
  late DateTime _focused = _today;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sub = _repo.watch().listen(
      (
        b,
      ) {
        if (!mounted) return;
        setState(
          () => _batch = b,
        );
      },
      onError:
          (
            Object e,
          ) {
            if (!mounted) return;
            setState(
              () => _error = 'Gagal membaca data: $e',
            );
          },
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  // ───────────────────────── turunan state ─────────────────────────
  DateTime? get _hstDay =>
      _batch ==
          null
      ? null
      : Wib.dayOfEpoch(
          _batch!.mulai,
        );

  DateTime? get _panenDay =>
      (_batch !=
              null &&
          _batch!.selesai &&
          _batch!.panen !=
              null)
      ? Wib.dayOfEpoch(
          _batch!.panen!,
        )
      : null;

  int? get _hstN =>
      _hstDay ==
          null
      ? null
      : _selected
            .difference(
              _hstDay!,
            )
            .inDays;

  bool get _canSetPanen =>
      !_busy &&
      _hstN !=
          null &&
      _hstN! >=
          0; // tidak boleh sebelum HST

  String
  _fmt(
    DateTime d,
  ) =>
      DateFormat(
        'd MMM y',
        'id_ID',
      ).format(
        d,
      );

  // ───────────────────────── aksi ─────────────────────────
  Future<
    bool
  >
  _confirm(
    String title,
    String message,
    String ok,
  ) async {
    final res =
        await showDialog<
          bool
        >(
          context: context,
          builder:
              (
                ctx,
              ) => AlertDialog(
                title: Text(
                  title,
                ),
                content: Text(
                  message,
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(
                      ctx,
                      false,
                    ),
                    child: const Text(
                      'Batal',
                    ),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(
                      ctx,
                      true,
                    ),
                    child: Text(
                      ok,
                    ),
                  ),
                ],
              ),
        );
    return res ==
        true;
  }

  Future<
    void
  >
  _setHst() async {
    if (_batch?.berjalan ==
        true) {
      final ok = await _confirm(
        'Ganti siklus?',
        'Siklus yang sedang berjalan akan diganti dengan siklus baru. Lanjutkan?',
        'Lanjutkan',
      );
      if (!ok) return;
    }
    final epoch =
        Wib.same(
          _selected,
          _today,
        )
        ? Wib.nowEpoch()
        : Wib.midnightEpoch(
            _selected,
          );
    await _run(
      () => _repo.setHst(
        epoch,
      ),
      'HST diatur: ${_fmt(_selected)}',
    );
  }

  Future<
    void
  >
  _setPanen() async {
    final n = _hstN;
    if (n ==
            null ||
        n <
            0)
      return;
    final ok = await _confirm(
      'Tandai panen?',
      'Tandai panen pada ${_fmt(_selected)} (HST ke-$n)? Siklus akan diselesaikan.',
      'Tandai',
    );
    if (!ok) return;
    final epoch =
        Wib.same(
          _selected,
          _today,
        )
        ? Wib.nowEpoch()
        : Wib.noonEpoch(
            _selected,
          );
    await _run(
      () => _repo.setPanen(
        epoch,
      ),
      'Siklus selesai, panen HST ke-$n',
    );
  }

  Future<
    void
  >
  _run(
    Future<
      void
    >
    Function()
    op,
    String successMsg,
  ) async {
    final messenger = ScaffoldMessenger.of(
      context,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await op();
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            successMsg,
          ),
        ),
      );
    } on BatchWriteException catch (
      e
    ) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
      });
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            e.message,
          ),
        ),
      );
    }
  }

  // ───────────────────────── UI ─────────────────────────
  @override
  Widget build(
    BuildContext context,
  ) {
    final n = _hstN;
    final nText =
        n ==
            null
        ? 'Belum ada HST'
        : n <
              0
        ? 'Sebelum HST'
        : 'HST ke-$n';

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 24,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(
          20,
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: 420,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            16,
            16,
            16,
            12,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // header
              Text(
                DateFormat(
                  'EEEE, d MMMM y',
                  'id_ID',
                ).format(
                  _selected,
                ),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _ink,
                ),
              ),
              const SizedBox(
                height: 6,
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _blue.withValues(
                        alpha: 0.1,
                      ),
                      borderRadius: BorderRadius.circular(
                        20,
                      ),
                    ),
                    child: Text(
                      nText,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _blue,
                      ),
                    ),
                  ),
                  const SizedBox(
                    width: 8,
                  ),
                  Expanded(
                    child: Text(
                      _statusText(),
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(
                height: 8,
              ),

              // kalender
              TableCalendar<
                void
              >(
                locale: 'id_ID',
                firstDay: DateTime.utc(
                  2020,
                  1,
                  1,
                ),
                lastDay: _today, // tanggal setelah hari ini tidak bisa dipilih
                focusedDay: _focused,
                rowHeight: 46,
                startingDayOfWeek: StartingDayOfWeek.monday,
                availableGestures: AvailableGestures.horizontalSwipe,
                availableCalendarFormats: const {
                  CalendarFormat.month: 'Bulan',
                },
                headerStyle: const HeaderStyle(
                  formatButtonVisible: false,
                  titleCentered: true,
                ),
                calendarStyle: const CalendarStyle(
                  outsideDaysVisible: false,
                ),
                selectedDayPredicate:
                    (
                      d,
                    ) => Wib.same(
                      d,
                      _selected,
                    ),
                enabledDayPredicate:
                    (
                      d,
                    ) => !d.isAfter(
                      _today,
                    ),
                onDaySelected:
                    (
                      selected,
                      focused,
                    ) {
                      setState(() {
                        _selected = DateTime.utc(
                          selected.year,
                          selected.month,
                          selected.day,
                        );
                        _focused = focused;
                      });
                    },
                onPageChanged:
                    (
                      focused,
                    ) => _focused = focused,
                calendarBuilders: CalendarBuilders(
                  defaultBuilder:
                      (
                        c,
                        d,
                        f,
                      ) => _cell(
                        d,
                      ),
                  todayBuilder:
                      (
                        c,
                        d,
                        f,
                      ) => _cell(
                        d,
                      ),
                  selectedBuilder:
                      (
                        c,
                        d,
                        f,
                      ) => _cell(
                        d,
                      ),
                  disabledBuilder:
                      (
                        c,
                        d,
                        f,
                      ) => _cell(
                        d,
                        disabled: true,
                      ),
                ),
              ),
              const SizedBox(
                height: 6,
              ),

              // legenda
              Wrap(
                spacing: 12,
                runSpacing: 4,
                alignment: WrapAlignment.center,
                children: const [
                  _Legend(
                    color: _blue,
                    label: 'Biru = HST',
                  ),
                  _Legend(
                    color: _yellow,
                    label: 'Kuning = Hari ini',
                  ),
                  _Legend(
                    color: _green,
                    label: 'Hijau = Panen',
                  ),
                ],
              ),

              if (_error !=
                  null) ...[
                const SizedBox(
                  height: 8,
                ),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: Colors.redAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              if (_busy) ...[
                const SizedBox(
                  height: 8,
                ),
                const LinearProgressIndicator(
                  minHeight: 3,
                ),
              ],
              const SizedBox(
                height: 10,
              ),

              // tombol
              if (widget.isAdmin)
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _blue,
                        ),
                        onPressed: _busy
                            ? null
                            : _setHst,
                        icon: const Icon(
                          Icons.flag,
                          size: 16,
                        ),
                        label: const Text(
                          'Set HST',
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 8,
                    ),
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: _green,
                        ),
                        onPressed: _canSetPanen
                            ? _setPanen
                            : null,
                        icon: const Icon(
                          Icons.agriculture,
                          size: 16,
                        ),
                        label: const Text(
                          'Set Panen',
                        ),
                      ),
                    ),
                  ],
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(
                          context,
                        ).pop(),
                  child: Text(
                    widget.isAdmin
                        ? 'Batal'
                        : 'Tutup',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusText() {
    final b = _batch;
    if (b ==
        null)
      return 'Belum ada siklus aktif';
    if (b.selesai &&
        _panenDay !=
            null) {
      return 'Siklus selesai · panen ${_fmt(_panenDay!)}';
    }
    return 'Siklus berjalan · HST ${_fmt(_hstDay!)}';
  }

  /// Satu sel tanggal.
  /// Isi lingkaran: hijau (panen) > biru (HST) > kuning (hari ini).
  /// Hari ini: cincin hijau. Terpilih: garis tepi tebal gelap (terpisah).
  Widget _cell(
    DateTime d, {
    bool disabled = false,
  }) {
    final isToday = Wib.same(
      d,
      _today,
    );
    final isHst =
        _hstDay !=
            null &&
        Wib.same(
          d,
          _hstDay!,
        );
    final isPanen =
        _panenDay !=
            null &&
        Wib.same(
          d,
          _panenDay!,
        );
    final isSelected = Wib.same(
      d,
      _selected,
    );

    final Color? fill = isPanen
        ? _green
        : isHst
        ? _blue
        : isToday
        ? _yellow
        : null;

    final Color textColor =
        fill ==
            null
        ? (disabled
              ? Colors.grey.shade400
              : _ink)
        : (fill ==
                  _yellow
              ? _ink
              : Colors.white);

    return Center(
      child: Container(
        width: 42,
        height: 42,
        padding: const EdgeInsets.all(
          2,
        ),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isSelected
                ? _ink
                : Colors.transparent,
            width: 2.5,
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(
            2,
          ),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isToday
                  ? _green
                  : Colors.transparent,
              width: 2,
            ),
          ),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
            ),
            child: Text(
              '${d.day}',
              style: TextStyle(
                fontSize: 12,
                fontWeight:
                    fill ==
                        null
                    ? FontWeight.w500
                    : FontWeight.bold,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Legend
    extends
        StatelessWidget {
  final Color color;
  final String label;
  const _Legend({
    required this.color,
    required this.label,
  });

  @override
  Widget build(
    BuildContext context,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(
          width: 5,
        ),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }
}
