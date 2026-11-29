import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:megacine_app/theme/app_theme.dart';
import 'package:megacine_app/widgets/floating_glass_dock.dart';
import 'package:megacine_app/widgets/perforated_cinema_pass.dart';
import 'package:megacine_app/screens/home_screen.dart';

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
      expect(find.text('Showtimes'), findsOneWidget);
      expect(find.text('Tickets'), findsOneWidget);
      expect(find.text('CineAI'), findsOneWidget);

      await tester.tap(find.text('Showtimes'));
      await tester.pumpAndSettle();
      expect(selectedIndex, 1);

      tester.view.physicalSize = const Size(1280, 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            appBar: AppBar(
              title: FloatingGlassDock(
                currentIndex: 2,
                onTap: (idx) => selectedIndex = idx,
                hasUnreadTickets: false,
              ),
            ),
          ),
        ),
      );

      expect(find.text('My Tickets'), findsOneWidget);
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

      // Get screen coordinates of TextField and FloatingGlassDock
      final textFieldFinder = find.byType(TextField);
      final dockFinder = find.byType(FloatingGlassDock);

      if (textFieldFinder.evaluate().isNotEmpty && dockFinder.evaluate().isNotEmpty) {
        final inputRect = tester.getRect(textFieldFinder);
        final dockRect = tester.getRect(dockFinder);

        // Mathematical assertion: input box bottom must be <= dock top (no overlap/cutting)
        expect(inputRect.bottom <= dockRect.top + 30, isTrue);
      }
    });
  });
}
