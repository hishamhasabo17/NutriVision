import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/features/personalization/presentation/personalization_screen.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/core/di/injection_container.dart';

import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';

import '../utils/auth_error_message.dart';
import '../utils/auth_validators.dart';

import '../../widgets/auth_footer.dart';
import '../../widgets/auth_header.dart';
import '../../widgets/auth_text_field.dart';
import '../../widgets/google_button.dart';

import 'forget_password_screen.dart';
import 'sign_up_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() =>
      _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailFieldKey =
  GlobalKey<AuthTextFieldState>();

  final _passwordFieldKey =
  GlobalKey<AuthTextFieldState>();

  final _emailController =
  TextEditingController();

  final _passwordController =
  TextEditingController();

  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();

    super.dispose();
  }

  void _submit(BuildContext context) {
    final cubit = context.read<AuthCubit>();

    if (cubit.state.isLoading || cubit.isClosed) {
      return;
    }

    FocusScope.of(context).unfocus();

    if (_formKey.currentState?.validate() ?? false) {
      cubit.signIn(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      return;
    }

    final l10n = AppLocalizations.of(context);

    if (AuthValidators.email(
      _emailController.text.trim(),
      l10n,
    ) !=
        null) {
      _emailFieldKey.currentState?.shake();
    }

    if (AuthValidators.password(
      _passwordController.text,
      l10n,
    ) !=
        null) {
      _passwordFieldKey.currentState?.shake();
    }
  }

  void _openForgotPassword(BuildContext context) {
    if (context.read<AuthCubit>().state.isLoading) {
      return;
    }

    FocusScope.of(context).unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
        const ForgotPasswordScreen(),
      ),
    );
  }

  void _openSignUp(BuildContext context) {
    if (context.read<AuthCubit>().state.isLoading) {
      return;
    }

    FocusScope.of(context).unfocus();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SignUpScreen(),
      ),
    );
  }

  Future<void> _openFatSecretAttribution(BuildContext context) async {
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    var opened = false;
    try {
      opened = await launchUrl(
        Uri.parse('https://platform.fatsecret.com'),
        mode: LaunchMode.externalApplication,
      );
    } catch (_) {
      // Do not expose raw platform errors.
    }
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(arabic ? 'تعذر فتح الرابط.' : 'Unable to open link.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final colorScheme = theme.colorScheme;

    final l10n = AppLocalizations.of(context);

    return BlocProvider(
      create: (_) => sl<AuthCubit>(),

      child: BlocConsumer<AuthCubit, AuthState>(
        listener: (context, state) {
          if (state.isLoading) {
            FocusScope.of(context).unfocus();
          }

          if (state.status == AuthStatus.success) {
            Navigator.pushAndRemoveUntil(
              context,
              MaterialPageRoute(
                builder: (_) =>
                const PersonalizationScreen(),
              ),
                  (route) => false,
            );
          } else if (
          state.status == AuthStatus.failure &&
              state.failure != null) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    authErrorMessage(
                      l10n,
                      state.failure!,
                    ),
                  ),
                ),
              );
          }
        },

        builder: (context, state) {
          final isLoading = state.isLoading;
          final isEmailLoading = state.isEmailLoading;

          return PopScope(
            canPop: !isLoading,

            child: Scaffold(
              backgroundColor:
              context.nutriBackground,

              body: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),

                  child: Form(
                    key: _formKey,

                    autovalidateMode:
                    AutovalidateMode
                        .onUserInteraction,

                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,

                      children: [
                        AuthHeader(
                          title: l10n.welcomeBack,
                          subtitle:
                          l10n.signInSubtitle,
                        ),

                        const SizedBox(height: 24),

                        AuthTextField(
                          key: _emailFieldKey,
                          label: l10n.email,
                          hint: l10n.enterEmail,

                          enabled: !isLoading,

                          keyboardType:
                          TextInputType
                              .emailAddress,

                          controller:
                          _emailController,

                          validator: (value) =>
                              AuthValidators.email(
                                value,
                                l10n,
                              ),
                        ),

                        const SizedBox(height: 16),

                        AuthTextField(
                          key: _passwordFieldKey,
                          label: l10n.password,
                          hint: l10n.enterPassword,

                          isPassword: true,
                          enabled: !isLoading,

                          obscureText:
                          _obscurePassword,

                          controller:
                          _passwordController,

                          validator: (value) =>
                              AuthValidators.password(
                                value,
                                l10n,
                              ),

                          suffixIcon: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons
                                  .visibility_outlined
                                  : Icons
                                  .visibility_off_outlined,

                              size: 20,

                              color: context
                                  .nutriTextSecondary,
                            ),

                            onPressed: isLoading
                                ? null
                                : () {
                              setState(() {
                                _obscurePassword =
                                !_obscurePassword;
                              });
                            },
                          ),
                        ),

                        const SizedBox(height: 12),

                        InkWell(
                          onTap: isLoading
                              ? null
                              : () =>
                              _openForgotPassword(
                                context,
                              ),

                          child: Text(
                            l10n.forgotPassword,

                            style: textTheme
                                .labelLarge
                                ?.copyWith(
                              color: isLoading
                                  ? context
                                  .nutriTextSecondary
                                  : context
                                  .nutriPrimary,
                            ),
                          ),
                        ),

                        const SizedBox(height: 20),

                        ElevatedButton(
                          onPressed: isLoading
                              ? null
                              : () =>
                              _submit(context),

                          child: isEmailLoading
                              ? SizedBox(
                            height: 20,
                            width: 20,

                            child:
                            CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme
                                  .onSurfaceVariant,
                            ),
                          )
                              : Text(l10n.signIn),
                        ),

                        const SizedBox(height: 12),

                        const GoogleButton(),

                        const SizedBox(height: 20),

                        AbsorbPointer(
                          absorbing: isLoading,

                          child: Opacity(
                            opacity:
                            isLoading ? 0.5 : 1,

                            child: AuthFooter(
                              question:
                              l10n.dontHaveAccount,

                              actionText:
                              l10n.createAccount,

                              onActionTap: () =>
                                  _openSignUp(
                                    context,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        Center(
                          child: TextButton(
                            onPressed: isLoading
                                ? null
                                : () => _openFatSecretAttribution(context),
                            child: Text(
                              'Powered by fatsecret Platform API',
                              textAlign: TextAlign.center,
                              style: textTheme.bodySmall?.copyWith(
                                color: isLoading
                                    ? context.nutriTextSecondary
                                    : context.nutriPrimary,
                                decoration: TextDecoration.underline,
                              ),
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
      ),
    );
  }
}
