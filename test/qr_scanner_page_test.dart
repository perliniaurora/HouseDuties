import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:house_duties/screens/groups/qr_scanner_page.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeMobileScannerPlatform fakePlatform;
  late MobileScannerPlatform originalPlatform;

  setUp(() {
    MobileScannerController.resetPlatformSessionOwner();
    originalPlatform = MobileScannerPlatform.instance;
    fakePlatform = FakeMobileScannerPlatform();
    MobileScannerPlatform.instance = fakePlatform;
  });

  tearDown(() async {
    MobileScannerPlatform.instance = originalPlatform;
    await fakePlatform.close();
    MobileScannerController.resetPlatformSessionOwner();
  });

  Future<void> openScanner(WidgetTester tester) async {
    await tester.pumpWidget(MaterialApp(home: const QrScannerPage()));
    await tester.pumpAndSettle();
  }

  testWidgets('mostra il messaggio iniziale e lo scanner', (tester) async {
    await openScanner(tester);

    expect(find.text('Scan QR code'), findsOneWidget);
    expect(
      find.text('Point your camera at a HouseDuties invite QR code.'),
      findsOneWidget,
    );
    expect(find.byType(MobileScanner), findsOneWidget);
  });

  testWidgets('mostra un messaggio quando il QR code non è valido', (
    tester,
  ) async {
    await openScanner(tester);

    fakePlatform.addBarcode(
      const BarcodeCapture(
        barcodes: [
          Barcode(format: BarcodeFormat.qrCode, rawValue: 'codice-non-valido'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Invalid QR code. Scan a HouseDuties group invite.'),
      findsOneWidget,
    );
  });

  testWidgets('ignora i codici a barre che non sono QR', (tester) async {
    await openScanner(tester);

    fakePlatform.addBarcode(
      const BarcodeCapture(
        barcodes: [
          Barcode(format: BarcodeFormat.ean13, rawValue: '1234567890123'),
        ],
      ),
    );
    await tester.pump();

    expect(
      find.text('Point your camera at a HouseDuties invite QR code.'),
      findsOneWidget,
    );
  });

  testWidgets('restituisce il group ID quando il QR è valido', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    String? result;

    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigatorKey, home: const Scaffold()),
    );

    final navigation = navigatorKey.currentState!.push<String>(
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );

    navigation.then((value) => result = value);

    await tester.pumpAndSettle();

    fakePlatform.addBarcode(
      const BarcodeCapture(
        barcodes: [
          Barcode(
            format: BarcodeFormat.qrCode,
            rawValue: 'houseduties:group:group_123',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(result, 'group_123');
    expect(find.byType(QrScannerPage), findsNothing);
  });

  testWidgets('ignora le scansioni quando la pagina non è in primo piano', (
    tester,
  ) async {
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigatorKey, home: const Scaffold()),
    );

    navigatorKey.currentState!.push<void>(
      MaterialPageRoute(builder: (_) => const QrScannerPage()),
    );
    await tester.pumpAndSettle();

    navigatorKey.currentState!.push<void>(
      MaterialPageRoute(
        builder: (_) => const Scaffold(body: Text('Another page')),
      ),
    );
    await tester.pumpAndSettle();

    fakePlatform.addBarcode(
      const BarcodeCapture(
        barcodes: [
          Barcode(
            format: BarcodeFormat.qrCode,
            rawValue: 'houseduties:group:group_123',
          ),
        ],
      ),
    );
    await tester.pump();

    expect(find.text('Another page'), findsOneWidget);
    expect(find.byType(QrScannerPage, skipOffstage: false), findsOneWidget);
  });

  testWidgets('mostra il messaggio se la fotocamera non è disponibile', (
    tester,
  ) async {
    await fakePlatform.close();

    fakePlatform = FakeMobileScannerPlatform(
      startError: const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
      ),
    );
    MobileScannerPlatform.instance = fakePlatform;

    await openScanner(tester);

    expect(
      find.text(
        'Camera unavailable. Check camera permissions or join using the group ID.',
      ),
      findsOneWidget,
    );
  });
}

class FakeMobileScannerPlatform extends MobileScannerPlatform {
  FakeMobileScannerPlatform({this.startError});

  final MobileScannerException? startError;

  final StreamController<BarcodeCapture?> _barcodeStream =
      StreamController<BarcodeCapture?>.broadcast();

  @override
  Stream<BarcodeCapture?> get barcodesStream => _barcodeStream.stream;

  @override
  Stream<TorchState> get torchStateStream =>
      Stream.value(TorchState.unavailable);

  @override
  Stream<double> get zoomScaleStateStream => Stream.value(1);

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) {
    if (startError != null) {
      return Future.error(startError!);
    }

    return Future.value(
      const MobileScannerViewAttributes(
        cameraDirection: CameraFacing.back,
        currentTorchMode: TorchState.unavailable,
        size: Size(200, 200),
        numberOfCameras: 1,
      ),
    );
  }

  @override
  Widget buildCameraView() {
    return const SizedBox.square(dimension: 100);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}

  void addBarcode(BarcodeCapture capture) {
    _barcodeStream.add(capture);
  }

  Future<void> close() async {
    if (!_barcodeStream.isClosed) {
      await _barcodeStream.close();
    }
  }
}
