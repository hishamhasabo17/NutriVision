import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/nutri_reveal.dart';
import 'package:nutrivision/features/auth/presentation/screens/login_screen.dart';
import 'package:nutrivision/features/goals/presentation/screens/goals_screen.dart';
import 'package:nutrivision/features/profile/data/profile_repository.dart';
import 'package:nutrivision/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/notifications_screen.dart';
import 'package:nutrivision/features/profile/presentation/screens/settings_screen.dart';
import 'package:nutrivision/features/profile/presentation/widgets/profile_menu_tile.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

class ProfileScreen extends StatelessWidget {
  final bool isActive;
  const ProfileScreen({super.key, this.isActive = true});

  @override
  Widget build(BuildContext context) {
    final repository = sl<ProfileRepository>();
    return StreamBuilder<User?>(
      stream: repository.users,
      initialData: repository.currentUser,
      builder: (context, session) {
        final user = session.data;
        if (user == null) return _ProfileBody(isActive: isActive);
        return StreamBuilder<UserProfile>(
          key: ValueKey(user.uid),
          stream: repository.watchProfile(user),
          builder: (context, profile) => _ProfileBody(
            isActive: isActive,
            user: user,
            profile: profile.data,
            error: profile.hasError || profile.data?.exists == false,
          ),
        );
      },
    );
  }
}

class _ProfileBody extends StatelessWidget {
  final bool isActive;
  final User? user;
  final UserProfile? profile;
  final bool error;
  const _ProfileBody({
    required this.isActive,
    this.user,
    this.profile,
    this.error = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final name = profile?.name.isNotEmpty == true
        ? profile!.name
        : (user == null
              ? l10n.signInToSeeProfile
              : (user!.email ?? l10n.profile));
    final email = profile?.email ?? user?.email;
    return Scaffold(
      backgroundColor: context.nutriBackground,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 35, 18, 24),
          children: [
            NutriReveal(
              play: isActive,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 32,
                    child: user == null
                        ? const Icon(Icons.person_outline_rounded, size: 32)
                        : Text(name.isEmpty ? '?' : name[0].toUpperCase()),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            color: context.nutriTextPrimary,
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (email != null)
                          Text(
                            email,
                            style: TextStyle(color: context.nutriTextSecondary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (user == null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const LoginScreen(),
                      ),
                    ),
                    icon: const Icon(Icons.login_rounded),
                    label: Text(l10n.signIn),
                  ),
                ),
              ),
            if (error)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(l10n.profileLoadError),
              ),
            const SizedBox(height: 24),
            NutriReveal(
              play: isActive,
              start: 0.2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: context.nutriSurface,
                  borderRadius: BorderRadius.circular(21),
                  boxShadow: context.nutriCardShadow,
                ),
                child: Column(
                  children: [
                    if (user != null)
                      ProfileMenuTile(
                        icon: '👤',
                        label: l10n.editProfile,
                        onTap: profile?.exists != true
                            ? null
                            : () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => EditProfileScreen(
                                    user: user!,
                                    initialProfile: profile,
                                  ),
                                ),
                              ),
                      ),
                    ProfileMenuTile(
                      icon: '🎯',
                      label: l10n.goals,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const GoalsScreen(),
                        ),
                      ),
                    ),
                    ProfileMenuTile(
                      iconData: Icons.favorite_border_rounded,
                      label: l10n.favorites,
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.favorites),
                    ),
                    if (user != null)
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
                      icon: '⚙️',
                      label: l10n.settings,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsScreen(),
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
}
