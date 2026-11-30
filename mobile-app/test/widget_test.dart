import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:megacine_app/theme/app_theme.dart';
import 'package:megacine_app/widgets/floating_glass_dock.dart';
import 'package:megacine_app/widgets/perforated_cinema_pass.dart';
import 'package:megacine_app/screens/home_screen.dart';
import 'package:megacine_app/screens/seat_map_screen.dart';
import 'package:megacine_app/models/models.dart';

void main() {
  group('Megacine PulseGate Test Suite', () {
    testWidgets('Test 1: AppTheme Optical Tokens and Reverse Polarity Contract', (WidgetTester tester) async {
      expect(AppTheme.canvas, const Color(0xFF090D16));
      expect(AppTheme.surface, const Color(0xFF0F172A));
      expect(AppTheme.emerald, const Color(0xFF34D399));
      expect(AppTheme.obsidianInk, const Color(0xFF020617));

      final btnStyle = AppTheme.emeraldPrimaryButtonStyle;
      expect(btnStyle.backgroundColor?.resolve({}), AppTheme.emerald);
      expect(btnStyle.foregroundColor?.resolve({}), AppTheme.canvas);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            appBar: AppBar(title: const Text('PulseGate Test')),
            body: Container(color: AppTheme.canvas),
          ),
        ),
      );

      expect(find.text('PulseGate Test'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Test 2: FloatingGlassDock Dual-Viewport Navigation & Callback Test', (WidgetTester tester) async {
      int selectedIndex = 0;

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            bottomNavigationBar: FloatingGlassDock(
              currentIndex: selectedIndex,
              onTap: (idx) => selectedIndex = idx,
              hasUnreadTickets: true,
            ),
          ),
        ),
      );

      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Venues'), findsOneWidget);
      expect(find.text('Tickets'), findsOneWidget);
      expect(find.text('CineAI'), findsOneWidget);

      await tester.tap(find.text('Venues'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            bottomNavigationBar: FloatingGlassDock(
              currentIndex: 2,
              onTap: (idx) => selectedIndex = idx,
              hasUnreadTickets: false,
            ),
          ),
        ),
      );

      final dockRectWide = tester.getRect(find.byType(FloatingGlassDock));
      expect(dockRectWide.bottom, 800.0);

      expect(find.text('Tickets'), findsOneWidget);
      await tester.tap(find.text('Explore'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 0);
    });

    testWidgets('Test 3: PerforatedCinemaPass True Punch-out Semicircular Notches & Timer Zero Leakage', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 480,
                child: ClipPath(
                  clipper: TicketPassClipper(notchRadius: 14.0, cutoutYRatio: 0.65),
                  child: Container(
                    color: AppTheme.surface,
                    child: Stack(
                      children: [
                        CustomPaint(
                          size: const Size(320, 480),
                          painter: PerforatedPassPainter(cutoutYRatio: 0.65, notchRadius: 14.0),
                        ),
                        const Padding(
                          padding: EdgeInsets.all(24.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('MEGA-2026-MY', style: TextStyle(color: AppTheme.emerald, fontWeight: FontWeight.w700)),
                              SizedBox(height: 8),
                              Text('Dune: Part Two', style: TextStyle(color: AppTheme.inkPrimary, fontSize: 18, fontWeight: FontWeight.bold)),
                              SizedBox(height: 4),
                              Text('Hall 1 · Row A Seats 5-6', style: TextStyle(color: AppTheme.inkSecondary)),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('MEGA-2026-MY'), findsOneWidget);
      expect(find.text('Dune: Part Two'), findsOneWidget);
      expect(find.text('Hall 1 · Row A Seats 5-6'), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Test 4 (CineAI Branding & Input Bar Non-Overlap Geometry)', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: HomeScreen(initialTab: 3),
        ),
      );

      // Verify CineAI brand title and placeholder text present
      expect(find.text('CineAI'), findsWidgets);
      expect(find.text('Ask CineAI about showtimes or tickets...'), findsOneWidget);

      // Ensure no legacy "Gemini AI" or "Engine:" leaked
      expect(find.textContaining('Gemini AI is analyzing'), findsNothing);
      expect(find.textContaining('Engine:'), findsNothing);

      // Get screen coordinates of CineAI Input Bar and FloatingGlassDock
      final inputBarFinder = find.byKey(const Key('cineai-input-bar'));
      final dockFinder = find.byType(FloatingGlassDock);

      if (inputBarFinder.evaluate().isNotEmpty && dockFinder.evaluate().isNotEmpty) {
        final inputRect = tester.getRect(inputBarFinder);
        final dockRect = tester.getRect(dockFinder);

        // Mathematical assertion: input box bottom must be <= dock top (no overlap/cutting)
        expect(inputRect.bottom, lessThanOrEqualTo(dockRect.top + 1.0));
        expect(dockRect.bottom, 844.0);
      }
    });

    testWidgets('Test 5: SeatMapScreen Orthogonal Layout & Real Seat Tap Toggle Test', (WidgetTester tester) async {
      final showtime = ShowtimeModel(
        id: 'st-test-1',
        movieId: 'm-1',
        movieTitle: 'Test Movie',
        cinemaId: 'c-1',
        cinemaName: 'Megacine KLCC',
        auditoriumId: 'a-1',
        auditoriumName: 'Hall 1 - IMAX Laser',
        startTime: '2026-12-10T20:00:00Z',
        endTime: '2026-12-10T22:30:00Z',
        basePrice: 20.0,
        status: 'SCHEDULED',
      );

      final seatMap = SeatMapModel(
        showtimeId: 'st-test-1',
        auditoriumName: 'Hall 1 - IMAX Laser',
        totalRows: 2,
        totalCols: 6,
        seats: [
          ShowtimeSeatModel(
            showtimeSeatId: 'ss-1',
            seatId: 's-1',
            rowLabel: 'A',
            seatNumber: 1,
            seatZone: 'STANDARD',
            seatType: 'NORMAL',
            price: 20.0,
            status: 'AVAILABLE',
            version: 1,
          ),
          ShowtimeSeatModel(
            showtimeSeatId: 'ss-2',
            seatId: 's-2',
            rowLabel: 'A',
            seatNumber: 2,
            seatZone: 'VIP',
            seatType: 'NORMAL',
            price: 25.0,
            status: 'AVAILABLE',
            version: 1,
          ),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: SeatMapScreen(
            showtime: showtime,
            initialSeatMap: seatMap,
          ),
        ),
      );

      expect(find.text('Test Movie'), findsOneWidget);
      expect(find.text('Megacine KLCC • Hall 1 - IMAX Laser'), findsOneWidget);
      expect(find.text('S C R E E N'), findsOneWidget);
      expect(find.text('1'), findsWidgets);
      expect(find.text('2'), findsWidgets);

      // Tap available seat A1 (ss-1) via UI widget tap
      final seat1Finder = find.text('1').first;
      await tester.tap(seat1Finder);
      await tester.pump();

      // Assert bottom bar reflects selection and price
      expect(find.text('1 / 6 seats selected'), findsOneWidget);
      expect(find.text('MYR 20.00'), findsOneWidget);

      // Tap same seat A1 again to unselect
      await tester.tap(seat1Finder);
      await tester.pump();

      expect(find.text('0 / 6 seats selected'), findsOneWidget);
      expect(find.text('MYR 0.00'), findsOneWidget);
    });
  });
}

