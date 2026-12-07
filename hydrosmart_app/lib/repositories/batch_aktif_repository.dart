import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

/// Data siklus tanam di /hydrosmart/batch/aktif.
/// Semua waktu = epoch DETIK.
class BatchAktif {
  final int mulai; // hari 0
  final String status; // "berjalan" | "panen"
  final int? panen; // hanya ada bila status "panen"
  final String? sumber;

  const BatchAktif({
    required this.mulai,
    required this.status,
    this.panen,
    this.sumber,
  });

  bool get berjalan =>
      status ==
      'berjalan';
  bool get selesai =>
      status ==
      'panen';

  static BatchAktif? fromValue(
    Object? v,
  ) {
    if (v
        is! Map)
      return null;
    final mulai = _toInt(
      v['mulai'],
    );
    if (mulai ==
        null)
      return null;
    return BatchAktif(
      mulai: mulai,
      status:
          (v['status'] ??
                  'berjalan')
              .toString(),
      panen: _toInt(
        v['panen'],
      ),
      sumber: v['sumber']?.toString(),
    );
  }

  static int? _toInt(
    Object? x,
  ) {
    if (x
        is num)
      return x.toInt();
    if (x
        is String)
      return int.tryParse(
        x,
      );
    return null;
  }
}

class BatchWriteException
    implements
        Exception {
  final String message;
  BatchWriteException(
    this.message,
  );
  @override
  String toString() => message;
}

/// Helper zona waktu WIB (UTC+7). Hari kalender direpresentasikan
/// sebagai DateTime.utc(y, m, d) agar tidak terpengaruh zona perangkat.
class Wib {
  static const _offsetHours = 7;

  static DateTime dayOfEpoch(
    int sec,
  ) {
    final d =
        DateTime.fromMillisecondsSinceEpoch(
          sec *
              1000,
          isUtc: true,
        ).add(
          const Duration(
            hours: _offsetHours,
          ),
        );
    return DateTime.utc(
      d.year,
      d.month,
      d.day,
    );
  }

  static DateTime today() {
    final d = DateTime.now().toUtc().add(
      const Duration(
        hours: _offsetHours,
      ),
    );
    return DateTime.utc(
      d.year,
      d.month,
      d.day,
    );
  }

  /// Pukul 00:00 WIB pada tanggal [day], dalam epoch detik.
  static int
  midnightEpoch(
    DateTime day,
  ) =>
      DateTime.utc(
            day.year,
            day.month,
            day.day,
          ).millisecondsSinceEpoch ~/
          1000 -
      _offsetHours *
          3600;

  /// Pukul 12:00 WIB pada tanggal [day], dalam epoch detik.
  static int
  noonEpoch(
    DateTime day,
  ) =>
      midnightEpoch(
        day,
      ) +
      12 *
          3600;

  static int nowEpoch() =>
      DateTime.now().millisecondsSinceEpoch ~/
      1000;

  static bool
  same(
    DateTime a,
    DateTime b,
  ) =>
      a.year ==
          b.year &&
      a.month ==
          b.month &&
      a.day ==
          b.day;
}

class BatchAktifRepository {
  BatchAktifRepository()
    : _ref = FirebaseDatabase.instance.ref(
        'hydrosmart/batch/aktif',
      );

  final DatabaseReference _ref;

  /// Realtime: terpicu juga saat nilai diubah dari Firebase Console / perangkat lain.
  Stream<
    BatchAktif?
  >
  watch() => _ref.onValue.map(
    (
      e,
    ) => BatchAktif.fromValue(
      e.snapshot.value,
    ),
  );

  /// PUT: menimpa seluruh node (field "panen" lama ikut hilang).
  /// Hanya menyentuh node batch/aktif, bukan riwayat/prediksi.
  Future<
    void
  >
  setHst(
    int mulaiEpochSec,
  ) => _guard(
    () => _ref.set({
      'mulai': mulaiEpochSec,
      'status': 'berjalan',
      'sumber': 'aplikasi',
      'notif_panen_terkirim': false,
    }),
  );

  /// PATCH: hanya dua field, "mulai" tidak berubah.
  Future<
    void
  >
  setPanen(
    int panenEpochSec,
  ) => _guard(
    () => _ref.update({
      'status': 'panen',
      'panen': panenEpochSec,
    }),
  );

  Future<
    void
  >
  _guard(
    Future<
      void
    >
    Function()
    op,
  ) async {
    try {
      await op().timeout(
        const Duration(
          seconds: 10,
        ),
      );
    } on TimeoutException {
      throw BatchWriteException(
        'Tidak ada koneksi ke server (waktu habis). Coba lagi.',
      );
    } on FirebaseException catch (
      e
    ) {
      if (e.code ==
          'permission-denied') {
        throw BatchWriteException(
          'Izin ditolak oleh database.',
        );
      }
      throw BatchWriteException(
        'Gagal menyimpan: ${e.message ?? e.code}',
      );
    } catch (
      e
    ) {
      throw BatchWriteException(
        'Gagal menyimpan: $e',
      );
    }
  }
}
