import 'package:equatable/equatable.dart';

enum LoginStatus { initial, loading, success, failure }

class LoginState extends Equatable {
  final LoginStatus status;
  final String? errorMessage;
  final String username;
  final String password;
  final bool rememberMe;
  final bool obscurePassword;
  final String? usernameError;
  final String? passwordError;
  final String? environmentError;
  final String selectedEnvKey;
  final String envKeyword;
  final bool isEnvLoading;

  const LoginState({
    this.status = LoginStatus.initial,
    this.errorMessage,
    this.username = '',
    this.password = '',
    this.rememberMe = true,
    this.obscurePassword = true,
    this.usernameError,
    this.passwordError,
    this.environmentError,
    this.selectedEnvKey = 'sriv_uat',
    this.envKeyword = 'sriv',
    this.isEnvLoading = false,
  });

  LoginState copyWith({
    LoginStatus? status,
    String? errorMessage,
    String? username,
    String? password,
    bool? rememberMe,
    bool? obscurePassword,
    String? usernameError,
    String? passwordError,
    String? environmentError,
    bool clearEnvironmentError = false,
    String? selectedEnvKey,
    String? envKeyword,
    bool? isEnvLoading,
  }) {
    return LoginState(
      status: status ?? this.status,
      errorMessage: errorMessage ?? this.errorMessage,
      username: username ?? this.username,
      password: password ?? this.password,
      rememberMe: rememberMe ?? this.rememberMe,
      obscurePassword: obscurePassword ?? this.obscurePassword,
      usernameError: usernameError, // Allow null to clear error
      passwordError: passwordError, // Allow null to clear error
      environmentError: clearEnvironmentError
          ? null
          : environmentError ?? this.environmentError,
      selectedEnvKey: selectedEnvKey ?? this.selectedEnvKey,
      envKeyword: envKeyword ?? this.envKeyword,
      isEnvLoading: isEnvLoading ?? this.isEnvLoading,
    );
  }

  @override
  List<Object?> get props => [
    status,
    errorMessage,
    username,
    password,
    rememberMe,
    obscurePassword,
    usernameError,
    passwordError,
    environmentError,
    selectedEnvKey,
    envKeyword,
    isEnvLoading,
  ];
}
