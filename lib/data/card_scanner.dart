import 'dart:async';

import 'package:camera/camera.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/card_code.dart';

/// Opens a live camera view until a card code is readable.
///
/// Returns the text that holds it, or null when the user goes back.
Future<String?> scanCardText(BuildContext context) => Navigator.push<String>(
  context,
  MaterialPageRoute(builder: (_) => const _ScannerPage()),
);

class _ScannerPage extends StatefulWidget {
  const _ScannerPage();

  @override
  State<_ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<_ScannerPage>
    with WidgetsBindingObserver {
  final _recognizer = TextRecognizer();
  CameraController? _camera;
  String? _error;
  var _reading = false;
  var _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose();
    _recognizer.close();
    super.dispose();
  }

  /// Releases the camera while the app is in the background.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      final camera = _camera;
      setState(() => _camera = null);
      camera?.dispose();
    } else if (state == AppLifecycleState.resumed && _camera == null) {
      _open();
    }
  }

  Future<void> _open() async {
    try {
      final cameras = await availableCameras();
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
      );
      final camera = CameraController(
        back,
        // The code is tiny: 720p cannot resolve it.
        ResolutionPreset.veryHigh,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );
      await camera.initialize();
      if (!mounted) {
        await camera.dispose();
        return;
      }
      // Zoom lets the phone stay far enough to focus.
      final maxZoom = await camera.getMaxZoomLevel();
      await camera.setZoomLevel(maxZoom < 2 ? maxZoom : 2);
      await camera.startImageStream(
        (frame) => _read(frame, back.sensorOrientation),
      );
      setState(() {
        _camera = camera;
        _error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not open the camera. Check its permission.',
        );
      }
    }
  }

  Future<void> _focus(Offset point) async {
    try {
      await _camera?.setFocusPoint(point);
    } on CameraException {
      // Not every camera can focus on a point.
    }
  }

  /// Reads one frame at a time; frames arriving meanwhile are skipped.
  Future<void> _read(CameraImage frame, int sensorOrientation) async {
    if (_reading || _done) return;
    _reading = true;
    try {
      final plane = frame.planes.first;
      final result = await _recognizer.processImage(
        InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: InputImageMetadata(
            size: Size(frame.width.toDouble(), frame.height.toDouble()),
            rotation:
                InputImageRotationValue.fromRawValue(sensorOrientation) ??
                InputImageRotation.rotation90deg,
            format: InputImageFormat.nv21,
            bytesPerRow: plane.bytesPerRow,
          ),
        ),
      );
      if (mounted && !_done && findCardCodes(result.text).isNotEmpty) {
        _done = true;
        Navigator.pop(context, result.text);
      }
    } catch (_) {
      // A frame that cannot be read is skipped.
    } finally {
      _reading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    return Scaffold(
      appBar: AppBar(title: const Text('Point at the card code')),
      bottomNavigationBar: const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Fill the screen with the card name and its code. Tap to focus.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
      body: Center(
        child: _error != null
            ? Text(_error!)
            : camera == null
            ? const CircularProgressIndicator()
            : CameraPreview(
                camera,
                child: LayoutBuilder(
                  builder: (_, size) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (tap) => _focus(
                      Offset(
                        tap.localPosition.dx / size.maxWidth,
                        tap.localPosition.dy / size.maxHeight,
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
