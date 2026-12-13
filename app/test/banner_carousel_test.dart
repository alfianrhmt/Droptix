import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:droptix/core/widgets/banner_carousel.dart';

void main() {
  testWidgets(
      'BannerCarousel menampilkan 2 baris teks minimalis tanpa overflow di 360x740',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    const slide1 = BannerItem(
      imageUrl: 'https://example.com/banner1.jpg',
      eventName: 'Tiket Konser Resell',
      subtitle: 'Cari tiket sold-out tangan kedua',
      targetAction: 'limited',
    );

    const slide2 = BannerItem(
      imageUrl: 'https://example.com/banner2.jpg',
      eventName: 'Tiket Menit Terakhir',
      subtitle: 'Harga miring acara segera mulai',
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

    expect(find.text('Tiket Konser Resell'), findsOneWidget);
    expect(find.text('Cari tiket sold-out tangan kedua'), findsOneWidget);

    await tester.tap(find.byType(BannerCarousel));
    await tester.pumpAndSettle();
    expect(tappedItem?.targetAction, equals('limited'));

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Tiket Menit Terakhir'), findsOneWidget);
  });
}
