import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';

/// Payment SDK Bridge Service
///
/// Communicates with the native Android POS Payment SDK
/// via MethodChannel to process donations.
class PaymentSdkBridge {
  static const _channel = MethodChannel('charity_indent');
  static const _setTerminalCredentialsMethod = 'SET_TERMINAL_CREDENTIALS';

  /// Configure the Payment SDK
  ///
  /// Should be called once at app startup before any payment attempts.
  /// Returns true if configuration was successful.
  static Future<bool> configure() async {
    try {
      final result = await _channel.invokeMethod('CONFIGURE');

      if (result is Map) {
        final ok = result['ok'] as bool? ?? false;
        final message = result['message'] as String? ?? '';

        debugPrint('✅ Payment SDK configured: $message');
        return ok;
      }

      return false;
    } on PlatformException catch (e) {
      debugPrint(
        '❌ Payment SDK configuration failed: ${e.code} - ${e.message}',
      );
      return false;
    } catch (e) {
      debugPrint('❌ Payment SDK configuration error: $e');
      return false;
    }
  }

  static Future<bool> setTerminalCredentials({
    required String apiBaseUrl,
    required String deviceCode,
    required String username,
    required String password,
    bool forceRefresh = false,
  }) async {
    try {
      final result = await _channel
          .invokeMethod(_setTerminalCredentialsMethod, {
            'apiBaseUrl': apiBaseUrl,
            'deviceCode': deviceCode,
            'username': username,
            'password': password,
            'forceRefresh': forceRefresh,
          });

      if (result is Map) {
        final ok = result['ok'] as bool? ?? false;
        if (ok) {
          debugPrint('✅ Terminal credentials synced to native layer');
        }
        return ok;
      }

      return false;
    } on PlatformException catch (e) {
      debugPrint(
        '❌ Failed to sync terminal credentials: ${e.code} - ${e.message}',
      );
      return false;
    } catch (e) {
      debugPrint('❌ Unexpected credential sync error: $e');
      return false;
    }
  }

  /// Check if SDK is initialized
  static Future<bool> isInitialized() async {
    try {
      final result = await _channel.invokeMethod('GET_SDK_STATUS');

      if (result is Map) {
        return result['initialized'] as bool? ?? false;
      }

      return false;
    } catch (e) {
      debugPrint('⚠️ Failed to check SDK status: $e');
      return false;
    }
  }

  static Future<bool> resetLoginSession() async {
    try {
      final result = await _channel.invokeMethod('RESET_LOGIN_SESSION');

      if (result is Map) {
        return result['ok'] == true;
      }
      return false;
    } on PlatformException catch (e) {
      debugPrint('RESET_LOGIN_SESSION error: ${e.code} ${e.message}');
      return false;
    } catch (e) {
      debugPrint('RESET_LOGIN_SESSION exception: $e');
      return false;
    }
  }

  /// Process a payment transaction
  ///
  /// Parameters:
  /// - [amountBaisa]: Total amount in Baisa (e.g., 1000 = 1.000 OMR)
  /// - [tipsBaisa]: Optional tip amount in Baisa (default: 0)
  ///
  /// Returns a [PaymentResult] containing transaction details.
  static Future<PaymentResult> processPayment({
    required int amountBaisa,
    int tipsBaisa = 0,
  }) async {
    // Validation
    if (amountBaisa <= 0) {
      return PaymentResult.error(
        code: 'INVALID_AMOUNT',
        message: 'Amount must be greater than 0',
      );
    }

    try {
      final result = await _channel.invokeMethod('PAYMENT', {
        'amount': amountBaisa,
        'tips': tipsBaisa,
      });

      if (result is Map) {
        return PaymentResult.fromMap(result);
      }

      return PaymentResult.error(
        code: 'INVALID_RESPONSE',
        message: 'Received invalid response from payment SDK',
      );
    } on PlatformException catch (e) {
      debugPrint('❌ Payment failed: ${e.code} - ${e.message}');

      // Handle specific error codes
      if (e.code == 'PAYMENT_CANCELLED' || e.code == 'PAY_CANCELED') {
        return PaymentResult.cancelled();
      }

      if (e.code == 'BUSY') {
        return PaymentResult.error(
          code: 'BUSY',
          message: 'Another payment is already in progress',
        );
      }

      return PaymentResult.error(
        code: e.code,
        message: e.message ?? 'Payment failed',
      );
    } catch (e) {
      debugPrint('❌ Payment error: $e');
      return PaymentResult.error(
        code: 'UNKNOWN_ERROR',
        message: 'An unexpected error occurred: $e',
      );
    }
  }
}

/// Payment Result Model
///
/// Represents the outcome of a payment transaction.
class PaymentResult {
  final PaymentStatus status;
  final String? transactionId;
  final String? rrn; // Retrieval Reference Number
  final String? approvalCode;
  final String? amount;
  final String? tipAmount;
  final String? cardNumber; // Masked
  final String? cardType;
  final String? timestamp;
  final String? terminalId;
  final String? merchantId;
  final String? responseCode;
  final String? responseMessage;
  final String? errorCode;
  final String? errorMessage;
  final Map<String, dynamic>? rawData;

  PaymentResult({
    required this.status,
    this.transactionId,
    this.rrn,
    this.approvalCode,
    this.amount,
    this.tipAmount,
    this.cardNumber,
    this.cardType,
    this.timestamp,
    this.terminalId,
    this.merchantId,
    this.responseCode,
    this.responseMessage,
    this.errorCode,
    this.errorMessage,
    this.rawData,
  });

  /// Create a successful payment result
  factory PaymentResult.fromMap(Map<dynamic, dynamic> map) {
    // Determine status based on response
    final rawStatus = map['status'];
    final statusStr = rawStatus?.toString().toLowerCase();
    final responseCode = map['responseCode']?.toString();

    PaymentStatus status;
    if (rawStatus == true ||
        statusStr == 'true' ||
        statusStr == 'success' ||
        statusStr == 'successful' ||
        responseCode == '00') {
      status = PaymentStatus.success;
    } else if (statusStr == 'cancelled' || statusStr == 'canceled') {
      status = PaymentStatus.cancelled;
    } else {
      status = PaymentStatus.failed;
    }

    return PaymentResult(
      status: status,
      transactionId: map['transactionId']?.toString(),
      rrn: map['rrn']?.toString(),
      approvalCode: map['approvalCode']?.toString(),
      amount: map['amount']?.toString(),
      tipAmount: map['tipAmount']?.toString(),
      cardNumber: map['cardNumber']?.toString(),
      cardType: map['cardType']?.toString(),
      timestamp: map['timestamp']?.toString(),
      terminalId: map['terminalId']?.toString(),
      merchantId: map['merchantId']?.toString(),
      responseCode: map['responseCode']?.toString(),
      responseMessage: map['responseMessage']?.toString(),
      errorCode: map['errorCode']?.toString(),
      errorMessage:
          map['errorMessage']?.toString() ??
          map['message']?.toString() ??
          map['response_description']?.toString(),
      rawData: Map<String, dynamic>.from(map),
    );
  }

  /// Create a cancelled payment result
  factory PaymentResult.cancelled() {
    return PaymentResult(
      status: PaymentStatus.cancelled,
      errorMessage: 'Payment was cancelled by user',
    );
  }

  /// Create an error payment result
  factory PaymentResult.error({required String code, required String message}) {
    return PaymentResult(
      status: PaymentStatus.failed,
      errorCode: code,
      errorMessage: message,
    );
  }

  /// Check if payment was successful
  bool get isSuccess => status == PaymentStatus.success;

  /// Check if payment was cancelled
  bool get isCancelled => status == PaymentStatus.cancelled;

  /// Check if payment failed
  bool get isFailed => status == PaymentStatus.failed;

  /// Get amount in OMR (converts from Baisa if needed)
  double? get amountInOmr {
    if (amount == null) return null;

    final baisa = int.tryParse(amount!);
    if (baisa == null) return null;

    return baisa / 1000.0;
  }

  /// Get tip amount in OMR
  double? get tipAmountInOmr {
    if (tipAmount == null) return null;

    final baisa = int.tryParse(tipAmount!);
    if (baisa == null) return null;

    return baisa / 1000.0;
  }

  @override
  String toString() {
    return 'PaymentResult(status: $status, transactionId: $transactionId, '
        'amount: $amount, errorCode: $errorCode, errorMessage: $errorMessage)';
  }
}

/// Payment Status Enum
enum PaymentStatus { success, failed, cancelled }

/// Extension for easier status checking
extension PaymentStatusExtension on PaymentStatus {
  String get displayName {
    switch (this) {
      case PaymentStatus.success:
        return 'Success';
      case PaymentStatus.failed:
        return 'Failed';
      case PaymentStatus.cancelled:
        return 'Cancelled';
    }
  }

  bool get isSuccess => this == PaymentStatus.success;
  bool get isFailed => this == PaymentStatus.failed;
  bool get isCancelled => this == PaymentStatus.cancelled;
}
