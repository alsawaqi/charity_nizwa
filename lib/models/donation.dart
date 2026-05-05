//import 'package:equatable/equatable.dart';

class Donation {
  final String id;
  final double amount;
  final DateTime timestamp;
  final DonationLocation? location;

  // Transaction details from POS SDK
  final String? transactionId;
  final String? rrn; // Retrieval Reference Number
  final String? approvalCode;
  final String? cardType; // e.g., "VISA", "MASTERCARD"
  final String? cardNumber; // Masked card number
  final String? terminalId;
  final String? responseCode; // "00" = approved
  final String? responseMessage;
  final String? status;
  final Map<String, dynamic>? receipt;

  Donation({
    required this.id,
    required this.amount,
    required this.timestamp,
    this.location,
    this.transactionId,
    this.rrn,
    this.approvalCode,
    this.cardType,
    this.cardNumber,
    this.terminalId,
    this.responseCode,
    this.responseMessage,
    this.status,
    this.receipt,
  });

  // Convert to JSON for storage
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'amount': amount,
      'timestamp': timestamp.toIso8601String(),
      'location': location?.toJson(),
      'transactionId': transactionId,
      'rrn': rrn,
      'approvalCode': approvalCode,
      'cardType': cardType,
      'cardNumber': cardNumber,
      'terminalId': terminalId,
      'responseCode': responseCode,
      'responseMessage': responseMessage,
      'status': status,
      'receipt': receipt,
      'latitude': location?.latitude,
      'longitude': location?.longitude,
    };
  }

  // Create from JSON
  factory Donation.fromJson(Map<String, dynamic> json) {
    final rawTimestamp =
        json['timestamp']?.toString() ??
        json['created_at']?.toString() ??
        DateTime.now().toIso8601String();
    final rawReceipt = json['receipt'] ?? json['bank_response'];
    final rawAmount = json['amount'] ?? json['total_amount'] ?? 0;
    final amount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse(rawAmount.toString()) ?? 0.0;

    return Donation(
      id:
          json['id']?.toString() ??
          json['device_id']?.toString() ??
          json['device_code']?.toString() ??
          '',
      amount: amount,
      timestamp: DateTime.tryParse(rawTimestamp) ?? DateTime.now(),
      location: json['location'] != null
          ? DonationLocation.fromJson(json['location'] as Map<String, dynamic>)
          : null,
      transactionId: json['transactionId'] as String?,
      rrn: json['rrn'] as String?,
      approvalCode: json['approvalCode'] as String?,
      cardType: json['cardType'] as String?,
      cardNumber: json['cardNumber'] as String?,
      terminalId:
          json['terminalId']?.toString() ?? json['terminal_id']?.toString(),
      responseCode:
          json['responseCode']?.toString() ?? json['response_code']?.toString(),
      responseMessage:
          json['responseMessage']?.toString() ??
          json['response_message']?.toString(),
      status: json['status']?.toString(),
      receipt: rawReceipt is Map ? Map<String, dynamic>.from(rawReceipt) : null,
    );
  }

  /// Check if this was a successful transaction
  bool get isSuccessful => responseCode == '00';

  /// Get a display-friendly card label
  String get cardLabel {
    if (cardType != null && cardNumber != null) {
      return '$cardType ending in ${cardNumber?.substring(cardNumber!.length - 4)}';
    } else if (cardType != null) {
      return cardType!;
    } else if (cardNumber != null) {
      return 'Card ending in ${cardNumber?.substring(cardNumber!.length - 4)}';
    }
    return 'Card payment';
  }

  @override
  String toString() {
    return 'Donation(id: $id, amount: $amount OMR, timestamp: $timestamp, '
        'transactionId: $transactionId, rrn: $rrn)';
  }
}

class DonationLocation {
  final double latitude;
  final double longitude;

  DonationLocation({required this.latitude, required this.longitude});

  Map<String, dynamic> toJson() {
    return {'latitude': latitude, 'longitude': longitude};
  }

  factory DonationLocation.fromJson(Map<String, dynamic> json) {
    return DonationLocation(
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
    );
  }

  @override
  String toString() {
    return 'DonationLocation(lat: $latitude, lng: $longitude)';
  }
}
