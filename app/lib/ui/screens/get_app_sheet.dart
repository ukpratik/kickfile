// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../theme/tokens.dart';
import '../widgets/common.dart';
import 'add_device.dart';

/// The site sends phones to Google Play and computers to the right download.
/// The UTM tags only tell the site's own stats that the visit came from this QR.
const kGetAppUrl = 'https://ukpratik.github.io/kickfile/?utm_source=app&utm_medium=qr';
const kGetAppShortText = 'ukpratik.github.io/kickfile';

/// "Get kickFile on your other device": a QR code and a link, nothing else to choose.
/// No share plugin is bundled, so it offers Copy link only (on every platform).
Future<void> showGetAppSheet(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => const GetAppSheet(),
);

class GetAppSheet extends StatelessWidget {
  const GetAppSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(KfSpace.gutter, 0, KfSpace.gutter, KfSpace.s4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Get kickFile on your other device', style: tt.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: KfSpace.s4),
            Container(
              padding: const EdgeInsets.all(KfSpace.s2),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(KfRadius.md)),
              child: QrImageView(
                data: kGetAppUrl,
                size: 200,
                backgroundColor: Colors.white,
                semanticsLabel: 'QR code for $kGetAppShortText',
              ),
            ),
            const SizedBox(height: KfSpace.s3),
            Text('Scan with your other phone or computer to download kickFile.', style: tt.bodyMedium, textAlign: TextAlign.center),
            const SizedBox(height: KfSpace.s2),
            SelectableText(kGetAppShortText, style: tt.bodyLarge!.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: KfSpace.s3),
            FilledButton.tonalIcon(
              onPressed: () => copyText(context, kGetAppUrl, done: 'Link copied'),
              icon: const Icon(LucideIcons.copy, size: 16),
              label: const Text('Copy link'),
            ),
            TextButton(
              onPressed: () {
                final nav = Navigator.of(context);
                nav.pop();
                nav.push(MaterialPageRoute<void>(builder: (_) => const AddDeviceScreen()));
              },
              child: const Text('All platforms and stores'),
            ),
          ],
        ),
      ),
    );
  }
}
