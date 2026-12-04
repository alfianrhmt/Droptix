import 'package:flutter/material.dart';

/// Bayangan berlapis halus untuk elemen yang melayang (poster, navbar).
/// Di UI gelap bayangan sulit terlihat, jadi dipadukan dengan hairline.
abstract final class AppElevation {
  /// Dua lapis: kontak tipis + ambient lembut.
  static const List<BoxShadow> floating = [
    BoxShadow(
      color: Color(0x66000000),
      blurRadius: 2,
      offset: Offset(0, 1),
    ),
    BoxShadow(
      color: Color(0x59000000),
      blurRadius: 20,
      offset: Offset(0, 8),
    ),
  ];
}
