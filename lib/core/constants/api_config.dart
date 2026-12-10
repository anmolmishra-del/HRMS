class EnvironmentConfig {
  final String key;
  final String name;
  final List<String> keywords;
  final String baseUrl;
  final String dbName;

  const EnvironmentConfig({
    required this.key,
    required this.name,
    required this.keywords,
    required this.baseUrl,
    required this.dbName,
  });
}

class ApiConfig {
  ApiConfig._();

  // ---------------------------------------------------------
  // ENVIRONMENT CONFIGURATIONS
  // ---------------------------------------------------------

  static const List<EnvironmentConfig> environments = [
    EnvironmentConfig(
      key: 'ftpp',
      name: 'FTPP Test',
      keywords: ['ftpp', 'ftps', 'pmtt'],
      baseUrl: 'https://test.ftprotech.in/',
      dbName: 'pmt_test',
    ),
    EnvironmentConfig(
      key: 'sriv_uat',
      name: 'SRIV UAT',
      keywords: ['sriv', 'uatt', 'sri1'],
      baseUrl: 'https://uat.srivyn.in/',
      dbName: 'srivyn_uat_db',
    ),
    EnvironmentConfig(
      key: 'sriv_test',
      name: 'SRIV Test',
      keywords: ['test', 'stag', 'tst1'],
      baseUrl: 'https://test.srivyn.in/',
      dbName: 'srivyn_test',
    ),
     EnvironmentConfig(
      key: 'loca',
      name: 'Local Development',
      keywords: ['loca', 'dev', 'localhost'],
      baseUrl: 'http://192.168.88.52:2001/',
      dbName: 'srivyn_uat_dump_12_26_db',
    ),
  ];

  static EnvironmentConfig _currentEnvironment = environments[1];

  static EnvironmentConfig get currentEnvironment => _currentEnvironment;

  static void setEnvironment(EnvironmentConfig env) {
    _currentEnvironment = env;
  }

  static EnvironmentConfig get defaultEnvironment => environments[1];

  static EnvironmentConfig getByKeyword(String? input) {
    if (input == null || input.trim().isEmpty) return defaultEnvironment;
    final cleaned = input.trim().toLowerCase();
    for (final env in environments) {
      if (env.key.toLowerCase() == cleaned) return env;
      for (final kw in env.keywords) {
        if (kw.toLowerCase() == cleaned) return env;
      }
    }
    for (final env in environments) {
      for (final kw in env.keywords) {
        if (kw.toLowerCase().contains(cleaned) ||
            cleaned.contains(kw.toLowerCase())) {
          return env;
        }
      }
    }
    return defaultEnvironment;
  }

  static bool isValidKeyword(String? input) {
    if (input == null) return false;
    final cleaned = input.trim().toLowerCase();
    return environments.any(
      (env) => env.keywords.any((keyword) => keyword.toLowerCase() == cleaned),
    );
  }

  static EnvironmentConfig getByKey(String? key) => getByKeyword(key);

  static String get baseUrl => _currentEnvironment.baseUrl;
  static String get dbName => _currentEnvironment.dbName;
}
