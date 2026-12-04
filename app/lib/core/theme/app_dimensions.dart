/// Token jarak (grid 8pt dengan setengah langkah 4pt) dan radius.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  /// Jarak antar section besar di halaman.
  static const double section = 32;

  /// Padding horizontal layar.
  static const double screenH = 20;
}

/// Token radius sudut. Aturan konsentris: radius dalam = radius luar - padding.
/// Kartu 20 dengan padding 8 menghasilkan thumbnail 12.
abstract final class AppRadius {
  /// Elemen sangat kecil (mis. badge, poster mini).
  static const double xs = 8;

  /// Elemen kecil dan thumbnail di dalam kartu.
  static const double sm = 12;

  /// Input, tombol ikon.
  static const double md = 16;

  /// Poster, banner, kartu besar.
  static const double lg = 20;

  /// Pil penuh (chip, tombol utama, pil lokasi).
  static const double full = 999;
}

/// Area sentuh minimal.
abstract final class AppTouchTarget {
  static const double min = 48;
}

