
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/features/profile/data/profile_repository.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

// ============================================================
// Bilingual content helper.
// ============================================================

String _tr(
    BuildContext context,
    String english,
    String arabic,
    ) {
  return Localizations.localeOf(context).languageCode == 'ar'
      ? arabic
      : english;
}

// ============================================================
// Shared settings page.
// ============================================================

class _SupportPage extends StatelessWidget {
  final String title;
  final List<Widget> children;

  const _SupportPage({
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.nutriBackground,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 24, 18, 32),
          children: [
            Row(
              children: [
                const AppBackButton(),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      color: context.nutriTextPrimary,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ...children,
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Shared section card.
// ============================================================

class _SectionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final List<Widget> actions;

  const _SectionCard({
    required this.icon,
    required this.title,
    required this.description,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: context.nutriBorder,
        ),
        boxShadow: context.nutriCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: context.nutriIconTint,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: context.nutriPrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    color: context.nutriTextPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            description,
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 14,
              height: 1.7,
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            ...actions,
          ],
        ],
      ),
    );
  }
}

// ============================================================
// Privacy Policy.
// ============================================================

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return _SupportPage(
      title: l10n.privacyPolicy,
      children: [
        _SectionCard(
          icon: Icons.privacy_tip_outlined,
          title: _tr(
            context,
            'Your privacy matters',
            'خصوصيتك تهمنا',
          ),
          description: _tr(
            context,
            'NutriVision is a nutrition and dietary health '
                'assistant. This notice explains how information '
                'is used to provide its features.',
            'NutriVision هو مساعد للتغذية والصحة الغذائية. '
                'يوضح هذا البيان كيفية استخدام المعلومات '
                'لتقديم وظائف التطبيق.',
          ),
        ),
        _SectionCard(
          icon: Icons.person_outline_rounded,
          title: _tr(
            context,
            'Information we process',
            'المعلومات التي نعالجها',
          ),
          description: _tr(
            context,
            'Account information may include your name and '
                'email address.\n\n'
                'Nutrition information may include age, weight, '
                'height, dietary goals, food records, meals, '
                'water intake, favorites and saved plans.\n\n'
                'App preferences may include language, units, '
                'theme and notification settings.',
            'قد تشمل معلومات الحساب اسمك وبريدك الإلكتروني.\n\n'
                'قد تشمل المعلومات الغذائية العمر والوزن '
                'والطول والأهداف الغذائية وسجلات الطعام '
                'والوجبات والمياه والمفضلة والخطط المحفوظة.\n\n'
                'قد تشمل تفضيلات التطبيق اللغة ووحدات القياس '
                'والمظهر وإعدادات الإشعارات.',
          ),
        ),
        _SectionCard(
          icon: Icons.insights_outlined,
          title: _tr(
            context,
            'How information is used',
            'كيفية استخدام المعلومات',
          ),
          description: _tr(
            context,
            'Information is processed to manage your account, '
                'calculate nutritional values, track progress, '
                'personalize recommendations, synchronize '
                'records and provide application features.',
            'تُعالج المعلومات لإدارة حسابك وحساب القيم '
                'الغذائية ومتابعة تقدمك وتخصيص التوصيات '
                'ومزامنة السجلات وتقديم وظائف التطبيق.',
          ),
        ),
        _SectionCard(
          icon: Icons.auto_awesome_outlined,
          title: _tr(
            context,
            'Artificial intelligence',
            'الذكاء الاصطناعي',
          ),
          description: _tr(
            context,
            'NutriAI uses Firebase AI Logic and Gemini. '
                'Your prompts and relevant context may be '
                'processed by these services to generate '
                'responses, recipes and meal plans.\n\n'
                'Avoid entering passwords, payment information '
                'or unnecessary sensitive medical details.',
            'يستخدم NutriAI خدمات Firebase AI Logic وGemini. '
                'قد تعالج هذه الخدمات طلباتك والسياق المرتبط '
                'بها لإنشاء الردود والوصفات والخطط الغذائية.\n\n'
                'تجنب إدخال كلمات المرور أو معلومات الدفع '
                'أو التفاصيل الطبية الحساسة غير الضرورية.',
          ),
        ),


        _SectionCard(
          icon: Icons.camera_alt_outlined,
          title: _tr(
            context,
            'AI meal photo analysis',
            'تحليل صور الوجبات',
          ),
          description: _tr(
            context,
            'When you choose to analyze a meal, your selected '
                'photo or written description is sent to Firebase '
                'AI Logic and Gemini for food recognition.\n\n'
                'Recognized food search terms may be sent to USDA '
                'FoodData Central to retrieve nutrition information.\n\n'
                'NutriVision does not save meal photos in its '
                'Firestore database. Confirmed food records and '
                'portion sizes are saved when you record a meal.\n\n'
                'Image selection may use temporary device files. '
                'Avoid including faces, documents or unnecessary '
                'personal information in your photos.\n\n'
                'Food recognition and portion estimates may be '
                'inaccurate and should be reviewed before saving.',
            'عند اختيار تحليل وجبة، تُرسل الصورة المحددة أو '
                'الوصف المكتوب إلى Firebase AI Logic وGemini '
                'للتعرف على الطعام.\n\n'
                'قد تُرسل أسماء الأطعمة إلى USDA FoodData Central '
                'لاسترجاع المعلومات الغذائية.\n\n'
                'لا يحفظ NutriVision صور الوجبات في قاعدة بيانات '
                'Firestore الخاصة به. تُحفظ بيانات الأطعمة والكميات '
                'المؤكدة عند تسجيل الوجبة.\n\n'
                'قد يستخدم اختيار الصور ملفات مؤقتة على الجهاز. '
                'تجنب تضمين الوجوه أو المستندات أو المعلومات '
                'الشخصية غير الضرورية في الصور.\n\n'
                'قد تكون نتائج التعرف على الطعام وتقديرات الكميات '
                'غير دقيقة، لذلك يجب مراجعتها قبل الحفظ.',
          ),
        ),

        _SectionCard(
          icon: Icons.cloud_outlined,
          title: _tr(
            context,
            'External services',
            'الخدمات الخارجية',
          ),
          description: _tr(
            context,
            'NutriVision uses Firebase Authentication, '
                'Cloud Firestore, Firebase App Check, '
                'Firebase Cloud Messaging, Gemini, '
                'USDA FoodData Central and Open Food Facts.\n\n'
                'Food search terms, product barcodes and '
                'requests are processed by the relevant '
                'service when its features are used.',
            'يستخدم NutriVision خدمات Firebase Authentication '
                'وCloud Firestore وFirebase App Check '
                'وFirebase Cloud Messaging وGemini '
                'وUSDA FoodData Central وOpen Food Facts.\n\n'
                'تُعالج كلمات البحث عن الطعام والباركود '
                'والطلبات بواسطة الخدمة ذات الصلة عند استخدامها.',
          ),
        ),
        _SectionCard(
          icon: Icons.camera_alt_outlined,
          title: _tr(
            context,
            'Device permissions',
            'أذونات الجهاز',
          ),
          description: _tr(
            context,
            'Camera access supports barcode scanning. '
                'Notification permissions support application '
                'notifications and reminders. These permissions '
                'can be managed in your device settings.',
            'يُستخدم إذن الكاميرا لمسح الباركود، '
                'وتُستخدم أذونات الإشعارات لتنبيهات التطبيق '
                'والتذكيرات. يمكنك إدارة هذه الأذونات '
                'من إعدادات جهازك.',
          ),
        ),
        _SectionCard(
          icon: Icons.shield_outlined,
          title: _tr(
            context,
            'Storage and security',
            'التخزين والأمان',
          ),
          description: _tr(
            context,
            'Account records may be stored in Cloud Firestore. '
                'Some preferences and cached information may '
                'also be stored locally on your device.\n\n'
                'Authentication and application verification '
                'help protect access to account information. '
                'No storage or transmission system can '
                'guarantee absolute security.',
            'قد تُحفظ سجلات الحساب في Cloud Firestore، '
                'وقد تُخزن بعض التفضيلات والمعلومات المؤقتة '
                'محليًا على جهازك.\n\n'
                'تساعد المصادقة والتحقق من التطبيق في حماية '
                'الوصول إلى معلومات الحساب، ولا يمكن ضمان '
                'الأمان المطلق لأي نظام تخزين أو نقل بيانات.',
          ),
        ),
        _SectionCard(
          icon: Icons.manage_accounts_outlined,
          title: _tr(
            context,
            'Your information and choices',
            'معلوماتك وخياراتك',
          ),
          description: _tr(
            context,
            'You can update supported profile information, '
                'manage preferences and remove supported '
                'records through the application.\n\n'
                'Signing out does not delete cloud records. '
                'Complete account deletion and data export '
                'are not currently available in this screen.',
            'يمكنك تحديث معلومات الملف الشخصي المدعومة '
                'وإدارة التفضيلات وحذف السجلات التي يدعم '
                'التطبيق حذفها.\n\n'
                'لا يؤدي تسجيل الخروج إلى حذف السجلات '
                'السحابية. حذف الحساب بالكامل وتصدير البيانات '
                'غير متاحين حاليًا من هذه الشاشة.',
          ),
        ),
        _SectionCard(
          icon: Icons.health_and_safety_outlined,
          title: _tr(
            context,
            'Health information disclaimer',
            'تنبيه المعلومات الصحية',
          ),
          description: _tr(
            context,
            'NutriVision provides general nutritional '
                'information and is not a replacement for '
                'professional medical advice. AI responses '
                'and nutritional estimates may contain errors.',
            'يقدم NutriVision معلومات غذائية عامة ولا يُعد '
                'بديلًا عن الاستشارة الطبية المتخصصة. '
                'قد تحتوي ردود الذكاء الاصطناعي والتقديرات '
                'الغذائية على أخطاء.',
          ),
        ),
        Center(
          child: Text(
            'NutriVision • v1.0.0',
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Security and password management.
// ============================================================

enum _SecurityAction {
  refresh,
  verifyEmail,
  resetPassword,
}

class SecurityScreen extends StatefulWidget {
  final bool passwordOnly;

  const SecurityScreen({
    super.key,
    this.passwordOnly = false,
  });

  @override
  State<SecurityScreen> createState() =>
      _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late final ProfileRepository _repository;
  late final Stream<User?> _users;
  late final String? _originalUid;

  bool _busy = false;

  @override
  void initState() {
    super.initState();

    _repository = sl<ProfileRepository>();
    _users = _repository.auth.userChanges();
    _originalUid = _repository.currentUser?.uid;
  }

  bool _ownsUser(User user) {
    return mounted &&
        _originalUid != null &&
        user.uid == _originalUid &&
        _repository.currentUser?.uid == _originalUid;
  }

  bool _supportsPassword(User user) {
    return user.providerData.any(
          (provider) => provider.providerId == 'password',
    );
  }

  void _showMessage(String message) {
    if (!mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message)),
      );
  }

  Future<void> _execute(
      User user,
      _SecurityAction action,
      ) async {
    if (_busy || !_ownsUser(user)) return;

    final service = sl<AuthSessionService>();

    setState(() => _busy = true);

    AuthSessionSnapshot? session;

    try {
      final captured = service.capture();

      session = captured;

      service.ensureCurrent(captured);

      if (!captured.isAuthenticated ||
          captured.uid != user.uid) {
        return;
      }

      final email = user.email?.trim();

      if (action != _SecurityAction.refresh) {
        if (email == null || email.isEmpty) {
          _showMessage(
            _tr(
              context,
              'No email address is available.',
              'لا يوجد بريد إلكتروني متاح.',
            ),
          );
          return;
        }

        if (action == _SecurityAction.resetPassword &&
            !_supportsPassword(user)) {
          return;
        }

        final l10n = AppLocalizations.of(context);

        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              action == _SecurityAction.resetPassword
                  ? l10n.changePassword
                  : _tr(
                dialogContext,
                'Verify email',
                'التحقق من البريد الإلكتروني',
              ),
            ),
            content: Text(
              _tr(
                dialogContext,
                'Send an email link to:\n$email',
                'إرسال رابط إلى البريد الإلكتروني:\n$email',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, false),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () =>
                    Navigator.pop(dialogContext, true),
                child: Text(l10n.confirm),
              ),
            ],
          ),
        );

        if (confirmed != true || !_ownsUser(user)) {
          return;
        }

        service.ensureCurrent(captured);
      }

      final currentUser = _repository.currentUser;

      if (currentUser == null ||
          currentUser.uid != user.uid ||
          currentUser.email?.trim() != email ||
          !_ownsUser(user)) {
        return;
      }

      service.ensureCurrent(captured);

      switch (action) {
        case _SecurityAction.refresh:
          await currentUser.reload();

        case _SecurityAction.verifyEmail:
          if (currentUser.emailVerified) return;

          await currentUser.sendEmailVerification();

        case _SecurityAction.resetPassword:
          if (!_supportsPassword(currentUser)) return;

          await _repository.auth.sendPasswordResetEmail(
            email: email!,
          );
      }


      if (!mounted) return;

      if (!_ownsUser(user)) return;

      service.ensureCurrent(captured);

      setState(() {});

      final message = switch (action) {

        _SecurityAction.refresh => _tr(
          context,
          'Account status refreshed.',
          'تم تحديث حالة الحساب.',
        ),
        _SecurityAction.verifyEmail => _tr(
          context,
          'Verification email requested. '
              'Check your inbox and spam folder.',
          'تم طلب رسالة التحقق. راجع بريدك الإلكتروني '
              'ومجلد الرسائل غير المرغوب فيها.',
        ),
        _SecurityAction.resetPassword => _tr(
          context,
          'Password reset requested. '
              'Check your email to continue.',
          'تم طلب إعادة تعيين كلمة المرور. '
              'راجع بريدك الإلكتروني للمتابعة.',
        ),
      };

      _showMessage(message);

    } catch (error) {
      if (!mounted) return;

      if (!_ownsUser(user)) return;

      if (session != null &&
          !service.isCurrent(session)) {
        return;
      }


      final code = error is FirebaseAuthException
          ? error.code
          : '';

      final message = switch (code) {
        'too-many-requests' => _tr(
          context,
          'Too many requests. Try again later.',
          'طلبات كثيرة. حاول مرة أخرى لاحقًا.',
        ),
        'network-request-failed' => _tr(
          context,
          'Check your internet connection.',
          'تحقق من اتصالك بالإنترنت.',
        ),
        'requires-recent-login' => _tr(
          context,
          'Sign in again before continuing.',
          'سجل الدخول مرة أخرى قبل المتابعة.',
        ),
        _ => _tr(
          context,
          'The request could not be completed. '
              'Please try again.',
          'تعذر إكمال الطلب. يرجى المحاولة مرة أخرى.',
        ),
      };

      _showMessage(message);
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final title = widget.passwordOnly
        ? l10n.changePassword
        : l10n.security;

    return StreamBuilder<User?>(
      stream: _users,
      initialData: _repository.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;

        if (snapshot.hasError ||
            user == null ||
            !_ownsUser(user)) {
          return _SupportPage(
            title: title,
            children: [
              _SectionCard(
                icon: Icons.lock_outline_rounded,
                title: _tr(
                  context,
                  'Account unavailable',
                  'الحساب غير متاح',
                ),
                description: _tr(
                  context,
                  'Return to your profile and sign in '
                      'to manage account security.',
                  'ارجع إلى ملفك الشخصي وسجل الدخول '
                      'لإدارة أمان حسابك.',
                ),
              ),
            ],
          );
        }

        final supportsPassword = _supportsPassword(user);

        return _SupportPage(
          title: title,
          children: [
            if (!widget.passwordOnly) ...[
              _SectionCard(
                icon: Icons.shield_outlined,
                title: _tr(
                  context,
                  'Account security',
                  'أمان الحساب',
                ),
                description: user.emailVerified
                    ? _tr(
                  context,
                  'Your email address is verified.',
                  'تم التحقق من بريدك الإلكتروني.',
                )
                    : _tr(
                  context,
                  'Verify your email address to '
                      'confirm access to your account.',
                  'تحقق من بريدك الإلكتروني لتأكيد '
                      'إمكانية الوصول إلى حسابك.',
                ),
              ),
              _SectionCard(
                icon: user.emailVerified
                    ? Icons.verified_user_outlined
                    : Icons.mark_email_unread_outlined,
                title: _tr(
                  context,
                  'Email verification',
                  'التحقق من البريد الإلكتروني',
                ),
                description:
                '${user.email ?? l10n.email}\n\n'
                    '${user.emailVerified ? _tr(context, 'Verified', 'تم التحقق') : _tr(context, 'Not verified', 'لم يتم التحقق')}',
                actions: [
                  if (!user.emailVerified)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => _execute(
                          user,
                          _SecurityAction.verifyEmail,
                        ),
                        child: Text(
                          _tr(
                            context,
                            'Send verification email',
                            'إرسال رسالة التحقق',
                          ),
                        ),
                      ),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _execute(
                        user,
                        _SecurityAction.refresh,
                      ),
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(
                        _tr(
                          context,
                          'Refresh status',
                          'تحديث الحالة',
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            _SectionCard(
              icon: Icons.password_rounded,
              title: l10n.changePassword,
              description: supportsPassword
                  ? _tr(
                context,
                'Request a secure password reset link '
                    'using your registered email address. '
                    'Your password will not change until '
                    'you complete the email instructions.',
                'اطلب رابطًا آمنًا لإعادة تعيين كلمة '
                    'المرور باستخدام بريدك المسجل. '
                    'لن تتغير كلمة المرور حتى تكمل '
                    'التعليمات الواردة في البريد.',
              )
                  : _tr(
                context,
                'This account does not have an email '
                    'and password sign-in provider. '
                    'Manage its password through '
                    'your sign-in provider.',
                'لا يستخدم هذا الحساب تسجيل الدخول '
                    'بالبريد الإلكتروني وكلمة المرور. '
                    'يمكنك إدارة كلمة المرور من خلال '
                    'مزود تسجيل الدخول الخاص بك.',
              ),
              actions: [
                if (supportsPassword)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _busy
                          ? null
                          : () => _execute(
                        user,
                        _SecurityAction.resetPassword,
                      ),
                      icon: const Icon(
                        Icons.lock_reset_rounded,
                      ),
                      label: Text(l10n.sendResetLink),
                    ),
                  ),
              ],
            ),
            if (_busy)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(
                  child: CircularProgressIndicator(),
                ),
              ),
            _SectionCard(
              icon: Icons.security_rounded,
              title: _tr(
                context,
                'Keep your account safe',
                'حافظ على أمان حسابك',
              ),
              description: _tr(
                context,
                'Use a strong and unique password.\n\n'
                    'Never share passwords or verification '
                    'links with other people.\n\n'
                    'Sign out when using a shared device.',
                'استخدم كلمة مرور قوية وفريدة.\n\n'
                    'لا تشارك كلمات المرور أو روابط التحقق '
                    'مع الآخرين.\n\n'
                    'سجل الخروج عند استخدام جهاز مشترك.',
              ),
            ),
          ],
        );
      },
    );
  }
}

// ============================================================
// Change password entry point.
// ============================================================

class ChangePasswordScreen extends StatelessWidget {
  const ChangePasswordScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const SecurityScreen(
      passwordOnly: true,
    );
  }
}

// ============================================================
// Help Center.
// ============================================================

class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final questions = <(String, String)>[
      (
      _tr(
        context,
        'How do I track my food?',
        'كيف أسجل الطعام؟',
      ),
      _tr(
        context,
        'Open food search, select an item, adjust its '
            'serving size and add it to a meal. You can '
            'also scan a barcode or enter food manually.',
        'افتح البحث عن الطعام واختر أحد العناصر وحدد '
            'حجم الحصة ثم أضفه إلى وجبة. يمكنك أيضًا '
            'مسح الباركود أو إدخال الطعام يدويًا.',
      ),
      ),
      (
      _tr(
        context,
        'Why are some food images missing?',
        'لماذا لا تظهر صور بعض الأطعمة؟',
      ),
      _tr(
        context,
        'Some food databases provide nutritional values '
            'without photographs. NutriVision may show '
            'a category icon instead of an inaccurate '
            'product photograph.',
        'توفر بعض قواعد البيانات القيم الغذائية دون '
            'صور. قد يعرض NutriVision رمزًا لفئة الطعام '
            'بدلًا من عرض صورة غير مطابقة للمنتج.',
      ),
      ),
      (
      _tr(
        context,
        'Why is my barcode not recognized?',
        'لماذا لا يتم التعرف على الباركود؟',
      ),
      _tr(
        context,
        'Check the barcode and your internet connection. '
            'Some products may not exist in the database '
            'or may have incomplete nutritional data. '
            'Manual food entry is available.',
        'تحقق من الباركود والاتصال بالإنترنت. قد تكون '
            'بعض المنتجات غير موجودة في قاعدة البيانات '
            'أو بياناتها الغذائية غير مكتملة. يمكنك '
            'استخدام الإدخال اليدوي.',
      ),
      ),
      (
      _tr(
        context,
        'How does NutriAI work?',
        'كيف يعمل NutriAI؟',
      ),
      _tr(
        context,
        'NutriAI generates nutrition-related responses, '
            'recipe recommendations and meal plans. '
            'Review the results before following them, '
            'especially if you have allergies or '
            'specific dietary requirements.',
        'ينشئ NutriAI ردودًا غذائية وتوصيات بالوصفات '
            'وخططًا للوجبات. راجع النتائج قبل اتباعها، '
            'خصوصًا إذا كنت تعاني من الحساسية أو '
            'لديك متطلبات غذائية خاصة.',
      ),
      ),
      (
      _tr(
        context,
        'Where are meal plans saved?',
        'أين تُحفظ الخطط الغذائية؟',
      ),
      _tr(
        context,
        'Saved AI meal plans are associated with your '
            'signed-in account. Saving a proposed plan '
            'is different from logging food you have eaten.',
        'ترتبط الخطط الغذائية المحفوظة بحسابك المسجل. '
            'يختلف حفظ خطة غذائية مقترحة عن تسجيل '
            'الطعام الذي تناولته بالفعل.',
      ),
      ),
      (
      _tr(
        context,
        'What if NutriAI cannot respond?',
        'ماذا أفعل إذا لم يستجب NutriAI؟',
      ),
      _tr(
        context,
        'Check your connection and use Try Again. '
            'Temporary service limitations may also '
            'affect AI features. Avoid repeatedly '
            'submitting the same request.',
        'تحقق من الاتصال بالإنترنت واستخدم إعادة '
            'المحاولة. قد تؤثر القيود المؤقتة للخدمة '
            'على وظائف الذكاء الاصطناعي. تجنب إرسال '
            'الطلب نفسه مرات متكررة.',
      ),
      ),
      (
      _tr(
        context,
        'How do I save my favorite foods?',
        'كيف أحفظ الأطعمة المفضلة؟',
      ),
      _tr(
        context,
        'Use the favorite button in food, recipe or '
            'meal details. Open Favorites from your '
            'profile to access saved items.',
        'استخدم زر المفضلة في تفاصيل الطعام أو '
            'الوصفة أو الوجبة. افتح المفضلة من ملفك '
            'الشخصي للوصول إلى العناصر المحفوظة.',
      ),
      ),
      (
      _tr(
        context,
        'How do I change my password?',
        'كيف أغير كلمة المرور؟',
      ),
      _tr(
        context,
        'Open Settings and select Change Password. '
            'If your account uses email and password, '
            'request a reset link and follow the email '
            'instructions.',
        'افتح الإعدادات واختر تغيير كلمة المرور. '
            'إذا كان حسابك يستخدم البريد وكلمة المرور، '
            'اطلب رابط إعادة التعيين واتبع التعليمات.',
      ),
      ),
      (
      _tr(
        context,
        'Does signing out delete my data?',
        'هل تسجيل الخروج يحذف بياناتي؟',
      ),
      _tr(
        context,
        'No. Your cloud records remain associated '
            'with your account and supported records '
            'can be accessed after signing in again.',
        'لا. تظل سجلاتك السحابية مرتبطة بحسابك '
            'ويمكن الوصول إلى السجلات المدعومة '
            'بعد تسجيل الدخول مرة أخرى.',
      ),
      ),
      (
      _tr(
        context,
        'How do I change language or theme?',
        'كيف أغير اللغة أو المظهر؟',
      ),
      _tr(
        context,
        'Open Profile, then Settings. Choose Language '
            'or Dark Mode to customize the application.',
        'افتح الملف الشخصي ثم الإعدادات. اختر اللغة '
            'أو الوضع الداكن لتخصيص مظهر التطبيق.',
      ),
      ),
    ];

    return _SupportPage(
      title: l10n.helpCenter,
      children: [
        _SectionCard(
          icon: Icons.support_agent_rounded,
          title: _tr(
            context,
            'How can we help?',
            'كيف يمكننا مساعدتك؟',
          ),
          description: _tr(
            context,
            'Explore common questions and discover '
                'how to get the most out of NutriVision.',
            'تصفح الأسئلة الشائعة وتعرف على كيفية '
                'الاستفادة من وظائف NutriVision.',
          ),
        ),
        Text(
          _tr(
            context,
            'Frequently asked questions',
            'الأسئلة الشائعة',
          ),
          style: TextStyle(
            color: context.nutriTextPrimary,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        for (final question in questions)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: context.nutriSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: context.nutriBorder,
              ),
            ),
            child: ExpansionTile(
              shape: const Border(),
              collapsedShape: const Border(),
              leading: Icon(
                Icons.help_outline_rounded,
                color: context.nutriPrimary,
              ),
              title: Text(
                question.$1,
                style: TextStyle(
                  color: context.nutriTextPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              childrenPadding:
              const EdgeInsets.fromLTRB(16, 0, 16, 18),
              children: [
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    question.$2,
                    style: TextStyle(
                      color: context.nutriTextSecondary,
                      height: 1.7,
                    ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        _SectionCard(
          icon: Icons.info_outline_rounded,
          title: _tr(
            context,
            'About NutriVision',
            'حول NutriVision',
          ),
          description: _tr(
            context,
            'NutriVision v1.0.0\n\n'
                'AI-driven dietary health assistant.\n'
                'Making healthier food choices easier.',
            'NutriVision v1.0.0\n\n'
                'مساعد للتغذية والصحة الغذائية '
                'مدعوم بالذكاء الاصطناعي.\n'
                'نجعل اختيارات الطعام الصحي أسهل.',
          ),
        ),
      ],
    );
  }
}
