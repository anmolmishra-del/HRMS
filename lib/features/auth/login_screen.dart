import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_app/core/widget/custome_textfield.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_app/l10n/app_localizations.dart';
import 'package:flutter_app/core/constants/app_images.dart';
import 'package:flutter_app/core/constants/app_colors.dart';
import 'package:flutter_app/core/constants/api_config.dart'; 
import 'package:flutter_app/features/auth/login/cubit/login_cubit.dart';
import 'package:flutter_app/features/auth/login/cubit/login_state.dart';
import 'package:flutter_app/features/main/presentation/main_page.dart';
import 'package:flutter_app/core/localization/locale_cubit.dart';
import 'package:flutter_app/features/profile/cubit/profile_cubit.dart';
import 'package:flutter_app/core/utils/responsive_util.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _usernameFocus = FocusNode();
  final _passwordFocus = FocusNode();
  late TextEditingController _envKeywordController;

  @override
  void initState() {
    super.initState();
    final initialKeyword = context.read<LoginCubit>().state.envKeyword.toUpperCase();
    _envKeywordController = TextEditingController(text: initialKeyword);
  }

  @override
  void dispose() {
    _envKeywordController.dispose();
    _usernameFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final langCode = Localizations.localeOf(context).languageCode;
    final l10n = AppLocalizations.of(context)!;

    return MultiBlocListener(
      listeners: [
        BlocListener<LoginCubit, LoginState>(
          listenWhen: (previous, current) =>
              previous.status != current.status ||
              (current.status == LoginStatus.failure &&
                  previous.errorMessage != current.errorMessage),
          listener: (context, state) {
            if (state.status == LoginStatus.loading) {
              ScaffoldMessenger.of(context).clearSnackBars();
            } else if (state.status == LoginStatus.success) {
              ScaffoldMessenger.of(context).clearSnackBars();
              context.read<ProfileCubit>().fetchProfile();
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const MainPage()),
              );
            } else if (state.status == LoginStatus.failure &&
                state.errorMessage != null &&
                state.errorMessage!.isNotEmpty) {
              ScaffoldMessenger.of(context).clearSnackBars();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.errorMessage!),
                  backgroundColor: AppColors.red,
                  behavior: SnackBarBehavior.floating,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              );
            }
          },
        ),
        BlocListener<LoginCubit, LoginState>(
          listenWhen: (previous, current) =>
              previous.envKeyword != current.envKeyword,
          listener: (context, state) {
            final upper = state.envKeyword.toUpperCase();
            if (_envKeywordController.text != upper) {
              _envKeywordController.text = upper;
            }
          },
        ),
      ],
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: Stack(
          children: [
            // 🎨 Top Decorative Header Background
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: MediaQuery.of(context).size.height * 0.5,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppColors.indigo, AppColors.brightBlue],
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(60),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      top: -50,
                      right: -50,
                      child: CircleAvatar(
                        radius: 100,
                        backgroundColor: Colors.white.withOpacity(0.05),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 🚀 Main Scrollable Content
            Positioned.fill(
              child: ResponsiveUtil.buildConstrained(
                context,
                CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    // Header Content
                    SliverToBoxAdapter(
                      child: SafeArea(
                        bottom: false,
                        left: false,
                        right: false,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            left: 24.0,
                            right: 24.0,
                            top: 24.0,
                            bottom: 30.0,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 20),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Image.asset(
                                      AppImages.logo,
                                      width: 40,
                                      height: 40,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      // BlocBuilder<LoginCubit, LoginState>(
                                      //   buildWhen: (p, c) => p.selectedEnvKey != c.selectedEnvKey || p.isEnvLoading != c.isEnvLoading,
                                      //   builder: (context, state) => _buildEnvironmentSelector(context, state),
                                      // ),
                                      const SizedBox(width: 8),
                                      _buildLanguageSelector(context, langCode),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 40),
                              Text(
                                l10n.welcome_title,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                l10n.sign_in_continue,
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 16,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    // Login Card
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
                        decoration: BoxDecoration(
                          color:
                              Theme.of(context).cardTheme.color ??
                              Theme.of(context).colorScheme.surface,
                          borderRadius: const BorderRadius.only(
                            topRight: Radius.circular(60),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Theme.of(
                                context,
                              ).shadowColor.withOpacity(0.1),
                              blurRadius: 20,
                              offset: const Offset(0, -5),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.login,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Server Environment Keyword Input Field with Loader
                            BlocBuilder<LoginCubit, LoginState>(
                              buildWhen: (p, c) =>
                                  p.envKeyword != c.envKeyword ||
                                  p.selectedEnvKey != c.selectedEnvKey ||
                                  p.isEnvLoading != c.isEnvLoading ||
                                  p.environmentError != c.environmentError,
                              builder: (context, state) {
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 20),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            "Organization Code",
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurface
                                                  .withOpacity(0.6),
                                            ),
                                          ),
                                          if (state.isEnvLoading)
                                            const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.brightBlue,
                                              ),
                                            ),
                                        ],
                                      ),
                                      TextFormField(
                                        controller: _envKeywordController,
                                        textCapitalization: TextCapitalization.characters,
                                        maxLength: 4,
                                        maxLengthEnforcement:
                                            MaxLengthEnforcement.enforced,
                                        buildCounter:
                                            (
                                              context, {
                                              required currentLength,
                                              required isFocused,
                                              maxLength,
                                            }) => null,
                                        inputFormatters: [
                                          LengthLimitingTextInputFormatter(4),
                                          TextInputFormatter.withFunction(
                                            (oldValue, newValue) => newValue.copyWith(
                                              text: newValue.text.toUpperCase(),
                                            ),
                                          ),
                                        ],
                                        decoration: InputDecoration(
                                          hintText: "Enter 4-letter organization code",
                                          prefixIcon: const Icon(
                                            Icons.vpn_key_outlined,
                                            color: AppColors.brightBlue,
                                          ),
                                          suffixIcon: state.isEnvLoading
                                              ? const Padding(
                                                  padding: EdgeInsets.all(12.0),
                                                  child: SizedBox(
                                                    width: 16,
                                                    height: 16,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.check_circle,
                                                  color: Colors.green,
                                                  size: 20,
                                                ),
                                          errorText: state.environmentError,
                                          border: OutlineInputBorder(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                          filled: true,
                                          fillColor:
                                              Theme.of(
                                                context,
                                              ).cardTheme.color ??
                                              Theme.of(
                                                context,
                                              ).colorScheme.surface,
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                horizontal: 16,
                                                vertical: 12,
                                              ),
                                        ),
                                        onChanged: (val) {
                                          context
                                              .read<LoginCubit>()
                                              .onEnvironmentKeywordChanged(val);
                                        },
                                      ),
                                      const SizedBox(height: 8),
                                      // Active Connected Environment Badge
                                      // Container(
                                      //   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                      //   decoration: BoxDecoration(
                                      //     color: AppColors.brightBlue.withOpacity(0.08),
                                      //     borderRadius: BorderRadius.circular(12),
                                      //     border: Border.all(color: AppColors.brightBlue.withOpacity(0.2)),
                                      //   ),
                                      //   child: Row(
                                      //     children: [
                                      //       const Icon(Icons.dns, size: 16, color: AppColors.brightBlue),
                                      //       const SizedBox(width: 8),
                                      //       Expanded(
                                      //         child: Text(
                                      //           "Configured: ${matchedEnv.name} (${matchedEnv.baseUrl})",
                                      //           style: const TextStyle(
                                      //             fontSize: 12,
                                      //             fontWeight: FontWeight.w600,
                                      //             color: AppColors.brightBlue,
                                      //           ),
                                      //           overflow: TextOverflow.ellipsis,
                                      //         ),
                                      //       ),
                                      //     ],
                                      //   ),
                                      // ),
                                    ],
                                  ),
                                );
                              },
                            ),

                            // Username Field
                            BlocBuilder<LoginCubit, LoginState>(
                              buildWhen: (p, c) =>
                                  p.usernameError != c.usernameError ||
                                  p.username != c.username,
                              builder: (context, state) {
                                return CustomTextFormField(
                                  initialValue: state.username.isNotEmpty
                                      ? state.username
                                      : null,
                                  label: l10n.username,
                                  hintText: "Enter your ${l10n.username}",
                                  prefixIcon: Icons.alternate_email_rounded,
                                  focusNode: _usernameFocus,
                                  onChanged: (v) => context
                                      .read<LoginCubit>()
                                      .onUsernameChanged(v),
                                  errorText: state.usernameError,
                                );
                              },
                            ),
                            const SizedBox(height: 20),

                            // Password Field
                            BlocBuilder<LoginCubit, LoginState>(
                              buildWhen: (p, c) =>
                                  p.obscurePassword != c.obscurePassword ||
                                  p.passwordError != c.passwordError ||
                                  p.password != c.password,
                              builder: (context, state) {
                                return CustomTextFormField(
                                  initialValue: state.password.isNotEmpty
                                      ? state.password
                                      : null,
                                  label: l10n.password,
                                  hintText: "Enter your ${l10n.password}",
                                  prefixIcon: Icons.lock_outline_rounded,
                                  focusNode: _passwordFocus,
                                  obscureText: state.obscurePassword,
                                  onChanged: (v) => context
                                      .read<LoginCubit>()
                                      .onPasswordChanged(v),
                                  errorText: state.passwordError,
                                  suffixIcon: IconButton(
                                    icon: Icon(
                                      state.obscurePassword
                                          ? Icons.visibility_off
                                          : Icons.visibility,
                                      color: Theme.of(context).iconTheme.color,
                                    ),
                                    onPressed: () => context
                                        .read<LoginCubit>()
                                        .togglePasswordVisibility(),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 12),

                            // Forgot Password & Remember Me
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                BlocBuilder<LoginCubit, LoginState>(
                                  buildWhen: (p, c) =>
                                      p.rememberMe != c.rememberMe,
                                  builder: (context, state) {
                                    return Row(
                                      children: [
                                        SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: Checkbox(
                                            value: state.rememberMe,
                                            activeColor: AppColors.brightBlue,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                            ),
                                            onChanged: (v) => context
                                                .read<LoginCubit>()
                                                .toggleRememberMe(v!),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          l10n.remember_me,
                                          style: TextStyle(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurface
                                                .withOpacity(0.6),
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),

                            const SizedBox(height: 40),

                            // Login Button
                            BlocBuilder<LoginCubit, LoginState>(
                              builder: (context, state) {
                                if (state.status == LoginStatus.loading) {
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                }
                                return SizedBox(
                                  width: double.infinity,
                                  height: 56,
                                  child: ElevatedButton(
                                    onPressed: () => _handleLogin(context),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppColors.indigo,
                                      foregroundColor: Colors.white,
                                      elevation: 4,
                                      shadowColor: AppColors.indigo.withOpacity(
                                        0.5,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: Text(
                                      l10n.sign_in,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),

                            const SizedBox(height: 40),

                            // Footer
                            Center(
                              child: Column(
                                children: [
                                  Text(
                                    l10n.powered_by,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface.withOpacity(0.4),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 1.5,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    "Srivyn Platforms",
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurface,
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 20),
                          ],
                        ),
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

  void _handleLogin(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    context.read<LoginCubit>().login(
      usernameErrorMsg: l10n.error_enter_username,
      passwordErrorMsg: l10n.error_enter_password,
    );
  }

  // Widget _buildEnvironmentSelector(BuildContext context, LoginState state) {
  //   return PopupMenuButton<String>(
  //     onSelected: (envKey) => context.read<LoginCubit>().onEnvironmentChanged(envKey),
  //     itemBuilder: (context) => ApiConfig.environments.map((env) {
  //       final isActive = env.key == state.selectedEnvKey;
  //       return PopupMenuItem<String>(
  //         value: env.key,
  //         child: Row(
  //           children: [
  //             Icon(
  //               isActive ? Icons.check_circle : Icons.circle_outlined,
  //               color: isActive ? AppColors.indigo : Colors.grey,
  //               size: 18,
  //             ),
  //             const SizedBox(width: 10),
  //             Column(
  //               crossAxisAlignment: CrossAxisAlignment.start,
  //               mainAxisSize: MainAxisSize.min,
  //               children: [
  //                 Text(
  //                   env.name,
  //                   style: TextStyle(
  //                     fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
  //                     fontSize: 13,
  //                   ),
  //                 ),
  //                 Text(
  //                   "Keywords: ${env.keywords.join(', ')}",
  //                   style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
  //                 ),
  //               ],
  //             ),
  //           ],
  //         ),
  //       );
  //     }).toList(),
  //     child: Container(
  //       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  //       decoration: BoxDecoration(
  //         color: AppColors.white.withOpacity(0.1),
  //         borderRadius: BorderRadius.circular(12),
  //         border: Border.all(color: AppColors.white.withOpacity(0.2)),
  //       ),
  //       child: Row(
  //         mainAxisSize: MainAxisSize.min,
  //         children: [
  //           if (state.isEnvLoading) ...[
  //             const SizedBox(
  //               width: 12,
  //               height: 12,
  //               child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.white),
  //             ),
  //             const SizedBox(width: 6),
  //           ] else ...[
  //             const Icon(Icons.dns_outlined, color: AppColors.white, size: 16),
  //             const SizedBox(width: 6),
  //           ],
  //           Text(
  //             state.selectedEnvKey.toUpperCase(),
  //             style: const TextStyle(color: AppColors.white, fontWeight: FontWeight.bold, fontSize: 11),
  //           ),
  //           const Icon(Icons.arrow_drop_down, color: AppColors.white, size: 18),
  //         ],
  //       ),
  //     ),
  //   );
  // }

  Widget _buildLanguageSelector(BuildContext context, String langCode) {
    return PopupMenuButton<String>(
      onSelected: (code) => context.read<LocaleCubit>().changeLanguage(code),
      itemBuilder: (context) => [
        _buildPopupMenuItem(context, 'English', 'en', langCode == 'en'),
        _buildPopupMenuItem(context, 'हिंदी (Hindi)', 'hi', langCode == 'hi'),
        _buildPopupMenuItem(context, 'తెలుగు (Telugu)', 'te', langCode == 'te'),
        _buildPopupMenuItem(context, 'اردو (Urdu)', 'ur', langCode == 'ur'),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.white.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.language, color: AppColors.white, size: 18),
            const SizedBox(width: 8),
            Text(
              langCode.toUpperCase(),
              style: const TextStyle(
                color: AppColors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
            const Icon(Icons.arrow_drop_down, color: AppColors.white),
          ],
        ),
      ),
    );
  }

  PopupMenuItem<String> _buildPopupMenuItem(
    BuildContext context,
    String label,
    String code,
    bool isActive,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? Colors.white : AppColors.indigo;
    final inactiveColor = isDark ? Colors.white70 : AppColors.textPrimary;
    final inactiveIconColor = isDark ? Colors.white38 : AppColors.grey;

    return PopupMenuItem<String>(
      value: code,
      child: Row(
        children: [
          Icon(
            isActive ? Icons.check_circle : Icons.circle_outlined,
            color: isActive ? activeColor : inactiveIconColor,
            size: 18,
          ),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
              color: isActive ? activeColor : inactiveColor,
            ),
          ),
        ],
      ),
    );
  }
}
