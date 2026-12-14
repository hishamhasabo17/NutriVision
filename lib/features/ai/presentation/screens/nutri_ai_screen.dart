import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/constants/app_colors.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/features/ai/domain/failures/nutri_ai_failure.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_cubit.dart';
import 'package:nutrivision/features/ai/presentation/cubit/nutri_ai_state.dart';
import 'package:nutrivision/features/ai/presentation/widgets/nutri_ai_planning_state.dart';
import 'package:nutrivision/l10n/app_localizations.dart';

import 'ai_recommendations_screen.dart';
import 'ai_meal_plan_screen.dart';
import 'my_meal_plans_screen.dart';

class NutriAiScreen extends StatelessWidget {
  final bool isLoading;

  const NutriAiScreen({
    super.key,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Scaffold(
        backgroundColor: context.nutriBackground,
        body: const SafeArea(
          child: NutriAiPlanningState(),
        ),
      );
    }

    return BlocProvider<NutriAiCubit>(
      create: (_) => sl<NutriAiCubit>(),
      child: const _NutriAiView(),
    );
  }
}

class _NutriAiView extends StatefulWidget {
  const _NutriAiView();

  @override
  State<_NutriAiView> createState() =>
      _NutriAiViewState();
}

class _NutriAiViewState extends State<_NutriAiView> {
  final TextEditingController _controller =
  TextEditingController();

  final ScrollController _scroll =
  ScrollController();

  final FocusNode _inputFocusNode = FocusNode();

  bool _isNavigating = false;
  bool _scrollScheduled = false;
  bool _sessionInvalidated = false;

  // ==========================================================
  // Interaction and session protection.
  // ==========================================================

  bool get _canInteract {
    if (!mounted ||
        _isNavigating ||
        _sessionInvalidated ||
        ModalRoute.of(context)?.isCurrent != true) {
      return false;
    }

    final cubit = context.read<NutriAiCubit>();

    return !cubit.isClosed &&
        !cubit.state.isSessionInvalid;
  }

  bool _isArabic(BuildContext context) {
    return Localizations.localeOf(context)
        .languageCode ==
        'ar';
  }

  // ==========================================================
  // Permanently clear local session-owned input.
  // ==========================================================

  void _clearSessionInput() {
    if (!mounted) {
      return;
    }

    _sessionInvalidated = true;

    _inputFocusNode.unfocus();

    _controller.clear();
  }

  // ==========================================================
  // Handle Cubit state changes.
  // ==========================================================

  void _onStateChanged(
      BuildContext context,
      NutriAiState state,
      ) {
    if (!mounted) {
      return;
    }

    if (state.isSessionInvalid) {
      _clearSessionInput();

      return;
    }

    if (!_sessionInvalidated) {
      _scrollToEnd();
    }
  }

  // ==========================================================
  // Send a protected chat message.
  // ==========================================================

  void _send(String text) {
    if (!_canInteract) {
      return;
    }

    final value = text.trim();

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid ||
        value.isEmpty ||
        !cubit.state.canSendMessage) {
      return;
    }

    if (_controller.text.trim() == value) {
      _controller.clear();
    }

    unawaited(
      cubit.sendMessage(value),
    );
  }

  // ==========================================================
  // Retry only a valid failed chat request.
  // ==========================================================

  void _retry() {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid ||
        !cubit.state.canRetryChat) {
      return;
    }

    final failure = cubit.state.failure;

    if (failure != null &&
        (failure.operation != NutriAiOperation.chat ||
            !failure.isRetryable)) {
      return;
    }

    unawaited(
      cubit.retry(),
    );
  }

  // ==========================================================
  // Protected navigation.
  // ==========================================================

  Future<void> _openDestination(
      Widget destination,
      ) async {
    if (!_canInteract) {
      return;
    }

    final cubit = context.read<NutriAiCubit>();

    if (cubit.isClosed ||
        cubit.state.isSessionInvalid) {
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    try {
      _inputFocusNode.unfocus();

      FocusScope.of(context).unfocus();

      // Verify session availability again
      // before creating the destination route.

      if (!mounted ||
          _sessionInvalidated ||
          cubit.isClosed ||
          cubit.state.isSessionInvalid ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => destination,
        ),
      );
    } finally {
      if (mounted) {
        // The session may have changed while the
        // destination screen was open.

        if (cubit.isClosed ||
            cubit.state.isSessionInvalid ||
            _sessionInvalidated) {
          _clearSessionInput();
        }

        setState(() {
          _isNavigating = false;
        });

        if (!_sessionInvalidated &&
            !cubit.isClosed &&
            !cubit.state.isSessionInvalid &&
            ModalRoute.of(context)?.isCurrent == true) {
          _scrollToEnd();
        }
      }
    }
  }

  Future<void> _openRecommendations() {
    return _openDestination(
      const AiRecommendationsScreen(),
    );
  }


  Future<void> _openMealPlan() {
    return _openDestination(
      const AiMealPlanScreen(),
    );
  }

  Future<void> _openSavedPlans() {
    return _openDestination(
      const MyMealPlansScreen(),
    );
  }


  // ==========================================================
  // Safe automatic scrolling.
  // ==========================================================

  void _scrollToEnd() {
    if (!mounted ||
        _scrollScheduled ||
        _sessionInvalidated) {
      return;
    }

    _scrollScheduled = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scrollScheduled = false;

      if (!mounted ||
          _sessionInvalidated ||
          !_scroll.hasClients ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      final cubit = context.read<NutriAiCubit>();

      if (cubit.isClosed ||
          cubit.state.isSessionInvalid) {
        return;
      }

      final position = _scroll.position;

      if (!position.hasContentDimensions) {
        return;
      }

      unawaited(
        _scroll.animateTo(
          position.maxScrollExtent,
          duration: const Duration(
            milliseconds: 250,
          ),
          curve: Curves.easeOut,
        ),
      );
    });
  }

  // ==========================================================
  // Localize typed failures.
  //
  // Failure behavior never depends on display strings.
  // ==========================================================

  String _localizedError(
      BuildContext context,
      NutriAiState state,
      ) {
    final l10n = AppLocalizations.of(context);

    final failure = state.failure;

    final isArabic = _isArabic(context);

    // Safe compatibility fallback.

    if (failure == null) {
      if (!isArabic) {
        return state.errorMessage ??
            l10n.somethingWentWrong;
      }

      return l10n.somethingWentWrong;
    }

    if (!isArabic) {
      return failure.message;
    }

    switch (failure.type) {
      case NutriAiFailureType.sessionChanged:
        return 'تغيرت جلسة تسجيل الدخول. '
            'يرجى إعادة فتح المساعد.';

      case NutriAiFailureType.authenticationRequired:
        return 'يجب تسجيل الدخول لاستخدام المساعد.';

      case NutriAiFailureType.network:
        return 'تحقق من اتصال الإنترنت '
            'وحاول مرة أخرى.';

      case NutriAiFailureType.timeout:
        return 'انتهت مهلة الطلب. '
            'حاول مرة أخرى.';

      case NutriAiFailureType.invalidInput:
        return 'الطلب غير صالح. '
            'تحقق من المدخلات.';

      case NutriAiFailureType.invalidResponse:
        return 'تعذر الحصول على رد صالح من المساعد. '
            'حاول مرة أخرى.';

      case NutriAiFailureType.noAlternatives:
        return 'لا توجد بدائل متاحة لهذا الطلب.';

      case NutriAiFailureType.unsupportedOperation:
        return 'هذه العملية غير متاحة حاليًا.';

      case NutriAiFailureType.persistence:
        return 'تعذر تأكيد حفظ التغييرات.';

      case NutriAiFailureType.unknown:
        if (failure.operation ==
            NutriAiOperation.chat) {
          return 'تعذر الحصول على رد. '
              'حاول مرة أخرى.';
        }

        return l10n.somethingWentWrong;
    }
  }

  // ==========================================================
  // Session invalidation presentation.
  // ==========================================================

  Widget _buildInvalidSession(
      BuildContext context,
      NutriAiState state,
      ) {
    final isArabic = _isArabic(context);

    final authenticationRequired =
        state.failure?.type ==
            NutriAiFailureType.authenticationRequired;

    final title = authenticationRequired
        ? isArabic
        ? 'تسجيل الدخول مطلوب'
        : 'Sign in required'
        : isArabic
        ? 'الجلسة غير صالحة'
        : 'Session unavailable';

    final description = authenticationRequired
        ? isArabic
        ? 'سجل الدخول ثم أعد فتح NutriAI.'
        : 'Sign in and reopen NutriAI.'
        : isArabic
        ? 'تم إغلاق المحادثة السابقة لحماية بياناتك. '
        'أعد فتح المساعد للمتابعة.'
        : 'Your previous conversation was closed '
        'to protect your data. Reopen NutriAI '
        'to continue.';

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 360,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: AppColors.aiPurple.withValues(
                    alpha: 0.10,
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 36,
                  color: AppColors.aiPurple,
                ),
              ),

              const SizedBox(height: 20),

              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: context.nutriTextPrimary,
                ),
              ),

              const SizedBox(height: 10),

              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: context.nutriTextSecondary,
                ),
              ),

              // NutriAI may also be hosted inside
              // a bottom-navigation destination.
              //
              // Never force an invalid Navigator pop.

              if (Navigator.of(context).canPop()) ...[
                const SizedBox(height: 24),

                FilledButton.icon(
                  onPressed: () {
                    if (!mounted ||
                        ModalRoute.of(context)
                            ?.isCurrent !=
                            true) {
                      return;
                    }

                    unawaited(
                      Navigator.of(context).maybePop(),
                    );
                  },
                  icon: const Icon(
                    Icons.arrow_back_rounded,
                  ),
                  label: Text(
                    isArabic
                        ? 'رجوع'
                        : 'Go back',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor:
                    context.nutriPrimary,
                    foregroundColor:
                    context.nutriOnPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // Dispose local controllers and focus resources.
  // ==========================================================

  @override
  void dispose() {
    _sessionInvalidated = true;

    _inputFocusNode.dispose();

    _controller.dispose();

    _scroll.dispose();

    super.dispose();
  }

  // ==========================================================
  // Build the protected AI chat screen.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    final quickPrompts = [
      l10n.aiPromptToday,
      l10n.aiPromptHighProtein,
    ];

    return BlocConsumer<NutriAiCubit, NutriAiState>(
      listenWhen: (previous, current) =>
      previous.isSessionInvalid !=
          current.isSessionInvalid ||
          previous.messages.length !=
              current.messages.length ||
          previous.status != current.status ||
          previous.failure != current.failure,

      listener: _onStateChanged,

      builder: (context, state) {
        final sessionInvalid =
            _sessionInvalidated ||
                state.isSessionInvalid;

        // An initial invalid state may have been emitted
        // before BlocConsumer subscribed to the Cubit.

        if (sessionInvalid &&
            !_sessionInvalidated) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) {
            if (mounted) {
              _clearSessionInput();
            }
          });
        }

        final navigationEnabled =
            !_isNavigating &&
                !sessionInvalid;

        final inputEnabled =
            navigationEnabled &&
                state.canSendMessage;

        return Scaffold(
          backgroundColor:
          context.nutriBackground,
          body: SafeArea(
            child: Column(
              children: [

                _Header(
                  enabled: navigationEnabled,
                  onRecommendations: _openRecommendations,
                  onMealPlan: _openMealPlan,
                ),

                if (!sessionInvalid)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      20,
                      0,
                      20,
                      10,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const ValueKey('nutri_ai_saved_plans'),
                        onPressed: navigationEnabled
                            ? _openSavedPlans
                            : null,
                        icon: const Icon(
                          Icons.bookmarks_outlined,
                          size: 20,
                        ),
                        label: Text(
                          _isArabic(context)
                              ? 'خططي الغذائية'
                              : 'My Meal Plans',
                        ),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 46),
                          foregroundColor: context.nutriPrimary,
                          backgroundColor: context.nutriSurface,
                          side: BorderSide(
                            color: context.nutriBorder,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),


                // ============================================
                // Session invalidation takes precedence
                // over all conversation content.
                // ============================================

                if (sessionInvalid)
                  Expanded(
                    child: _buildInvalidSession(
                      context,
                      state,
                    ),
                  )
                else ...[
                  Expanded(
                    child: _buildConversation(
                      context,
                      state,
                    ),
                  ),

                  _QuickPrompts(
                    prompts: quickPrompts,
                    enabled: inputEnabled,
                    onTap: _send,
                  ),

                  _InputBar(
                    controller: _controller,
                    focusNode: _inputFocusNode,
                    enabled: inputEnabled,
                    onSend: _send,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // Render only the currently accepted conversation.
  // ==========================================================

  Widget _buildConversation(
      BuildContext context,
      NutriAiState state,
      ) {
    final l10n = AppLocalizations.of(context);

    final showError =
        state.isFailure &&
            (state.failure != null ||
                state.errorMessage != null);

    final showTyping = state.isLoading;

    final extra =
        (showTyping ? 1 : 0) +
            (showError ? 1 : 0);

    final failure = state.failure;

    final retryAllowed =
        state.canRetryChat &&
            !_isNavigating &&
            !_sessionInvalidated &&
            !state.isSessionInvalid &&
            (failure == null ||
                (failure.operation ==
                    NutriAiOperation.chat &&
                    failure.isRetryable));

    return ListView.separated(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(
        16,
        8,
        16,
        8,
      ),
      itemCount: state.messages.length + extra,
      separatorBuilder: (_, _) =>
      const SizedBox(height: 10),
      itemBuilder: (_, index) {
        // Render accepted chat messages first.

        if (index < state.messages.length) {
          return _MessageBlock(
            message: state.messages[index],
          );
        }

        // Render the typing indicator.

        final extraIndex =
            index - state.messages.length;

        if (showTyping && extraIndex == 0) {
          return const _TypingBubble();
        }

        // Render a localized typed error.

        return _ErrorBubble(
          message: _localizedError(
            context,
            state,
          ),
          retryLabel: l10n.retry,
          onRetry: retryAllowed
              ? _retry
              : null,
        );
      },
    );
  }
}

// ============================================================
// NutriAI header.
// ============================================================

class _Header extends StatelessWidget {
  final bool enabled;

  final VoidCallback onRecommendations;

  final VoidCallback onMealPlan;

  const _Header({
    required this.enabled,
    required this.onRecommendations,
    required this.onMealPlan,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        20,
        16,
        20,
        8,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.nutriAI,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color:
                    context.nutriTextPrimary,
                  ),
                ),

                const SizedBox(height: 2),

                Text(
                  l10n.aiAssistantSubtitle,
                  textAlign: TextAlign.start,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.aiPurple,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          _HeaderAction(
            tooltip: l10n.recommendations,
            icon: Icons.auto_awesome,
            background: AppColors.aiPurple,
            foreground: context.nutriOnPrimary,
            onTap: enabled
                ? onRecommendations
                : null,
          ),

          const SizedBox(width: 8),

          _HeaderAction(
            tooltip: l10n.mealPlan,
            icon: Icons.restaurant_menu_rounded,
            background: context.nutriPrimary,
            foreground: context.nutriOnPrimary,
            onTap: enabled
                ? onMealPlan
                : null,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Accessible header action.
// ============================================================

class _HeaderAction extends StatelessWidget {
  final String tooltip;

  final IconData icon;

  final Color background;

  final Color foreground;

  final VoidCallback? onTap;

  const _HeaderAction({
    required this.tooltip,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        enabled: onTap != null,
        child: Material(
          color: onTap != null
              ? background
              : background.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius:
            BorderRadius.circular(14),
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                icon,
                color: foreground,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Chat message container.
// ============================================================

class _MessageBlock extends StatelessWidget {
  final ChatMessage message;

  const _MessageBlock({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: message.isUser
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        _Bubble(
          text: message.text,
          isUser: message.isUser,
        ),
      ],
    );
  }
}

// ============================================================
// Chat message bubble.
// ============================================================

class _Bubble extends StatelessWidget {
  final String text;

  final bool isUser;

  const _Bubble({
    required this.text,
    required this.isUser,
  });

  @override
  Widget build(BuildContext context) {
    final maxWidth =
        MediaQuery.sizeOf(context).width * 0.75;

    return Container(
      constraints: BoxConstraints(
        maxWidth: maxWidth,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      decoration: BoxDecoration(
        color: isUser
            ? context.nutriPrimary
            : AppColors.aiPurple.withValues(
          alpha: 0.12,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        textAlign: TextAlign.start,
        style: TextStyle(
          fontSize: 14,
          color: isUser
              ? context.nutriOnPrimary
              : context.nutriTextPrimary,
        ),
      ),
    );
  }
}

// ============================================================
// AI typing indicator.
// ============================================================

class _TypingBubble extends StatelessWidget {
  const _TypingBubble();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color: AppColors.aiPurple.withValues(
            alpha: 0.12,
          ),
          borderRadius:
          BorderRadius.circular(16),
        ),
        child: const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.aiPurple,
          ),
        ),
      ),
    );
  }
}

// ============================================================
// Typed error presentation.
//
// Non-retryable errors do not show a retry action.
// ============================================================

class _ErrorBubble extends StatelessWidget {
  final String message;

  final String retryLabel;

  final VoidCallback? onRetry;

  const _ErrorBubble({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        constraints: BoxConstraints(
          maxWidth:
          MediaQuery.sizeOf(context).width *
              0.75,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: AppColors.error.withValues(
            alpha: 0.08,
          ),
          borderRadius:
          BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.error.withValues(
              alpha: 0.3,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message,
              textAlign: TextAlign.start,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.error,
              ),
            ),

            // Only show retry when it is valid.

            if (onRetry != null) ...[
              const SizedBox(height: 6),

              Semantics(
                button: true,
                enabled: true,
                child: InkWell(
                  onTap: onRetry,
                  borderRadius:
                  BorderRadius.circular(6),
                  child: Padding(
                    padding:
                    const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 2,
                    ),
                    child: Text(
                      retryLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight:
                        FontWeight.w700,
                        color: AppColors.aiPurple,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ============================================================
// Quick prompt actions.
// ============================================================

class _QuickPrompts extends StatelessWidget {
  final List<String> prompts;

  final bool enabled;

  final ValueChanged<String> onTap;

  const _QuickPrompts({
    required this.prompts,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        4,
        16,
        8,
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final prompt in prompts)
            ActionChip(
              label: Text(
                prompt,
                style: const TextStyle(
                  fontSize: 12,
                ),
              ),
              backgroundColor:
              context.nutriSurface,
              side: BorderSide(
                color: context.nutriBorder,
              ),
              onPressed: enabled
                  ? () => onTap(prompt)
                  : null,
            ),
        ],
      ),
    );
  }
}

// ============================================================
// Protected chat input.
//
// The parent owns and disposes both the controller
// and the focus node.
// ============================================================

class _InputBar extends StatelessWidget {
  final TextEditingController controller;

  final FocusNode focusNode;

  final bool enabled;

  final ValueChanged<String> onSend;

  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12,
      ),
      child: Container(
        padding:
        const EdgeInsetsDirectional.fromSTEB(
          16,
          4,
          6,
          4,
        ),
        decoration: BoxDecoration(
          color: context.nutriSurface,
          borderRadius:
          BorderRadius.circular(24),
          border: Border.all(
            color: context.nutriBorder,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                enabled: enabled,
                onSubmitted: enabled
                    ? onSend
                    : null,
                textInputAction:
                TextInputAction.send,
                textAlign: TextAlign.start,
                decoration: InputDecoration(
                  hintText: l10n.askNutriAI,
                  border: InputBorder.none,
                ),
              ),
            ),

            ValueListenableBuilder<
                TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final canSend =
                    enabled &&
                        value.text.trim().isNotEmpty;

                return Tooltip(
                  message: l10n.sendMessage,
                  child: Semantics(
                    button: true,
                    enabled: canSend,
                    child: Material(
                      color: canSend
                          ? AppColors.aiPurple
                          : AppColors.aiPurple
                          .withValues(
                        alpha: 0.4,
                      ),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder:
                        const CircleBorder(),
                        onTap: canSend
                            ? () => onSend(
                          controller.text,
                        )
                            : null,
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(
                            Icons.arrow_upward,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
