import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:sadargula/main.dart';
import 'package:sadargula/providers/app_state.dart';

void main() {
  testWidgets('SadarGula menampilkan 5 tab navigasi', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AppState(),
        child: const SadarGulaApp(),
      ),
    );

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Beranda'), findsWidgets);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('Simulasikan'), findsOneWidget);
    expect(find.text('Insight'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
  });
}
