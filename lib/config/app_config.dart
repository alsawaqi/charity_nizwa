class AppConfig {
  static const String _rawApiBaseUrl = String.fromEnvironment(
    'CHARITY_API_BASE_URL',
    defaultValue: 'https://api.mithqal.net',
  );

  static String get apiBaseUrl {
    if (_rawApiBaseUrl.endsWith('/')) {
      return _rawApiBaseUrl.substring(0, _rawApiBaseUrl.length - 1);
    }

    return _rawApiBaseUrl;
  }

  static Uri apiUri(String path) {
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return Uri.parse('$apiBaseUrl$normalizedPath');
  }
}
