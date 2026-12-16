import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../utils/group_invite_code.dart';

class QrScannerPage extends StatefulWidget {
  const QrScannerPage({super.key});

  @override
  State<QrScannerPage> createState() => _QrScannerPageState();
}

class _QrScannerPageState extends State<QrScannerPage> {
  bool _handled = false;
  bool _invalidCode = false;

  void _onDetect(BarcodeCapture capture) {
    if (!mounted || _handled) return;
    if (ModalRoute.of(context)?.isCurrent != true) return;

    for (final barcode in capture.barcodes) {
      if (barcode.format != BarcodeFormat.qrCode) continue;

      final groupId = GroupInviteCode.decode(barcode.rawValue);

      if (groupId != null) {
        _handled = true;
        Navigator.of(context).pop(groupId);
        return;
      }

      if (!_invalidCode) {
        setState(() => _invalidCode = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR code')),
      body: Column(
        children: [
          Expanded(
            child: MobileScanner(
              onDetect: _onDetect,
              errorBuilder: (context, error) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Camera unavailable. Check camera permissions or join using the group ID.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _invalidCode
                    ? 'Invalid QR code. Scan a HouseDuties group invite.'
                    : 'Point your camera at a HouseDuties invite QR code.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: _invalidCode
                      ? Theme.of(context).colorScheme.error
                      : Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
