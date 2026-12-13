import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:droptix/core/widgets/banner_carousel.dart';

void main() {
  testWidgets(
      'BannerCarousel menampilkan slide editorial minimalis tanpa overflow di 360x740',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const slide1 = BannerItem(
      assetPath: 'assets/banners/banner_concert.jpg',
      eventName: 'Tiket konser langka, aman & transparan',
      eyebrow: 'LIMITED · KONSER & FESTIVAL',
      subtitle: 'Bandingkan harga terbaik di satu halaman',
      targetAction: 'limited',
    );

    const slide2 = BannerItem(
      assetPath: 'assets/banners/banner_last_minute.jpg',
      eventName: 'Berburu tiket menit terakhir di dekatmu',
      eyebrow: 'LAST-MINUTE · SEGERA MULAI',
      subtitle: 'Diurutkan otomatis berdasarkan jarak & waktu',
      targetAction: 'last_minute',
    );

    BannerItem? tappedItem;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BannerCarousel(
            items: const [slide1, slide2],
            onTap: (item) => tappedItem = item,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tiket konser langka, aman & transparan'), findsOneWidget);
    expect(find.text('LIMITED · KONSER & FESTIVAL'), findsOneWidget);
    expect(
        find.text('Bandingkan harga terbaik di satu halaman'), findsOneWidget);

    await tester.tap(find.byType(BannerCarousel));
    await tester.pumpAndSettle();
    expect(tappedItem?.targetAction, equals('limited'));

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(
        find.text('Berburu tiket menit terakhir di dekatmu'), findsOneWidget);
  });
}
