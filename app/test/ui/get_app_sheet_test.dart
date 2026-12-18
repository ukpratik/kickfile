// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kickfile/ui/screens/add_device.dart';
import 'package:kickfile/ui/screens/get_app_sheet.dart';
import 'package:kickfile/ui/theme/theme.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  Future<void> open(WidgetTester t) async {
    t.view.physicalSize = const Size(420, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: kfTheme(Brightness.light),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(onPressed: () => showGetAppSheet(c), child: const Text('open')),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
  }

  testWidgets('shows the QR for the download page, the short link and plain copy', (t) async {
    await open(t);
    expect(find.text('Get kickFile on your other device'), findsOneWidget);
    expect(find.text('Scan with your other phone or computer to download kickFile.'), findsOneWidget);
    expect(find.text('ukpratik.github.io/kickfile'), findsOneWidget);
    final qr = t.widget<QrImageView>(find.byType(QrImageView));
    expect(qr.semanticsLabel, 'QR code for ukpratik.github.io/kickfile');
    expect(kGetAppUrl, 'https://ukpratik.github.io/kickfile/?utm_source=app&utm_medium=qr');
    // No share plugin is bundled: copy only.
    expect(find.text('Share link'), findsNothing);
  });

  testWidgets('Copy link puts the full URL on the clipboard', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await open(t);
    await t.tap(find.text('Copy link'));
    await t.pump();
    expect(copied, kGetAppUrl);
    expect(find.text('Link copied'), findsOneWidget);
  });

  testWidgets('All platforms and stores closes the sheet and opens the full page', (t) async {
    await open(t);
    await t.tap(find.text('All platforms and stores'));
    await t.pumpAndSettle();
    expect(find.byType(GetAppSheet), findsNothing);
    expect(find.byType(AddDeviceScreen), findsOneWidget);
  });
}
