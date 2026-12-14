import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/localization/locale_cubit.dart';
import 'package:nutrivision/core/services/fcm_token_sync.dart';
import 'package:nutrivision/core/services/prefs_service.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/theme/theme_cubit.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/nutri_reveal.dart';
import 'package:nutrivision/features/profile/presentation/screens/notifications_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:nutrivision/features/profile/data/profile_repository.dart';
import 'package:nutrivision/features/auth/presentation/screens/login_screen.dart';
import 'package:nutrivision/features/profile/presentation/widgets/profile_menu_tile.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/features/profile/presentation/screens/settings_support_screens.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isChoosing = false;
  bool _isSigningOut = false;
  ProfileRepository get _repository => sl<ProfileRepository>();

  Future<void> _editProfile() async {
    final user = _repository.currentUser;
    if (user == null) return;
    try {
      final profile = await _repository.watchProfile(user).first;
      if (!mounted || _repository.currentUser?.uid != user.uid) return;
      if (!profile.exists) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).profileLoadError),
          ),
        );
        return;
      }
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              EditProfileScreen(user: user, initialProfile: profile),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).profileLoadError),
          ),
        );
      }
    }
  }

  Future<void> _saveRemote(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).profileSaveError),
          ),
        );
      }
    }
  }



  Future<String?> _choose(
    String title,
    List<(String, String)> options,
    String selected,
  ) async {
    if (_isChoosing || !mounted) return null;

    _isChoosing = true;

    try {
      return await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        sheetAnimationStyle: AnimationStyle.noAnimation,
        builder: (sheetContext) => SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final option in options)
                  ListTile(
                    title: Text(option.$2),
                    trailing: selected == option.$1
                        ? Icon(
                            Icons.check_rounded,
                            color: sheetContext.nutriPrimary,
                          )
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop(option.$1);
                    },
                  ),
              ],
            ),
          ),
        ),
      );
    } finally {
      _isChoosing = false;
    }
  }

  Future<void> _selectLanguage() async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<LocaleCubit>();

    final selectedLanguage = await _choose(l10n.language, const [
      ('en', 'English'),
      ('ar', 'العربية'),
    ], cubit.state.languageCode);

    if (!mounted || selectedLanguage == null) return;

    await cubit.changeLanguage(selectedLanguage);
    final user = _repository.currentUser;
    if (user != null) {
      await _saveRemote(
        () => _repository.updateLanguage(user, selectedLanguage),
      );
    }
  }

  Future<void> _selectUnits() async {
    final l10n = AppLocalizations.of(context);

    final selectedUnits = await _choose(l10n.units, const [
      ('metric', 'kg · cm'),
      ('imperial', 'lb · in'),
    ], PrefsService.units);

    if (!mounted || selectedUnits == null) return;

    await PrefsService.setUnits(selectedUnits);

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _selectTheme() async {
    final l10n = AppLocalizations.of(context);
    final cubit = context.read<ThemeCubit>();

    final selectedTheme = await _choose(l10n.darkMode, [
      ('system', l10n.useDeviceSetting),
      ('light', l10n.off),
      ('dark', l10n.on),
    ], cubit.state.name);

    if (!mounted || selectedTheme == null) return;

    switch (selectedTheme) {
      case 'dark':
        await cubit.setDarkMode();
      case 'light':
        await cubit.setLightMode();
      default:
        await cubit.setSystemMode();
    }
    final user = _repository.currentUser;
    if (user != null) {
      await _saveRemote(() => _repository.updateThemeMode(user, selectedTheme));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final mode = context.watch<ThemeCubit>().state;
    final locale = context.watch<LocaleCubit>().state;

    return StreamBuilder<User?>(
      stream: _repository.users,
      initialData: _repository.currentUser,
      builder: (context, session) => Scaffold(
        backgroundColor: context.nutriBackground,
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 30, 18, 24),
            children: [
              NutriReveal(
                child: Row(
                  children: [
                    const AppBackButton(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.settings,
                        style: TextStyle(
                          color: context.nutriTextPrimary,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 8),

              // Account
              if (session.data != null)
                NutriReveal(
                  start: 0.1,
                  child: _SettingsSection(
                    title: l10n.account,
                    children: [
                      ProfileMenuTile(
                        icon: '✎',
                        label: l10n.editProfile,
                        onTap: _editProfile,
                      ),
                      ProfileMenuTile(
                        icon: '🔑',
                        label: l10n.changePassword,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const ChangePasswordScreen(),
                          ),
                        ),
                      ),

                    ],
                  ),
                ),

              // Preferences
              NutriReveal(
                start: 0.2,
                child: _SettingsSection(
                  title: l10n.preferences,
                  children: [
                    if (session.data != null)
                      ProfileMenuTile(
                        icon: '🔔',
                        label: l10n.notifications,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        ),
                      ),
                    ProfileMenuTile(
                      icon: '📏',
                      label: l10n.units,
                      value: PrefsService.units == 'imperial'
                          ? 'lb · in'
                          : 'kg · cm',
                      onTap: _selectUnits,
                    ),
                    ProfileMenuTile(
                      icon: '🌐',
                      label: l10n.language,
                      value: locale.languageCode == 'ar'
                          ? 'العربية'
                          : 'English',
                      onTap: _selectLanguage,
                    ),
                    ProfileMenuTile(
                      icon: '🌙',
                      label: l10n.darkMode,
                      value: switch (mode) {
                        ThemeMode.dark => l10n.on,
                        ThemeMode.light => l10n.off,
                        ThemeMode.system => l10n.system,
                      },
                      onTap: _selectTheme,
                    ),
                  ],
                ),
              ),

              // Privacy and Security
              NutriReveal(
                start: 0.3,
                child: _SettingsSection(
                  title: l10n.privacyAndSecurity,
                  children: [

                    ProfileMenuTile(
                      icon: '🛡️',
                      label: l10n.privacyPolicy,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const PrivacyPolicyScreen(),
                        ),
                      ),
                    ),
                    ProfileMenuTile(
                      icon: '🔒',
                      label: l10n.security,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const SecurityScreen(),
                        ),
                      ),
                    ),

                  ],
                ),
              ),

              // Support
              NutriReveal(
                start: 0.4,
                child: _SettingsSection(
                  title: l10n.support,
                  children: [

                    ProfileMenuTile(
                      icon: '❔',
                      label: l10n.helpCenter,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const HelpCenterScreen(),
                        ),
                      ),
                    ),

                    ProfileMenuTile(
                      icon: 'ℹ️',
                      label: l10n.aboutNutriVision,
                      onTap: () => showAboutDialog(
                        context: context,
                        applicationName: l10n.appName,
                        applicationVersion: '1.0.0',
                      ),
                    ),
                    if (session.data != null)
                      ProfileMenuTile(
                        icon: '↪',
                        label: l10n.logout,
                        onTap: () async {
                          if (_isSigningOut) return;
                          _isSigningOut = true;
                          try {
                            await FcmTokenSync.instance.signOut(
                              _repository.auth,
                              authSessionService:
                              GetIt.instance<AuthSessionService>(),
                            );
                            if (!context.mounted) return;
                            Navigator.pushAndRemoveUntil(
                              context,
                              MaterialPageRoute<void>(
                                builder: (_) => const LoginScreen(),
                              ),
                              (_) => false,
                            );
                          } catch (_) {
                            _isSigningOut = false;
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(l10n.profileSaveError)),
                              );
                            }
                          }
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SettingsSection({required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              title,
              style: TextStyle(
                color: context.nutriTextSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: context.nutriSurface,
              borderRadius: BorderRadius.circular(20),
              boxShadow: context.nutriCardShadow,
            ),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}
