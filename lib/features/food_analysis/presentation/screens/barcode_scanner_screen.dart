
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_cubit.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

class BarcodeScannerScreen extends StatefulWidget {
  const BarcodeScannerScreen({
    super.key,
  });

  @override
  State<BarcodeScannerScreen> createState() =>
      _BarcodeScannerScreenState();
}

class _BarcodeScannerScreenState
    extends State<BarcodeScannerScreen>
    with WidgetsBindingObserver {
  final MobileScannerController _controller =
  MobileScannerController(
    autoStart: false,
    facing: CameraFacing.back,
    detectionSpeed: DetectionSpeed.noDuplicates,
    formats: const [
      BarcodeFormat.ean8,
      BarcodeFormat.ean13,
      BarcodeFormat.upcA,
      BarcodeFormat.itf14,
    ],
    returnImage: false,
  );

  bool _hasScanned = false;

  bool _cameraActionInProgress = false;

  bool _isDisposing = false;

  bool _isAppActive = true;

  bool _isRetryingCamera = false;

  bool _isStartingCamera = false;

  MobileScannerErrorCode? _cameraErrorCode;

  Future<void> _cameraQueue = Future<void>.value();

  // --------------------------------------------------
  // Camera lifecycle initialization.
  // --------------------------------------------------

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    final lifecycleState =
        WidgetsBinding.instance.lifecycleState;

    _isAppActive =
        lifecycleState == null ||
            lifecycleState == AppLifecycleState.resumed;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDisposing) return;

      unawaited(_syncCamera());
    });
  }

  // --------------------------------------------------
  // Serialize camera operations.
  // --------------------------------------------------

  Future<void> _enqueueCameraOperation(
      Future<void> Function() operation,
      ) {
    final next = _cameraQueue.then<void>((_) async {
      await operation();
    });

    _cameraQueue = next.then<void>(
          (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );

    return next;
  }

  // --------------------------------------------------
  // Camera error state.
  // --------------------------------------------------

  void _setCameraError(
      MobileScannerErrorCode? errorCode,
      ) {
    if (!mounted ||
        _isDisposing ||
        _cameraErrorCode == errorCode) {
      return;
    }

    setState(() {
      _cameraErrorCode = errorCode;
    });
  }

  // --------------------------------------------------
  // Start camera safely.
  // --------------------------------------------------

  Future<void> _startCamera() async {
    if (!mounted ||
        _isDisposing ||
        _hasScanned ||
        !_isAppActive ||
        _isStartingCamera) {
      return;
    }

    _isStartingCamera = true;

    try {
      _setCameraError(null);

      await _controller.start();

      if (!mounted || _isDisposing) return;

      final scannerState = _controller.value;

      if (scannerState.error != null) {
        _setCameraError(
          scannerState.error!.errorCode,
        );
      } else if (scannerState.isRunning) {
        _setCameraError(null);
      } else if (!scannerState.hasCameraPermission) {
        _setCameraError(
          MobileScannerErrorCode.permissionDenied,
        );
      } else {
        _setCameraError(
          MobileScannerErrorCode.genericError,
        );
      }

      // Lifecycle may change during initialization.

      if (_isDisposing ||
          !_isAppActive ||
          _hasScanned) {
        if (_controller.value.isRunning) {
          await _controller.stop();
        }
      }
    } on MobileScannerException catch (error) {
      _setCameraError(error.errorCode);

      debugPrint(
        'Barcode camera error: ${error.errorCode}',
      );
    } catch (error, stackTrace) {
      _setCameraError(
        MobileScannerErrorCode.genericError,
      );

      debugPrint(
        'Unable to start barcode camera: $error',
      );

      debugPrintStack(
        stackTrace: stackTrace,
      );
    } finally {
      _isStartingCamera = false;
    }
  }

  // --------------------------------------------------
  // Synchronize camera lifecycle.
  // --------------------------------------------------

  Future<void> _syncCamera() {
    return _enqueueCameraOperation(() async {
      if (!mounted || _isDisposing) return;

      final shouldRun =
          _isAppActive && !_hasScanned;

      try {
        if (shouldRun) {
          if (_cameraErrorCode != null) {
            return;
          }

          if (!_controller.value.isRunning) {
            await _startCamera();
          }
        } else {
          if (_controller.value.isRunning) {
            await _controller.stop();
          }
        }
      } catch (error, stackTrace) {
        debugPrint(
          'Barcode camera lifecycle error: $error',
        );

        debugPrintStack(
          stackTrace: stackTrace,
        );
      }
    });
  }

  // --------------------------------------------------
  // Application lifecycle observer.
  // --------------------------------------------------

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (_isDisposing || _hasScanned) return;

    _isAppActive =
        state == AppLifecycleState.resumed;

    // Permission dialogs temporarily change the
    // application lifecycle during initialization.

    if (_isStartingCamera) {
      return;
    }

    if (!_isAppActive &&
        !_controller.value.hasCameraPermission) {
      return;
    }

    // Avoid repeatedly requesting permission
    // after the user has denied it.
    //
    // The user can grant permission in settings
    // and explicitly retry the camera.

    unawaited(_syncCamera());
  }

  // --------------------------------------------------
  // Retry camera initialization.
  // --------------------------------------------------

  Future<void> _retryCamera() async {
    if (!mounted ||
        _isDisposing ||
        _hasScanned ||
        !_isAppActive ||
        _isRetryingCamera ||
        _cameraActionInProgress) {
      return;
    }

    setState(() {
      _isRetryingCamera = true;
    });

    try {
      await _enqueueCameraOperation(() async {
        if (!mounted ||
            _isDisposing ||
            _hasScanned ||
            !_isAppActive) {
          return;
        }

        if (_controller.value.isRunning) {
          await _controller.stop();
        }

        await _startCamera();
      });
    } on MobileScannerException catch (error) {
      _setCameraError(error.errorCode);
    } catch (error) {
      _setCameraError(
        MobileScannerErrorCode.genericError,
      );

      debugPrint(
        'Barcode camera retry failed: $error',
      );
    } finally {
      if (mounted && !_isDisposing) {
        setState(() {
          _isRetryingCamera = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // Barcode detection.
  // --------------------------------------------------

  Future<void> _onDetect(
      BarcodeCapture capture,
      ) async {
    if (!mounted ||
        _isDisposing ||
        _hasScanned ||
        !_isAppActive ||
        _isRetryingCamera ||
        _cameraActionInProgress) {
      return;
    }

    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    for (final barcode in capture.barcodes) {
      final rawValue = barcode.rawValue;

      if (rawValue == null) {
        continue;
      }

      final value =
      BarcodeLookupCubit.normalizeBarcode(
        rawValue,
      );

      if (value.isEmpty ||
          !BarcodeLookupCubit.isValidBarcode(value)) {
        continue;
      }

      // Prevent duplicate barcode detection.

      _hasScanned = true;

      try {
        await _enqueueCameraOperation(() async {
          if (_isDisposing) return;

          if (_controller.value.isRunning) {
            await _controller.stop();
          }
        });
      } catch (error) {
        debugPrint(
          'Unable to stop barcode camera: $error',
        );
      }

      if (!mounted || _isDisposing) {
        return;
      }

      if (ModalRoute.of(context)?.isCurrent != true) {
        _hasScanned = false;

        unawaited(_syncCamera());

        return;
      }

      Navigator.of(context).pop(value);

      return;
    }
  }

  // --------------------------------------------------
  // Safe camera controls.
  // --------------------------------------------------

  Future<void> _runCameraAction(
      Future<void> Function() action,
      ) async {
    if (!mounted ||
        _isDisposing ||
        _hasScanned ||
        !_isAppActive ||
        _isRetryingCamera ||
        _cameraActionInProgress ||
        !_controller.value.isRunning) {
      return;
    }

    setState(() {
      _cameraActionInProgress = true;
    });

    try {
      await _enqueueCameraOperation(() async {
        if (!mounted ||
            _isDisposing ||
            _hasScanned ||
            !_isAppActive ||
            !_controller.value.isRunning) {
          return;
        }

        await action();
      });
    } catch (_) {
      if (!mounted || _isDisposing) {
        return;
      }

      final l10n = AppLocalizations.of(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.cameraActionFailed,
          ),
        ),
      );
    } finally {
      if (mounted && !_isDisposing) {
        setState(() {
          _cameraActionInProgress = false;
        });
      }
    }
  }

  // --------------------------------------------------
  // Camera error UI.
  // --------------------------------------------------

  Widget _buildCameraError(
      BuildContext context,
      MobileScannerErrorCode errorCode,
      ) {
    final l10n = AppLocalizations.of(context);

    final isPermissionDenied =
        errorCode ==
            MobileScannerErrorCode.permissionDenied;

    final isUnsupported =
        errorCode ==
            MobileScannerErrorCode.unsupported;

    final String title;

    final String description;

    final IconData icon;

    if (isPermissionDenied) {
      title = l10n.barcodeCameraPermissionDenied;

      description =
          l10n.barcodeCameraPermissionInstructions;

      icon = Icons.lock_outline_rounded;
    } else if (isUnsupported) {
      title = l10n.cameraUnavailable;

      description =
          l10n.barcodeCameraUnsupported;

      icon = Icons.no_photography_outlined;
    } else {
      title = l10n.cameraUnavailable;

      description = l10n.barcodeCameraError;

      icon = Icons.videocam_off_outlined;
    }

    return ColoredBox(
      color: const Color(0xFF242B26),

      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Container(
                width: 76,
                height: 76,

                decoration: BoxDecoration(
                  color: Colors.white.withValues(
                    alpha: 0.08,
                  ),

                  shape: BoxShape.circle,
                ),

                child: Icon(
                  icon,

                  size: 38,

                  color: isPermissionDenied
                      ? const Color(0xFFFFCA68)
                      : Colors.white70,
                ),
              ),

              const SizedBox(height: 20),

              Text(
                title,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                description,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),

              if (!isUnsupported) ...[
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,

                  child: FilledButton.icon(
                    onPressed: _isRetryingCamera
                        ? null
                        : () {
                      unawaited(
                        _retryCamera(),
                      );
                    },

                    icon: _isRetryingCamera
                        ? const SizedBox(
                      width: 18,
                      height: 18,

                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                      ),
                    )
                        : const Icon(
                      Icons.refresh_rounded,
                    ),

                    label: Text(
                      l10n.barcodeCameraRetry,

                      textAlign: TextAlign.center,
                    ),

                    style: FilledButton.styleFrom(
                      backgroundColor:
                      const Color(0xFF167D5A),

                      foregroundColor: Colors.white,

                      padding:
                      const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),

                      shape: RoundedRectangleBorder(
                        borderRadius:
                        BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // --------------------------------------------------
  // Release camera resources.
  // --------------------------------------------------

  @override
  void dispose() {
    _isDisposing = true;

    _hasScanned = true;

    _isAppActive = false;

    WidgetsBinding.instance.removeObserver(this);

    unawaited(
      _enqueueCameraOperation(() async {
        try {
          if (_controller.value.isRunning) {
            await _controller.stop();
          }
        } catch (error) {
          debugPrint(
            'Camera stop during disposal failed: $error',
          );
        } finally {
          try {
            await _controller.dispose();
          } catch (error) {
            debugPrint(
              'Camera disposal failed: $error',
            );
          }
        }
      }),
    );

    super.dispose();
  }

  // --------------------------------------------------
  // Scanner screen.
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    const accentColor = Color(0xFF4FE5AB);

    return Scaffold(
      backgroundColor: const Color(0xFF101411),

      appBar: AppBar(
        backgroundColor: const Color(0xFF101411),

        foregroundColor: Colors.white,

        elevation: 0,

        surfaceTintColor: Colors.transparent,

        title: Text(
          l10n.scanBarcode,

          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),

      body: SafeArea(
        top: false,

        child: Column(
          children: [
            // Camera preview.

            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  0,
                ),

                child: ClipRRect(
                  borderRadius:
                  BorderRadius.circular(24),

                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final scanWindow =
                      Rect.fromCenter(
                        center: Offset(
                          constraints.maxWidth / 2,
                          constraints.maxHeight / 2,
                        ),

                        width:
                        constraints.maxWidth * 0.82,

                        height:
                        (constraints.maxHeight * 0.42)
                            .clamp(1.0, 170.0)
                            .toDouble(),
                      );

                      return Stack(
                        fit: StackFit.expand,

                        children: [
                          MobileScanner(
                            controller: _controller,

                            useAppLifecycleState: false,

                            fit: BoxFit.cover,

                            scanWindow: scanWindow,

                            onDetect: (capture) {
                              unawaited(
                                _onDetect(capture),
                              );
                            },

                            errorBuilder:
                                (context, error) {
                              return const ColoredBox(
                                color:
                                Color(0xFF242B26),
                              );
                            },
                          ),

                          // Camera status and overlay.

                          ValueListenableBuilder<
                              MobileScannerState>(
                            valueListenable:
                            _controller,

                            builder:
                                (context, state, child) {
                              final errorCode =
                                  _cameraErrorCode ??
                                      state.error?.errorCode;

                              if (errorCode != null) {
                                return _buildCameraError(
                                  context,
                                  errorCode,
                                );
                              }

                              if (!state.isRunning) {
                                if (_isAppActive &&
                                    !_hasScanned) {
                                  return const Center(
                                    child:
                                    CircularProgressIndicator(
                                      color: accentColor,
                                    ),
                                  );
                                }

                                return const SizedBox.shrink();
                              }

                              return IgnorePointer(
                                child: CustomPaint(
                                  painter:
                                  _BarcodeOverlayPainter(
                                    scanWindow:
                                    scanWindow,

                                    borderColor:
                                    accentColor,
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Scanner instructions.

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
              ),

              child: Text(
                l10n.barcodeScannerInstruction,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),

            const SizedBox(height: 8),

            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 24,
              ),

              child: Text(
                l10n.barcodeScannerSubtitle,

                textAlign: TextAlign.center,

                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Camera controls.

            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,

              builder: (context, state, child) {
                final torchAvailable =
                    state.torchState == TorchState.on ||
                        state.torchState == TorchState.off;

                final controlsEnabled =
                    state.isRunning &&
                        state.error == null &&
                        _cameraErrorCode == null &&
                        _isAppActive &&
                        !_isDisposing &&
                        !_isRetryingCamera &&
                        !_cameraActionInProgress &&
                        !_hasScanned;

                return Row(
                  mainAxisAlignment:
                  MainAxisAlignment.center,

                  children: [
                    _CameraControlButton(
                      icon: state.torchState ==
                          TorchState.on
                          ? Icons.flash_on_rounded
                          : Icons.flash_off_rounded,

                      label: l10n.toggleFlash,

                      active: state.torchState ==
                          TorchState.on,

                      onPressed:
                      controlsEnabled && torchAvailable
                          ? () => _runCameraAction(
                        _controller.toggleTorch,
                      )
                          : null,
                    ),

                    const SizedBox(width: 28),

                    _CameraControlButton(
                      icon:
                      Icons.flip_camera_android_rounded,

                      label: l10n.switchCamera,

                      onPressed: controlsEnabled
                          ? () => _runCameraAction(
                            () =>
                            _controller.switchCamera(),
                      )
                          : null,
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 20),

            // Manual barcode input fallback.

            Padding(
              padding: const EdgeInsets.fromLTRB(
                20,
                0,
                20,
                20,
              ),

              child: SizedBox(
                width: double.infinity,
                height: 50,

                child: OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },

                  icon: const Icon(
                    Icons.keyboard_alt_outlined,
                  ),

                  label: Text(
                    l10n.enterBarcodeManually,
                  ),

                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white,

                    side: const BorderSide(
                      color: Colors.white38,
                    ),

                    shape: RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --------------------------------------------------
// Camera control button.
// --------------------------------------------------

class _CameraControlButton extends StatelessWidget {
  final IconData icon;

  final String label;

  final bool active;

  final VoidCallback? onPressed;

  const _CameraControlButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          tooltip: label,

          onPressed: onPressed,

          style: IconButton.styleFrom(
            backgroundColor: active
                ? const Color(0xFF167D5A)
                : const Color(0xFF303632),

            foregroundColor: Colors.white,

            disabledForegroundColor:
            Colors.white30,

            minimumSize: const Size(52, 52),
          ),

          icon: Icon(
            icon,
            size: 26,
          ),
        ),

        const SizedBox(height: 6),

        Text(
          label,

          style: const TextStyle(
            color: Colors.white70,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

// --------------------------------------------------
// Barcode scanner overlay painter.
// --------------------------------------------------

class _BarcodeOverlayPainter extends CustomPainter {
  final Rect scanWindow;

  final Color borderColor;

  const _BarcodeOverlayPainter({
    required this.scanWindow,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outerPath = Path()
      ..addRect(
        Offset.zero & size,
      );

    final innerPath = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          scanWindow,
          const Radius.circular(18),
        ),
      );

    final overlayPath = Path.combine(
      PathOperation.difference,
      outerPath,
      innerPath,
    );

    canvas.drawPath(
      overlayPath,

      Paint()
        ..color = Colors.black.withValues(
          alpha: 0.55,
        ),
    );

    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final left = scanWindow.left;

    final top = scanWindow.top;

    final right = scanWindow.right;

    final bottom = scanWindow.bottom;

    const cornerLength = 26.0;

    final corners = Path()

    // Top left.
      ..moveTo(left, top + cornerLength)
      ..lineTo(left, top)
      ..lineTo(left + cornerLength, top)

    // Top right.
      ..moveTo(right - cornerLength, top)
      ..lineTo(right, top)
      ..lineTo(right, top + cornerLength)

    // Bottom left.
      ..moveTo(left, bottom - cornerLength)
      ..lineTo(left, bottom)
      ..lineTo(left + cornerLength, bottom)

    // Bottom right.
      ..moveTo(right - cornerLength, bottom)
      ..lineTo(right, bottom)
      ..lineTo(right, bottom - cornerLength);

    canvas.drawPath(
      corners,
      borderPaint,
    );

    final scanLinePaint = Paint()
      ..color = borderColor
      ..strokeWidth = 1.5;

    canvas.drawLine(
      Offset(
        left + 8,
        scanWindow.center.dy,
      ),

      Offset(
        right - 8,
        scanWindow.center.dy,
      ),

      scanLinePaint,
    );
  }

  @override
  bool shouldRepaint(
      covariant _BarcodeOverlayPainter oldDelegate,
      ) {
    return oldDelegate.scanWindow != scanWindow ||
        oldDelegate.borderColor != borderColor;
  }
}
