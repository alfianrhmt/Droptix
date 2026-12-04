import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:droptix/core/widgets/banner_carousel.dart';
import 'package:droptix/features/events/event_models.dart';

void main() {
  testWidgets(
      'BannerCarousel menampilkan artwork murni tanpa overlay teks dan tanpa overflow di 360x740',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final standardBanner = const AppBanner(
      id: 1,
      type: 'standard',
      badge: 'TIKET RESELL',
      title: 'Kalah War Tiket? Cari Tiket Tangan Kedua di Sini',
      subtitle: 'Beli tiket konser & festival yang sudah sold out.',
      ctaLabel: 'Cari Tiket Konser',
      targetType: 'category',
      targetPayload: 'konser-festival',
      imageUrl: 'https://example.com/banner1.jpg',
    ).toBannerItem();

    final hypeBanner = const AppBanner(
      id: 2,
      type: 'hype_triptych',
      badge: 'SEDANG RAMAI',
      title: 'Tiket Paling Diburu Minggu Ini',
      subtitle: 'Banyak tiket baru masuk.',
      ctaLabel: 'Lihat Semua Event',
      targetType: 'search',
      targetPayload: 'trending',
      posters: [
        BannerPosterSummary(
            id: 1, nama: 'Coldplay', posterUrl: 'https://example.com/coldplay.jpg'),
        BannerPosterSummary(
            id: 2, nama: 'Sheila on 7', posterUrl: 'https://example.com/sheila.jpg'),
        BannerPosterSummary(
            id: 3, nama: 'Pestapora', posterUrl: 'https://example.com/pestapora.jpg'),
      ],
    ).toBannerItem();

    BannerItem? tappedItem;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BannerCarousel(
            items: [standardBanner, hypeBanner],
            onTap: (item) => tappedItem = item,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tidak ada overlay teks Flutter di atas artwork
    expect(find.text('TIKET RESELL'), findsNothing);
    expect(find.text('Kalah War Tiket? Cari Tiket Tangan Kedua di Sini'),
        findsNothing);
    expect(find.text('Cari Tiket Konser'), findsNothing);

    // Mengetuk slide pertama memicu onTap dengan item pertama
    await tester.tap(find.byType(BannerCarousel));
    await tester.pumpAndSettle();
    expect(tappedItem, isNotNull);
    expect(tappedItem?.eventName,
        equals('Kalah War Tiket? Cari Tiket Tangan Kedua di Sini'));

    // Geser ke slide kedua lalu ketuk
    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BannerCarousel));
    await tester.pumpAndSettle();
    expect(tappedItem?.eventName, equals('Tiket Paling Diburu Minggu Ini'));
  });
}
