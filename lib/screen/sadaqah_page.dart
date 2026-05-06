import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:video_player/video_player.dart';
import '../config/app_config.dart';
import '../models/donation.dart';
import '../providers/donation_providers.dart';
import '../services/bank_device_service.dart';
import '../services/payment_sdk_bridge.dart';
import '../services/local_storage_service.dart';
import 'dhofar_design_widgets.dart';

import 'package:permission_handler/permission_handler.dart';

const String donationSuccessVideoAsset = 'assets/videos/boy_thankyou.mp4';

bool shouldPlayDonationSuccessVideo(String? status) =>
    (status ?? '').trim().toUpperCase() == 'SUCCESS';

class DonationSuccessVideoDialog extends StatefulWidget {
  final String assetPath;
  final VoidCallback? onFinished;

  const DonationSuccessVideoDialog({
    super.key,
    this.assetPath = donationSuccessVideoAsset,
    this.onFinished,
  });

  @override
  State<DonationSuccessVideoDialog> createState() =>
      _DonationSuccessVideoDialogState();
}

class _DonationSuccessVideoDialogState
    extends State<DonationSuccessVideoDialog> {
  late final VideoPlayerController _controller;
  bool _initialized = false;
  bool _failed = false;
  bool _finishing = false;
  Timer? _fallbackFinishTimer;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.asset(widget.assetPath)
      ..setLooping(false)
      ..addListener(_handleVideoTick);
    _initializeAndPlay();
  }

  Future<void> _initializeAndPlay() async {
    try {
      await _controller.initialize();
      await _controller.setVolume(0);
      if (!mounted) return;
      setState(() => _initialized = true);
      await _controller.play();
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
      _scheduleFallbackFinish();
    }
  }

  void _handleVideoTick() {
    if (_finishing || !_controller.value.isInitialized) return;
    if (_controller.value.hasError) {
      setState(() => _failed = true);
      _scheduleFallbackFinish();
      return;
    }

    final duration = _controller.value.duration;
    if (duration == Duration.zero) return;
    final remaining = duration - _controller.value.position;
    if (remaining <= const Duration(milliseconds: 160)) {
      _finish();
    }
  }

  void _scheduleFallbackFinish() {
    _fallbackFinishTimer?.cancel();
    _fallbackFinishTimer = Timer(const Duration(milliseconds: 1800), _finish);
  }

  void _finish() {
    if (_finishing) return;
    _finishing = true;
    widget.onFinished?.call();
  }

  @override
  void dispose() {
    _fallbackFinishTimer?.cancel();
    _controller.removeListener(_handleVideoTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black,
      child: SizedBox.expand(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: _initialized && !_failed
              ? _FullScreenVideo(controller: _controller)
              : const _DonationVideoFallback(),
        ),
      ),
    );
  }
}

class _FullScreenVideo extends StatelessWidget {
  final VideoPlayerController controller;

  const _FullScreenVideo({required this.controller});

  @override
  Widget build(BuildContext context) {
    final videoSize = controller.value.size;
    final width = videoSize.width > 0 ? videoSize.width : 720.0;
    final height = videoSize.height > 0 ? videoSize.height : 1520.0;

    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: width,
          height: height,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}

class _DonationVideoFallback extends StatelessWidget {
  const _DonationVideoFallback();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: CircularProgressIndicator(
        valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF1EF17F)),
      ),
    );
  }
}

/// ----------------- PAGE -----------------
class SadaqahPage extends ConsumerStatefulWidget {
  const SadaqahPage({super.key});
  @override
  ConsumerState<SadaqahPage> createState() => _SadaqahPageState();
}

class _SadaqahPageState extends ConsumerState<SadaqahPage>
    with TickerProviderStateMixin {
  // Discrete options for the main slider: 1..39 OMR.
  final List<double> _omrSteps = [
    ...Iterable<double>.generate(39, (i) => (i + 1).toDouble()),
  ];

  int _stepIndex = 0; // 0 => 1, 1 => 2, ..., 38 => 39
  bool _isPaying = false; // prevent double-tap + show loading
  bool _sdkReady = false;
  bool _bankDeviceReady = false;
  Timer? _heartbeatTimer;
  Timer? _resultDialogTimer;
  BuildContext? _loadingDialogContext;
  bool _loadingDialogVisible = false;
  bool _resultDialogVisible = false;
  final TextEditingController _deviceCodeController = TextEditingController();
  final FocusNode _deviceCodeFocusNode = FocusNode();
  final BankDeviceService _bankDeviceService = const BankDeviceService();

  static const int _minIndex = 0;
  static const int _maxIndex = 38;

  bool _sliderActive = false;

  // Drag accumulation so 1 step ~ N px of vertical movement
  double _dragAccumulator = 0.0;
  static const double _pixelsPerStep = 22; // feel free to tweak

  late final AnimationController _sparkleCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final AnimationController _pulseCtrl = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
    lowerBound: 0.0,
    upperBound: 1.0,
  );

  bool _dragging = false;

  void _resetAmountControls() {
    if (!mounted) return;

    setState(() {
      _stepIndex = _minIndex; // back to 1 OMR
      _dragAccumulator = 0.0;
      _dragging = false;
    });
  }

  bool _sliderHintVisible = true; // show finger on the slider at first
  bool _dialTapHintVisible = false; // show tap hint on dial only after touch

  // Helpers
  double get _currentOmr => _omrSteps[_stepIndex];
  int get _currentBaisa => (_currentOmr * 1000).round();

  String get _amountLabel => _currentOmr.toInt().toString();

  @override
  void initState() {
    super.initState();

    debugPrint("🟢 SadaqahPage initState");

    WidgetsBinding.instance.addPostFrameCallback((_) {
      debugPrint("🟢 first frame rendered");
      _bootstrapBankDeviceSetup();
    });

    // heartbeat every 2 seconds
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      debugPrint("❤️ UI heartbeat: mounted=$mounted");
    });

    _sparkleCtrl.repeat();
    _pulseCtrl.repeat(reverse: true);
  }

  /// Request storage permission then configure SDK (required by Bank Nizwa SDK, per sample app)
  Future<void> _bootstrapBankDeviceSetup() async {
    final status = await Permission.storage.request();
    if (!status.isGranted) {
      debugPrint('⚠️ Storage permission not granted; SDK may fail to init');
    }
    final activated = await _ensureBankDeviceActivation();
    if (!activated) return;
    await _configurePaymentSdk();
    final initialized = await PaymentSdkBridge.isInitialized();
    if (mounted) {
      setState(() => _sdkReady = initialized);
    }
  }

  /// Configure the Payment SDK
  Future<void> _configurePaymentSdk() async {
    // Optional: don’t re-configure if already initialized
    final already = await PaymentSdkBridge.isInitialized();
    if (already) {
      debugPrint('✅ SDK already initialized');
      return;
    }

    final isConfigured = await PaymentSdkBridge.configure();

    if (isConfigured) {
      debugPrint('✅ Payment SDK configured successfully');
      return;
    }

    debugPrint('⚠️ Payment SDK configuration failed - payments may not work');

    if (!mounted) return;

    // ✅ Safe: doesn’t throw if messenger not ready
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Payment system initialization failed'),
        backgroundColor: Colors.orange,
        duration: Duration(seconds: 3),
      ),
    );
  }

  Future<bool> _ensureBankDeviceActivation({bool forcePrompt = false}) async {
    String? deviceCode = forcePrompt
        ? null
        : (await LocalStorageService.getBankDeviceCode())?.trim();

    while (mounted) {
      if (deviceCode == null || deviceCode.isEmpty) {
        final enteredCode = await _promptForDeviceCode();
        if (enteredCode == null || enteredCode.trim().isEmpty) {
          return false;
        }

        deviceCode = enteredCode.trim().toUpperCase();
      }

      try {
        final credentials = await _bankDeviceService.resolveCredentials(
          deviceCode,
        );
        final synced = await PaymentSdkBridge.setTerminalCredentials(
          apiBaseUrl: AppConfig.apiBaseUrl,
          deviceCode: credentials.deviceCode,
          username: credentials.username,
          password: credentials.password,
          forceRefresh: true,
        );

        if (!synced) {
          throw Exception('Failed to store terminal credentials on device.');
        }

        await LocalStorageService.saveBankDeviceCode(credentials.deviceCode);

        if (mounted) {
          setState(() => _bankDeviceReady = true);
        }

        return true;
      } catch (error) {
        await LocalStorageService.clearBankDeviceCode();

        if (!mounted) return false;

        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.showSnackBar(
          SnackBar(
            content: Text('Activation failed: ${_readableErrorMessage(error)}'),
            backgroundColor: Colors.redAccent,
            duration: const Duration(seconds: 3),
          ),
        );

        deviceCode = null;
      }
    }

    return false;
  }

  Future<String?> _promptForDeviceCode() async {
    final initialCode =
        (await LocalStorageService.getBankDeviceCode())?.trim() ?? '';
    if (!mounted) return null;
    _deviceCodeController
      ..text = initialCode
      ..selection = TextSelection.collapsed(offset: initialCode.length);

    final result = await showDialog<String>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (dialogContext) {
        void closeDialog([String? value]) {
          _deviceCodeFocusNode.unfocus();
          FocusManager.instance.primaryFocus?.unfocus();
          Future<void>.delayed(Duration.zero, () {
            if (!dialogContext.mounted) return;
            final navigator = Navigator.of(dialogContext, rootNavigator: true);
            if (navigator.canPop()) {
              navigator.pop(value);
            }
          });
        }

        const deepGreen = Color(0xFF0F5130);
        const brightGreen = Color(0xFF1EF17F);
        const gold = Color(0xFFC6A04E);
        const warmGold = Color(0xFFE8C56D);
        const panel = Color(0xFF181B1D);
        const panelSoft = Color(0xFF242927);

        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(dialogContext).viewInsets.bottom * 0.35,
            ),
            child: Container(
              width: 440,
              padding: const EdgeInsets.all(1.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(34),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    warmGold.withOpacity(0.95),
                    brightGreen.withOpacity(0.88),
                    Colors.white.withOpacity(0.52),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.58),
                    blurRadius: 42,
                    offset: const Offset(0, 22),
                  ),
                  BoxShadow(
                    color: brightGreen.withOpacity(0.18),
                    blurRadius: 56,
                    spreadRadius: 7,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF222724), panel, Color(0xFF111314)],
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: -86,
                        right: -72,
                        child: Container(
                          width: 190,
                          height: 190,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: brightGreen.withOpacity(0.12),
                          ),
                        ),
                      ),
                      Positioned(
                        bottom: -76,
                        left: -64,
                        child: Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: warmGold.withOpacity(0.12),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 92,
                        left: 24,
                        right: 24,
                        child: Container(
                          height: 1,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.transparent,
                                Colors.white.withOpacity(0.18),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 74,
                                    height: 58,
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(18),
                                      boxShadow: [
                                        BoxShadow(
                                          color: brightGreen.withOpacity(0.22),
                                          blurRadius: 24,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: Image.asset(
                                      'assets/brand/mithqal_logo.png',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: deepGreen.withOpacity(0.50),
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                            border: Border.all(
                                              color: brightGreen.withOpacity(
                                                0.25,
                                              ),
                                            ),
                                          ),
                                          child: const Text(
                                            'BANK NIZWA TERMINAL',
                                            style: TextStyle(
                                              color: Color(0xFFEAF7EF),
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                              letterSpacing: 1.1,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        const Text(
                                          'Device Activation',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 24,
                                            height: 1,
                                            fontWeight: FontWeight.w900,
                                            letterSpacing: -0.4,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 26),
                              Text(
                                'Enter the dashboard code to sync the Bank Nizwa username and password for this POS device.',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.76),
                                  fontSize: 14.5,
                                  height: 1.45,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  color: panelSoft.withOpacity(0.88),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.10),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.24),
                                      blurRadius: 18,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: TextField(
                                  controller: _deviceCodeController,
                                  focusNode: _deviceCodeFocusNode,
                                  autofocus: true,
                                  textCapitalization:
                                      TextCapitalization.characters,
                                  textInputAction: TextInputAction.done,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.4,
                                  ),
                                  cursorColor: brightGreen,
                                  decoration: InputDecoration(
                                    labelText: 'Activation code',
                                    hintText: 'BNZ-XXXXXXXX',
                                    prefixIcon: Container(
                                      margin: const EdgeInsets.only(right: 10),
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: LinearGradient(
                                          colors: [brightGreen, gold],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.key_rounded,
                                        color: Colors.black,
                                      ),
                                    ),
                                    suffixIcon: const Icon(
                                      Icons.security_rounded,
                                      color: warmGold,
                                    ),
                                    labelStyle: TextStyle(
                                      color: Colors.white.withOpacity(0.68),
                                      fontWeight: FontWeight.w800,
                                    ),
                                    hintStyle: TextStyle(
                                      color: Colors.white.withOpacity(0.24),
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 1,
                                    ),
                                    filled: true,
                                    fillColor: Colors.black.withOpacity(0.26),
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 18,
                                      vertical: 18,
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      borderSide: BorderSide(
                                        color: Colors.white.withOpacity(0.10),
                                      ),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(18),
                                      borderSide: const BorderSide(
                                        color: brightGreen,
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  onSubmitted: (value) => closeDialog(value),
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 13,
                                  vertical: 11,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.055),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: Colors.white.withOpacity(0.08),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.lock_rounded,
                                      size: 17,
                                      color: warmGold.withOpacity(0.95),
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        'After activation, this device keeps using the synced credentials for payments.',
                                        style: TextStyle(
                                          color: Colors.white.withOpacity(0.66),
                                          fontSize: 12.5,
                                          height: 1.25,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 22),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.white,
                                        side: BorderSide(
                                          color: Colors.white.withOpacity(0.20),
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 15,
                                        ),
                                      ),
                                      onPressed: () => closeDialog(),
                                      child: const Text(
                                        'Cancel',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        gradient: const LinearGradient(
                                          colors: [
                                            Color(0xFF22E47A),
                                            Color(0xFFE8C56D),
                                          ],
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: brightGreen.withOpacity(
                                              0.28,
                                            ),
                                            blurRadius: 18,
                                            offset: const Offset(0, 10),
                                          ),
                                        ],
                                      ),
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          foregroundColor: const Color(
                                            0xFF102017,
                                          ),
                                          elevation: 0,
                                          shadowColor: Colors.transparent,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 15,
                                          ),
                                        ),
                                        onPressed: () => closeDialog(
                                          _deviceCodeController.text,
                                        ),
                                        child: const Text(
                                          'Continue',
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    _deviceCodeFocusNode.unfocus();
    return result;
  }

  String _readableErrorMessage(Object error) {
    final message = error.toString().replaceFirst('Exception: ', '').trim();
    return message.isEmpty ? 'Please try again.' : message;
  }

  String _paymentFailureMessage(PaymentResult result) {
    final raw = result.rawData ?? const <String, dynamic>{};
    final values = <String?>[
      result.errorMessage,
      result.responseMessage,
      raw['message']?.toString(),
      raw['response_description']?.toString(),
      raw['responseDescription']?.toString(),
      result.errorCode,
    ];

    return values
        .whereType<String>()
        .map((value) => value.trim())
        .firstWhere(
          (value) => value.isNotEmpty,
          orElse: () => 'Payment failed',
        );
  }

  bool _isBankAccountLockedMessage(String message) {
    final normalized = message.toLowerCase();
    return normalized.contains('account is locked') ||
        normalized.contains('account locked') ||
        (normalized.contains('locked') &&
            (normalized.contains('account') ||
                normalized.contains('forget') ||
                normalized.contains('reset')));
  }

  Future<void> _resetBankLoginSessionAfterLock() async {
    final reset = await PaymentSdkBridge.resetLoginSession();

    if (mounted) {
      setState(() {
        _sdkReady = false;
        _bankDeviceReady = false;
      });
    }

    final deviceCode = (await LocalStorageService.getBankDeviceCode())?.trim();
    if (deviceCode != null && deviceCode.isNotEmpty) {
      try {
        final credentials = await _bankDeviceService.resolveCredentials(
          deviceCode,
        );
        final synced = await PaymentSdkBridge.setTerminalCredentials(
          apiBaseUrl: AppConfig.apiBaseUrl,
          deviceCode: credentials.deviceCode,
          username: credentials.username,
          password: credentials.password,
          forceRefresh: true,
        );

        if (synced && mounted) {
          setState(() => _bankDeviceReady = true);
        }
      } catch (error) {
        debugPrint(
          'Failed to re-sync Bank Nizwa credentials after reset: $error',
        );
      }
    }

    if (!mounted) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          reset
              ? 'Bank Nizwa login session reset. Please retry the payment.'
              : 'Could not reset Bank Nizwa login session. Ask Bank Nizwa to unlock/reset the UAT user.',
        ),
        backgroundColor: reset ? Colors.orange : Colors.redAccent,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<bool> _ensurePaymentReady() async {
    if (_bankDeviceReady && _sdkReady) {
      return true;
    }

    if (!_bankDeviceReady) {
      final activated = await _ensureBankDeviceActivation();
      if (!activated) {
        return false;
      }
    }

    await _configurePaymentSdk();
    final initialized = await PaymentSdkBridge.isInitialized();

    if (mounted) {
      setState(() => _sdkReady = initialized);
    }

    return initialized;
  }

  void _onSliderStart() {
    // First time user touches the slider → hide slider hint, show dial tap hint
    if (_sliderHintVisible || !_dialTapHintVisible) {
      setState(() {
        _sliderHintVisible = false;
        _dialTapHintVisible = true;
        _sliderActive = true;
      });
    }
    _startSparkles();
  }

  void _onSliderEnd() {
    // When we finish sliding, hide the tap hint and show the slider hint again
    setState(() {
      _sliderHintVisible = true;
      _dialTapHintVisible = false;
      _sliderActive = false;
    });
    _stopSparkles();
  }

  void _onDialTap() {
    // User understood the tap → hide the hint permanently
    setState(() => _dialTapHintVisible = false);
    _payAndDonate(_currentBaisa / 1000.0);
  }

  void _onDialDragStart() {
    // If they drag on the dial, they also understood it → hide hint
    setState(() => _dialTapHintVisible = false);
    _startSparkles();
  }

  void _startSparkles() {
    _dragAccumulator = 0;
    setState(() {
      _dragging = true; // stronger ripples
    });
  }

  void _stopSparkles() {
    setState(() {
      _dragging = false; // back to gentle ripples
    });
    _dragAccumulator = 0;
  }

  bool _showLoadingDialogSafely() {
    if (!mounted || _loadingDialogVisible) return true;

    _loadingDialogVisible = true;

    unawaited(
      showDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: false,
        barrierColor: Colors.black.withOpacity(0.6),
        builder: (dialogContext) {
          _loadingDialogContext = dialogContext;

          return const Center(child: DhofarPaymentLoadingDialog());
        },
      ).whenComplete(() {
        _loadingDialogContext = null;
        _loadingDialogVisible = false;
      }),
    );

    return true;
  }

  void _dismissLoadingDialogSafely() {
    if (!_loadingDialogVisible) return;

    final dialogContext = _loadingDialogContext;
    _loadingDialogContext = null;
    _loadingDialogVisible = false;

    if (dialogContext == null) return;

    final navigator = Navigator.of(dialogContext, rootNavigator: true);
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  Future<void> _showDonationSuccessVideo() {
    if (!mounted) return Future<void>.value();

    return showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      barrierLabel: 'Donation success video',
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (ctx, animation, secondaryAnimation) {
        return DonationSuccessVideoDialog(
          onFinished: () {
            final navigator = Navigator.of(ctx, rootNavigator: true);
            if (navigator.canPop()) {
              navigator.pop();
            }
          },
        );
      },
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    );
  }

  bool _showResultDialogSafely({
    required bool success,
    required double omrAmount,
    String? errorMessage,
  }) {
    if (!mounted || _resultDialogVisible) return true;

    _resultDialogVisible = true;
    _resultDialogTimer?.cancel();
    _resultDialogTimer = Timer(const Duration(seconds: 3), () {
      if (!mounted || !_resultDialogVisible) return;

      final navigator = Navigator.of(context, rootNavigator: true);
      if (navigator.canPop()) {
        navigator.pop();
      }
    });

    unawaited(
      showGeneralDialog<void>(
        context: context,
        useRootNavigator: true,
        barrierDismissible: true,
        barrierLabel: 'Donation result',
        barrierColor: Colors.black.withOpacity(0.7),
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (ctx, a1, a2) => const SizedBox.shrink(),
        transitionBuilder: (ctx, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutBack,
          );

          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: curved,
              child: Center(
                child: DhofarDonationResultDialog(
                  success: success,
                  omrAmount: omrAmount,
                  errorMessage: errorMessage,
                  onClose: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          );
        },
      ).whenComplete(() {
        _resultDialogTimer?.cancel();
        _resultDialogTimer = null;
        _resultDialogVisible = false;
      }),
    );

    return true;
  }

  void _showLoadingDialog() {
    if (_showLoadingDialogSafely()) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (_) {
        return Center(
          child: Container(
            padding: const EdgeInsets.all(24),
            margin: const EdgeInsets.symmetric(horizontal: 40),
            decoration: BoxDecoration(
              color: const Color(0xFF1E1F23),
              borderRadius: BorderRadius.circular(24),
              boxShadow: const [
                BoxShadow(
                  color: Colors.black54,
                  blurRadius: 24,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 56,
                  width: 56,
                  child: CircularProgressIndicator(
                    strokeWidth: 4,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF1EF17F),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Processing your donation…',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showResultDialog({
    required bool success,
    required double omrAmount,
    String? errorMessage,
  }) {
    if (_showResultDialogSafely(
      success: success,
      omrAmount: omrAmount,
      errorMessage: errorMessage,
    )) {
      return;
    }

    // 1) Show the dialog
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Donation result',
      barrierColor: Colors.black.withOpacity(0.7),
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (ctx, a1, a2) => const SizedBox.shrink(),
      transitionBuilder: (ctx, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );

        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: curved,
            child: Center(
              child: Container(
                padding: const EdgeInsets.all(24),
                margin: const EdgeInsets.symmetric(horizontal: 32),
                decoration: BoxDecoration(
                  color: const Color(0xFF1E1F23),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black54,
                      blurRadius: 24,
                      offset: Offset(0, 12),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      success
                          ? Icons.check_circle_rounded
                          : Icons.error_rounded,
                      size: 64,
                      color: success
                          ? const Color(0xFF1EF17F)
                          : Colors.redAccent,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      success ? 'Thank you!' : 'Something went wrong',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      success
                          ? 'Your donation of OMR ${omrAmount.toStringAsFixed(3)} has been received.'
                          : (errorMessage ??
                                'Please try again or contact support.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.85),
                        fontSize: 16,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1EF17F),
                        foregroundColor: Colors.black,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 12,
                        ),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text(
                        'Close',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );

    // 2) Auto-dismiss after 3 seconds
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      final navigator = Navigator.of(context, rootNavigator: true);
      if (navigator.canPop()) {
        navigator.pop();
      }
    });
  }

  String get _dialSubtitle {
    // If amount is 1 OMR or more ➜ show Riyal
    if (_currentOmr >= 1.0) {
      return 'Riyal / ريال';
    }
    // Below 1 ➜ show Baisa
    return 'Baisa / بيسة';
  }

  Widget _build720x1280Canvas(BuildContext context) {
    const stageWidth = 720.0;
    const quickDiameter = 260.0;
    const dialDiameter = 340.0;
    const centerX = stageWidth / 2;

    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(color: Color.fromARGB(255, 48, 48, 47)),
          ),
        ),

        Positioned(
          top: 88,
          left: 0,
          right: 0,
          child: Center(
            child: Image.asset(
              'assets/brand/mithqallogo.png',
              height: 58,
              fit: BoxFit.contain,
            ),
          ),
        ),

        Positioned(
          top: 156,
          left: 0,
          right: 0,
          child: Divider(color: Colors.white.withOpacity(.15), height: 1),
        ),

        Positioned(
          top: 174,
          left: 0,
          right: 0,
          child: Text(
            'Sadaqah / صدقة',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: .2,
              fontSize: 42,
            ),
          ),
        ),

        Positioned(
          top: 240,
          left: centerX - quickDiameter / 2,
          child: _QuickCircle(
            diameter: quickDiameter,
            innerColor: const Color(0xFF1EF17F),
            value: '5.000',
            sub: 'Riyal / ريال',
            activeTextColor: Colors.black.withOpacity(.85),
            onTap: () => _payAndDonate(5.000),
          ),
        ),

        Positioned(
          top: 512,
          left: centerX - dialDiameter / 2,
          child: AnimatedBuilder(
            animation: Listenable.merge([_sparkleCtrl, _pulseCtrl]),
            builder: (context, _) {
              return DhofarDialWithSparkles(
                diameter: dialDiameter,
                valueText: _amountLabel,
                subtitle: _dialSubtitle,
                dragging: _dragging,
                sliderActive: _sliderActive,
                progress: _sparkleCtrl.value,
                pulse: _pulseCtrl.value,
                showTapHint: _dialTapHintVisible,
                onTap: _onDialTap,
                onDragStart: _onDialDragStart,
                onDragUpdate: (dy) {
                  _dragAccumulator += dy;

                  while (_dragAccumulator <= -_pixelsPerStep &&
                      _stepIndex < _maxIndex) {
                    _dragAccumulator += _pixelsPerStep;
                    _stepIndex++;
                  }
                  while (_dragAccumulator >= _pixelsPerStep &&
                      _stepIndex > _minIndex) {
                    _dragAccumulator -= _pixelsPerStep;
                    _stepIndex--;
                  }
                  setState(() {});
                },
                onDragEnd: _stopSparkles,
              );
            },
          ),
        ),

        Positioned(
          top: 864,
          left: centerX - quickDiameter / 2,
          child: _QuickCircle(
            diameter: quickDiameter,
            innerColor: const Color(0xFF1EF17F),
            value: '0.100',
            sub: 'Baisa / بيسة',
            activeTextColor: Colors.black.withOpacity(.85),
            onTap: () => _payAndDonate(0.100),
          ),
        ),

        Positioned(
          top: 1140,
          left: 0,
          right: 0,
          child: Divider(
            color: Colors.white.withOpacity(0.15),
            height: 1,
            thickness: 5,
          ),
        ),

        Positioned(
          top: 1160,
          left: 28,
          right: 28,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Image.asset('assets/sponsors/sirajlogo.png', height: 52),
              const Spacer(),
              Text(
                'Powered by',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withOpacity(.9),
                  fontWeight: FontWeight.w700,
                  fontSize: 28,
                ),
              ),
              const Spacer(),
              Image.asset('assets/sponsors/sohar.png', height: 52),
            ],
          ),
        ),

        Positioned(
          right: 55,
          top: 388,
          child: SizedBox(
            height: 570,
            width: 130,
            child: DhofarAmountSlider(
              minIndex: _minIndex,
              maxIndex: _maxIndex,
              currentIndex: _stepIndex,
              onIndexChanged: (newIndex) {
                setState(() {
                  _stepIndex = newIndex.clamp(_minIndex, _maxIndex);
                });
              },
              onSlideStart: _onSliderStart,
              onSlideEnd: _onSliderEnd,
              showHint: _sliderHintVisible,
            ),
          ),
        ),
      ],
    );
  }

  // Kept as a short-term fallback while matching the new fixed 720x1280 layout.
  // ignore: unused_element
  Widget _unusedPreviousBuild720x1280Canvas(BuildContext context) {
    return Stack(
      children: [
        // background
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(color: Color.fromARGB(255, 48, 48, 47)),
          ),
        ),

        // MAIN CONTENT (no scrolling)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const SizedBox(height: 64),
              // Logo
              Image.asset(
                'assets/brand/mithqallogo.png',
                height: 60,
                fit: BoxFit.contain,
              ),

              const SizedBox(height: 10),
              Divider(color: Colors.white.withOpacity(.15), height: 1),
              const SizedBox(height: 18),

              // Title
              Text(
                'Sadaqah / صدقة',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .2,
                ),
              ),

              const Spacer(),

              // Top quick 0.100
              _QuickCircle(
                diameter: 200,
                innerColor: const Color(0xFF1EF17F),
                value: '0.100',
                sub: 'Baisa / بيسة',
                activeTextColor: Colors.black.withOpacity(.85),
                onTap: () => _payAndDonate(0.100),
              ),

              const SizedBox(height: 26),

              // Center dial (ONLY this rebuilds with animation ticks)
              AnimatedBuilder(
                animation: Listenable.merge([_sparkleCtrl, _pulseCtrl]),
                builder: (context, _) {
                  return DhofarDialWithSparkles(
                    diameter: 270,
                    valueText: _amountLabel,
                    subtitle: _dialSubtitle,
                    dragging: _dragging,
                    sliderActive: _sliderActive,
                    progress: _sparkleCtrl.value,
                    pulse: _pulseCtrl.value,
                    showTapHint: _dialTapHintVisible,
                    onTap: _onDialTap,
                    onDragStart: _onDialDragStart,
                    onDragUpdate: (dy) {
                      _dragAccumulator += dy;

                      while (_dragAccumulator <= -_pixelsPerStep &&
                          _stepIndex < _maxIndex) {
                        _dragAccumulator += _pixelsPerStep;
                        _stepIndex++;
                      }
                      while (_dragAccumulator >= _pixelsPerStep &&
                          _stepIndex > _minIndex) {
                        _dragAccumulator -= _pixelsPerStep;
                        _stepIndex--;
                      }
                      setState(() {});
                    },
                    onDragEnd: _stopSparkles,
                  );
                },
              ),

              const SizedBox(height: 26),

              // Bottom quick 1.000
              _QuickCircle(
                diameter: 200,
                innerColor: const Color(0xFF1EF17F),
                value: '1.000',
                sub: 'Riyal / ريال',
                activeTextColor: Colors.black.withOpacity(.85),
                onTap: () => _payAndDonate(1.000),
              ),

              const Spacer(),

              Divider(
                color: Colors.white.withOpacity(0.15),
                height: 1,
                thickness: 5,
              ),
              const SizedBox(height: 12),

              // Sponsors
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Image.asset('assets/sponsors/sirajlogo.png', height: 48),
                  const Spacer(),
                  Text(
                    'Powered by',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withOpacity(.9),
                      fontWeight: FontWeight.w600,
                      fontSize: 18,
                    ),
                  ),
                  const Spacer(),
                  Image.asset('assets/sponsors/sohar.png', height: 48),
                ],
              ),

              const SizedBox(height: 10),
            ],
          ),
        ),

        // SLIDER (fixed position)
        Positioned(
          right: 28,
          top: 418,
          child: SizedBox(
            height: 580,
            width: 90,
            child: DhofarAmountSlider(
              minIndex: _minIndex,
              maxIndex: _maxIndex,
              currentIndex: _stepIndex,
              onIndexChanged: (newIndex) {
                setState(() {
                  _stepIndex = newIndex.clamp(_minIndex, _maxIndex);
                });
              },
              onSlideStart: _onSliderStart,
              onSlideEnd: _onSliderEnd,
              showHint: _sliderHintVisible,
            ),
          ),
        ),
      ],
    );
  }

  Map<String, dynamic> _bankNizwaReceiptFromResult(
    PaymentResult result, {
    required String status,
    required String message,
  }) {
    final receipt = <String, dynamic>{};
    result.rawData?.forEach((key, value) {
      receipt[key.toString()] = value;
    });

    receipt.putIfAbsent('status', () => status == 'success');
    receipt.putIfAbsent('message', () => message);
    receipt['_charity_status'] = status;

    return receipt;
  }

  Future<void> _syncBankNizwaPaymentResult({
    required String? deviceIdentifier,
    required double amountOmr,
    required PaymentResult result,
    required String status,
    required String message,
  }) async {
    if (deviceIdentifier == null || deviceIdentifier.isEmpty) {
      debugPrint(
        'âš ï¸ Skipping Bank Nizwa sync because device code is not configured',
      );
      return;
    }

    final donation = Donation(
      id: deviceIdentifier,
      amount: amountOmr,
      timestamp: DateTime.now(),
      transactionId: result.transactionId,
      rrn: result.rrn,
      approvalCode: result.approvalCode,
      cardType: result.cardType,
      cardNumber: result.cardNumber,
      terminalId: result.terminalId,
      responseCode: result.responseCode,
      responseMessage: result.responseMessage ?? message,
      status: status,
      receipt: _bankNizwaReceiptFromResult(
        result,
        status: status,
        message: message,
      ),
    );

    try {
      await ref.read(donationsProvider.notifier).addDonation(ref, donation);
    } catch (error) {
      debugPrint('âš ï¸ Bank Nizwa donation sync failed: $error');
    }
  }

  /// Process payment and save donation
  Future<void> _payAndDonate(double amountOmr) async {
    if (_isPaying) return;

    final ready = await _ensurePaymentReady();
    if (!ready) {
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        messenger?.showSnackBar(
          const SnackBar(
            content: Text(
              'Device activation is required before taking payments.',
            ),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 3),
          ),
        );
      }
      return;
    }

    setState(() => _isPaying = true);
    _showLoadingDialog();

    try {
      // Get location for donation record

      final deviceIdentifier =
          (await LocalStorageService.getBankDeviceCode())?.trim() ??
          (await LocalStorageService.getKioskNumber())?.trim();

      // Convert OMR to Baisa for payment
      final amountBaisa = (amountOmr * 1000).round();

      // Process payment through SDK
      final result = await PaymentSdkBridge.processPayment(
        amountBaisa: amountBaisa,
        tipsBaisa: 0, // No tips for donations
      );

      _dismissLoadingDialogSafely();

      // Handle payment result
      if (result.isSuccess) {
        // Convert Position to DonationLocation if available
        DonationLocation? donationLocation;

        // Create donation record using your existing model structure
        if (deviceIdentifier != null && deviceIdentifier.isNotEmpty) {
          final donation = Donation(
            id: deviceIdentifier,
            amount: amountOmr,
            timestamp: DateTime.now(),
            location: donationLocation,
            transactionId: result.transactionId,
            rrn: result.rrn,
            approvalCode: result.approvalCode,
            cardType: result.cardType,
            cardNumber: result.cardNumber,
            terminalId: result.terminalId,
            responseCode: result.responseCode ?? '00',
            responseMessage: result.responseMessage ?? 'Payment successful',
            status: 'success',
            receipt: _bankNizwaReceiptFromResult(
              result,
              status: 'success',
              message: result.responseMessage ?? 'Payment successful',
            ),
          );

          try {
            await ref
                .read(donationsProvider.notifier)
                .addDonation(ref, donation);
          } catch (e) {
            debugPrint('⚠️ Donation sync failed after successful payment: $e');
          }
        } else {
          debugPrint(
            '⚠️ Skipping donation sync because kiosk number is not configured',
          );
        }

        if (mounted) {
          await _showDonationSuccessVideo();
        }

        _resetAmountControls();
      } else if (result.isCancelled) {
        await _syncBankNizwaPaymentResult(
          deviceIdentifier: deviceIdentifier,
          amountOmr: amountOmr,
          result: result,
          status: 'Cancelled',
          message: 'Payment was cancelled',
        );

        // User cancelled - show message
        if (mounted) {
          _showResultDialog(
            success: false,
            omrAmount: amountOmr,
            errorMessage: 'Payment was cancelled',
          );
        }
        _resetAmountControls();
      } else {
        final failureMessage = _paymentFailureMessage(result);
        debugPrint(
          '⚠️ Payment failed before donation sync: '
          '${result.errorCode ?? 'UNKNOWN'} $failureMessage',
        );

        final isLockedAccount = _isBankAccountLockedMessage(failureMessage);
        if (isLockedAccount) {
          await _resetBankLoginSessionAfterLock();
        }

        await _syncBankNizwaPaymentResult(
          deviceIdentifier: deviceIdentifier,
          amountOmr: amountOmr,
          result: result,
          status: 'fail',
          message: failureMessage,
        );

        if (mounted) {
          _showResultDialog(
            success: false,
            omrAmount: amountOmr,
            errorMessage: isLockedAccount
                ? 'Bank Nizwa account is locked. I reset the local SDK session; retry once. If it still shows locked, Bank Nizwa must unlock/reset the UAT user.'
                : failureMessage,
          );
        }
        _resetAmountControls();
      }
    } catch (e) {
      final errorMessage = _readableErrorMessage(e);
      final isLockedAccount = _isBankAccountLockedMessage(errorMessage);
      debugPrint('❌ Payment error: $e');

      _dismissLoadingDialogSafely();

      if (isLockedAccount) {
        await _resetBankLoginSessionAfterLock();
      }

      // Show error dialog
      if (mounted) {
        _showResultDialog(
          success: false,
          omrAmount: amountOmr,
          errorMessage: isLockedAccount
              ? 'Bank Nizwa account is locked. I reset the local SDK session; retry once. If it still shows locked, Bank Nizwa must unlock/reset the UAT user.'
              : 'An unexpected error occurred: $errorMessage',
        );
      }
      _resetAmountControls();
    } finally {
      if (mounted) {
        setState(() => _isPaying = false);
      }
    }
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    _resultDialogTimer?.cancel();
    _deviceCodeFocusNode.dispose();
    _deviceCodeController.dispose();
    _sparkleCtrl.dispose();
    _pulseCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const designW = 720.0;
    const designH = 1280.0;

    return Scaffold(
      backgroundColor: const Color.fromARGB(255, 48, 48, 47),
      body: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.fill,
          alignment: Alignment.center,
          child: SizedBox(
            width: designW,
            height: designH,
            child: _build720x1280Canvas(context),
          ),
        ),
      ),
    );
  }
}

/// ----------------- WIDGETS -----------------

class _QuickCircle extends StatelessWidget {
  final double diameter;
  final Color innerColor;
  final String value;
  final String sub;
  final Color activeTextColor;
  final VoidCallback onTap;

  const _QuickCircle({
    required this.diameter,
    required this.innerColor,
    required this.value,
    required this.sub,
    required this.activeTextColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: diameter,
        height: diameter,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // halo
            Container(
              width: diameter,
              height: diameter,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.white30,
                    blurRadius: 22,
                    spreadRadius: 4,
                  ),
                  BoxShadow(
                    color: Colors.white10,
                    blurRadius: 44,
                    spreadRadius: 8,
                  ),
                ],
              ),
            ),
            // circle + ring
            Container(
              width: diameter,
              height: diameter,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 6),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black26,
                    blurRadius: 16,
                    offset: Offset(0, 10),
                  ),
                ],
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      value,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(
                            color: activeTextColor,
                            fontWeight: FontWeight.w900,
                            fontSize: diameter * 0.21,
                          ),
                    ),
                    SizedBox(height: diameter * 0.03),
                    Text(
                      sub,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: activeTextColor.withOpacity(.8),
                        fontWeight: FontWeight.w700,
                        fontSize: diameter * 0.085,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Kept temporarily as a fallback while the Dhofar design widgets are verified.
// ignore: unused_element
class _DialWithSparkles extends StatelessWidget {
  final double diameter;
  final String valueText;
  final String subtitle;
  final bool dragging;
  final bool sliderActive;
  final double progress;
  final double pulse;
  final bool showTapHint;
  final VoidCallback onTap;
  final VoidCallback onDragStart;
  final void Function(double dy) onDragUpdate;
  final VoidCallback onDragEnd;

  const _DialWithSparkles({
    required this.diameter,
    required this.valueText,
    required this.subtitle,
    required this.dragging,
    required this.sliderActive,
    required this.progress,
    required this.pulse,
    required this.showTapHint,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    final scale = 0.96 + pulse * 0.04;
    final bool anyInteraction = sliderActive || dragging;

    final CustomPainter sparklePainter = anyInteraction
        ? _OldSparklePainter(progress: progress, active: true)
        : _NewSparklePainter(progress: progress, active: false);

    return GestureDetector(
      onTap: onTap,
      onVerticalDragStart: (_) => onDragStart(),
      onVerticalDragUpdate: (d) => onDragUpdate(d.delta.dy),
      onVerticalDragEnd: (_) => onDragEnd(),
      child: Transform.scale(
        scale: scale,
        child: SizedBox(
          width: diameter,
          height: diameter,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(size: Size.square(diameter), painter: sparklePainter),
              Container(
                width: diameter - 6,
                height: diameter - 6,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color.fromARGB(51, 255, 248, 248),
                      blurRadius: 28,
                      spreadRadius: 1,
                      offset: Offset(0, 14),
                    ),
                    BoxShadow(
                      color: Color(0x22000000),
                      blurRadius: 56,
                      spreadRadius: 6,
                      offset: Offset(0, 20),
                    ),
                  ],
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color.fromARGB(255, 255, 255, 255),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.10),
                        blurRadius: 16,
                        spreadRadius: -4,
                        offset: const Offset(0, 6),
                      ),
                      BoxShadow(
                        color: Colors.white.withOpacity(0.4),
                        blurRadius: 22,
                        spreadRadius: 10,
                      ),
                    ],
                    border: Border.all(
                      color: const Color.fromARGB(
                        255,
                        129,
                        201,
                        133,
                      ).withOpacity(0.9),
                      width: 8,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        valueText,
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: Colors.black87,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                              fontSize: 60,
                            ),
                      ),
                      Text(
                        subtitle,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.black.withOpacity(.75),
                              fontWeight: FontWeight.w700,
                              fontSize: 22,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                top: diameter * (0.04 + pulse * 0.01),
                left: 0,
                right: 0,
                child: const Icon(
                  Icons.keyboard_arrow_up_rounded,
                  size: 55,
                  color: Colors.black87,
                ),
              ),
              Positioned(
                bottom: diameter * (0.04 + pulse * 0.01),
                left: 0,
                right: 0,
                child: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 55,
                  color: Colors.black87,
                ),
              ),
              if (showTapHint)
                Positioned(
                  bottom: diameter * 0.16,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(child: _TapPulse(pulse: pulse)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TapPulse extends StatelessWidget {
  final double pulse;

  const _TapPulse({required this.pulse});

  @override
  Widget build(BuildContext context) {
    final outerScale = 1.0 + pulse * 0.35;
    final outerOpacity = 0.7 * (1.0 - pulse);
    final innerScale = 0.9 + pulse * 0.1;

    return SizedBox(
      width: 80,
      height: 80,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: outerOpacity,
            child: Transform.scale(
              scale: outerScale,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.black.withOpacity(0.20),
                    width: 3,
                  ),
                ),
              ),
            ),
          ),
          Transform.scale(
            scale: innerScale,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.55),
                shape: BoxShape.circle,
              ),
            ),
          ),
          const Icon(Icons.touch_app_rounded, color: Colors.white, size: 30),
        ],
      ),
    );
  }
}

class _AmountSlider extends StatefulWidget {
  final int minIndex;
  final int maxIndex;
  final int currentIndex;
  final ValueChanged<int> onIndexChanged;
  final VoidCallback onSlideStart;
  final VoidCallback onSlideEnd;
  final bool showHint;

  const _AmountSlider({
    required this.minIndex,
    required this.maxIndex,
    required this.currentIndex,
    required this.onIndexChanged,
    required this.onSlideStart,
    required this.onSlideEnd,
    required this.showHint,
  });

  @override
  State<_AmountSlider> createState() => _AmountSliderState();
}

class _AmountSliderState extends State<_AmountSlider>
    with SingleTickerProviderStateMixin {
  static const double _thumbSize = 60.0;
  static const double _padding = 16.0;

  late final AnimationController _hintCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();

  bool _isDragging = false;

  @override
  void dispose() {
    _hintCtrl.dispose();
    super.dispose();
  }

  void _updateFromLocalOffset(Offset localPosition, double height) {
    final totalSteps = (widget.maxIndex - widget.minIndex).toDouble().clamp(
      1.0,
      double.infinity,
    );

    final double minCenter = _padding + _thumbSize / 2;
    final double maxCenter = height - _padding - _thumbSize / 2;
    final double centerRange = (maxCenter - minCenter).clamp(
      1.0,
      double.infinity,
    );

    final double y = localPosition.dy.clamp(minCenter, maxCenter);
    final double t = (maxCenter - y) / centerRange;

    final double newIndexDouble = widget.minIndex + t * totalSteps;
    final int newIndex = newIndexDouble.round().clamp(
      widget.minIndex,
      widget.maxIndex,
    );

    if (newIndex != widget.currentIndex) {
      widget.onIndexChanged(newIndex);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final double height = constraints.maxHeight;
        final double minCenter = _padding + _thumbSize / 2;
        final double maxCenter = height - _padding - _thumbSize / 2;
        final double centerRange = (maxCenter - minCenter).clamp(
          1.0,
          double.infinity,
        );

        final double totalSteps = (widget.maxIndex - widget.minIndex)
            .toDouble()
            .clamp(1.0, double.infinity);

        final double t = (widget.currentIndex - widget.minIndex) / totalSteps;
        final double centerY = maxCenter - t * centerRange;
        final double trackTop = minCenter;
        final double trackHeight = centerRange;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (details) {
            _isDragging = true;
            widget.onSlideStart();
            setState(() {});
            _updateFromLocalOffset(details.localPosition, height);
          },
          onVerticalDragUpdate: (details) =>
              _updateFromLocalOffset(details.localPosition, height),
          onVerticalDragEnd: (_) {
            _isDragging = false;
            widget.onSlideEnd();
            setState(() {});
          },
          onVerticalDragCancel: () {
            _isDragging = false;
            widget.onSlideEnd();
            setState(() {});
          },
          onTapDown: (details) {
            _isDragging = true;
            widget.onSlideStart();
            setState(() {});
            _updateFromLocalOffset(details.localPosition, height);
          },
          onTapUp: (_) {
            _isDragging = false;
            widget.onSlideEnd();
            setState(() {});
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(right: 40),
                  width: 70,
                  height: 2,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                      colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: trackTop,
                child: Container(
                  width: 14,
                  height: trackHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(999),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black87,
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutQuad,
                right: -_thumbSize / 4,
                top: centerY - _thumbSize / 2,
                child: AnimatedScale(
                  duration: const Duration(milliseconds: 120),
                  scale: _isDragging ? 1.08 : 1.0,
                  child: Container(
                    width: _thumbSize,
                    height: _thumbSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFF1EF17F), Color(0xFFC6A04E)],
                      ),
                      border: Border.all(
                        color: _isDragging
                            ? const Color(0xFFFFFFFF)
                            : const Color(0xFFEFEFEF),
                        width: 2.5,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black54,
                          blurRadius: 14,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (widget.showHint)
                AnimatedBuilder(
                  animation: _hintCtrl,
                  builder: (context, child) {
                    final easedProgress = Curves.easeInOutCubic.transform(
                      _hintCtrl.value,
                    );
                    final slideHintSize = math.max(_thumbSize * 1.06, 76.0);
                    final slideHintHeight = slideHintSize * 1.2;
                    final slideDistance = math.max(_thumbSize * 1.32, 88.0);
                    final startOffset = (_thumbSize - slideHintHeight) / 2;
                    final double currentYOffset =
                        startOffset - (easedProgress * slideDistance);
                    final baseOpacity = _fadeInOut(
                      _hintCtrl.value,
                      fadeInEnd: 0.14,
                      fadeOutStart: 0.76,
                    );
                    final opacity = _hintCtrl.value < 0.16
                        ? 0.48 + baseOpacity * 0.52
                        : baseOpacity;
                    final double thumbBaseTop = centerY - _thumbSize / 2;
                    final hintRight =
                        -_thumbSize / 4 + (_thumbSize - slideHintSize) / 2;

                    return Positioned(
                      right: hintRight,
                      top: thumbBaseTop + currentYOffset,
                      child: IgnorePointer(
                        child: Opacity(
                          opacity: opacity,
                          child: SlideGestureHint(
                            progress: _hintCtrl.value,
                            size: slideHintSize,
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }
}

double _unitInterval(double value) => value.clamp(0.0, 1.0).toDouble();

double _fadeInOut(
  double value, {
  double fadeInEnd = 0.18,
  double fadeOutStart = 0.72,
}) {
  final t = _unitInterval(value);
  if (t <= fadeInEnd) return (t / fadeInEnd).clamp(0.0, 1.0);
  if (t >= fadeOutStart) {
    return ((1.0 - t) / (1.0 - fadeOutStart)).clamp(0.0, 1.0);
  }
  return 1.0;
}

class SlideGestureHint extends StatelessWidget {
  final double progress;
  final double size;

  const SlideGestureHint({
    super.key,
    required this.progress,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    final t = _unitInterval(progress);
    final lift = Curves.easeInOutCubic.transform(t);
    final handPress = math.sin(t * math.pi).abs();

    return SizedBox(
      width: size,
      height: size * 1.2,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _SlideGestureMotionWavePainter(
                progress: progress,
                intensity: 0.82,
              ),
            ),
          ),
          Positioned(
            bottom: size * (0.08 + lift * 0.16),
            child: Transform.rotate(
              angle: -0.18,
              child: Transform.scale(
                scale: 0.96 + handPress * 0.08,
                child: _GestureHandMark(progress: progress, size: size),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlideGestureMotionWavePainter extends CustomPainter {
  final double progress;
  final double intensity;

  const _SlideGestureMotionWavePainter({
    required this.progress,
    required this.intensity,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final green = const Color(0xFF1EF17F);
    final gold = const Color(0xFFC6A04E);
    final cyan = const Color(0xFF4FC3F7);
    final centerX = size.width * 0.5;
    final bottomY = size.height * 0.82;
    final topY = size.height * 0.16;

    for (var i = 0; i < 4; i++) {
      final phase = (progress + i * 0.18) % 1.0;
      final y = bottomY - (bottomY - topY) * phase;
      final opacity =
          _fadeInOut(phase, fadeInEnd: 0.08, fadeOutStart: 0.64) * intensity;
      if (opacity <= 0.01) continue;

      final start = Offset(centerX, y + size.height * 0.12);
      final end = Offset(centerX, y);
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            green.withOpacity(opacity * 0.0),
            cyan.withOpacity(opacity * 0.58),
            gold.withOpacity(opacity * 0.82),
          ],
        ).createShader(Rect.fromPoints(start, end))
        ..strokeWidth = 2.4 + i * 0.35
        ..strokeCap = StrokeCap.round;

      canvas.drawLine(start, end, paint);

      final dropPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = Colors.white.withOpacity(opacity * 0.74);
      canvas.drawCircle(end, 2.6 + i * 0.25, dropPaint);
    }

    for (var i = 0; i < 2; i++) {
      final ringProgress = (progress + i * 0.36) % 1.0;
      final ringOpacity =
          _fadeInOut(ringProgress, fadeInEnd: 0.05, fadeOutStart: 0.55) *
          intensity;
      final radius = size.width * (0.12 + ringProgress * 0.28);
      final ringPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = cyan.withOpacity(ringOpacity * 0.42);

      canvas.drawCircle(Offset(centerX, bottomY), radius, ringPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SlideGestureMotionWavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.intensity != intensity;
}

class _GestureHandMark extends StatelessWidget {
  final double progress;
  final double size;

  const _GestureHandMark({required this.progress, required this.size});

  @override
  Widget build(BuildContext context) {
    final wobble = math.sin(progress * math.pi * 2) * 0.035;
    final iconSize = size * 0.76;

    return Transform.rotate(
      angle: wobble,
      child: Container(
        width: size * 0.76,
        height: size * 0.76,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const RadialGradient(
            colors: [Colors.white, Color(0xFF1EF17F), Color(0xFFC6A04E)],
            stops: [0.0, 0.48, 1.0],
          ),
          border: Border.all(color: Colors.white, width: 2.2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.26),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
            BoxShadow(
              color: const Color(0xFFC6A04E).withOpacity(0.52),
              blurRadius: 9,
            ),
          ],
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.touch_app_rounded,
              size: iconSize * 0.72,
              color: Colors.black.withOpacity(0.88),
            ),
            Transform.translate(
              offset: Offset(-iconSize * 0.05, -iconSize * 0.05),
              child: Icon(
                Icons.touch_app_rounded,
                size: iconSize * 0.68,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OldSparklePainter extends CustomPainter {
  final double progress;
  final bool active;

  _OldSparklePainter({required this.progress, required this.active});

  final math.Random _rng = math.Random(11);

  @override
  void paint(Canvas canvas, Size size) {
    if (!active) return;

    final center = Offset(size.width / 2, size.height / 2);
    final baseR = size.shortestSide * 0.47;
    final paint = Paint()..style = PaintingStyle.fill;

    for (int ring = 0; ring < 5; ring++) {
      final count = 26 + ring * 6;
      final ringR = baseR + ring * 10 + progress * 12;

      for (int i = 0; i < count; i++) {
        final theta = (i / count) * 2 * math.pi + progress * (1.6 + ring * 0.3);
        final jitter = (_rng.nextDouble() - .5) * 3.2;
        final pos =
            center +
            Offset(math.cos(theta), math.sin(theta)) * (ringR + jitter);

        final radius = 1.3 + _rng.nextDouble() * (ring == 0 ? 1.7 : 1.2);
        final alpha = (0.95 - ring * 0.14).clamp(0.0, 0.95);

        paint.color = const Color(
          0xFFFFFFFF,
        ).withOpacity(alpha * (0.6 + 0.4 * progress));

        canvas.drawCircle(pos, radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _OldSparklePainter old) =>
      old.progress != progress || old.active != active;
}

class _NewSparklePainter extends CustomPainter {
  final double progress;
  final bool active;

  _NewSparklePainter({required this.progress, required this.active});

  final math.Random _rng = math.Random(11);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final double baseR = (size.shortestSide / 2) + 6;

    final int dropletCount = active ? 55 : 30;
    final double maxSpread = size.shortestSide * 0.20;

    final Color dropletColor = const Color(0xFF4FC3F7);
    final double baseAlpha = active ? 0.85 : 0.55;

    final Paint dropletPaint = Paint()..style = PaintingStyle.fill;

    for (int i = 0; i < dropletCount; i++) {
      final double phase = (progress + i * 0.03) % 1.0;
      final double radius = baseR + phase * maxSpread;
      final double angle = _rng.nextDouble() * 2 * math.pi;

      final Offset pos =
          center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);

      final double dropletRadius = 2.0 + phase * 2.3;
      final double opacity = (1.0 - phase) * baseAlpha;

      dropletPaint.color = dropletColor.withOpacity(opacity);
      canvas.drawCircle(pos, dropletRadius, dropletPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _NewSparklePainter old) =>
      old.progress != progress || old.active != active;
}
