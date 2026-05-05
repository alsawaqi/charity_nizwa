class BankDeviceCredentials {
  final int deviceId;
  final String deviceCode;
  final String username;
  final String password;
  final int? bankId;
  final String? status;

  const BankDeviceCredentials({
    required this.deviceId,
    required this.deviceCode,
    required this.username,
    required this.password,
    this.bankId,
    this.status,
  });

  factory BankDeviceCredentials.fromJson(Map<String, dynamic> json) {
    return BankDeviceCredentials(
      deviceId: (json['device_id'] as num).toInt(),
      deviceCode: json['device_code'] as String,
      username: json['username'] as String,
      password: json['password'] as String,
      bankId: (json['bank_id'] as num?)?.toInt(),
      status: json['status'] as String?,
    );
  }
}
