/// Konfigurasi akses peran HydroSmart (Admin & Penampil).
///
/// PENTING: ganti kedua nilai di bawah ini sebelum rilis.
/// - Jika [kViewerQrKey] diganti, QR Penampil harus dibuat ulang.
/// - Nilai ini tersimpan di dalam aplikasi, jadi ini pengaman tingkat prototipe
///   (bukan pengganti Firebase Authentication + Security Rules).

/// PIN 6 digit untuk masuk sebagai Admin.
const String
kAdminPin = '738215';

/// Kunci rahasia yang tertanam di QR Penampil.
const String
kViewerQrKey = 'HSV-7Q4K9M2XTD6B';

/// Versi format QR Penampil.
const int
kViewerQrVersion = 1;

/// Isi teks yang harus dikodekan ke dalam QR Penampil.
/// (Format berbeda dari QR unit AR Monitor {"v":1,"unit":"..."}.)
const String
kViewerQrPayload = '{"app":"hydrosmart","role":"viewer","v":$kViewerQrVersion,"key":"$kViewerQrKey"}';
