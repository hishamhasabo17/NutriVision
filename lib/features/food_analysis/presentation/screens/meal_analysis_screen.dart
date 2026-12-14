import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/analyzed_meal_item.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/meal_analysis_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/meal_analysis_state.dart';

import 'package:nutrivision/core/services/meal_photo_service.dart';

// ============================================================
// Localization helpers.
// ============================================================

String _tr(BuildContext context, String en, String ar) {
  return Localizations.localeOf(context).languageCode == 'ar'
      ? ar
      : en;
}

double? _parseGrams(String value) {
  var text = value.trim();

  const arabicDigits = '٠١٢٣٤٥٦٧٨٩';
  const persianDigits = '۰۱۲۳۴۵۶۷۸۹';

  for (var i = 0; i < 10; i++) {
    text = text
        .replaceAll(arabicDigits[i], '$i')
        .replaceAll(persianDigits[i], '$i');
  }

  text = text.replaceAll('٫', '.').replaceAll(',', '.');

  final amount = double.tryParse(text);

  if (amount == null ||
      !amount.isFinite ||
      amount <= 0 ||
      amount > 5000) {
    return null;
  }

  return amount;
}

// ============================================================
// Confirmed meal analysis result.
// ============================================================


class MealAnalysisResult {
  final AuthSessionSnapshot session;
  final List<AnalyzedMealItem> items;
  final List<int>? photoBytes;

  MealAnalysisResult({
    required this.session,
    required List<AnalyzedMealItem> items,
    List<int>? photoBytes,
  })  : items = List<AnalyzedMealItem>.unmodifiable(items),
        photoBytes = photoBytes == null
            ? null
            : List<int>.unmodifiable(photoBytes);
}


// ============================================================
// Public screen.
// ============================================================

class MealAnalysisScreen extends StatelessWidget {
  const MealAnalysisScreen({super.key});

  @override
  Widget build(BuildContext context) {
    if (!sl.isRegistered<MealAnalysisCubit>()) {
      return Scaffold(
        backgroundColor: context.nutriBackground,
        appBar: AppBar(
          title: Text(
            _tr(context, 'AI Meal Analysis', 'تحليل الوجبة'),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              _tr(
                context,
                'AI meal analysis is unavailable in this mode.',
                'تحليل الوجبات غير متاح في هذا الوضع.',
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }

    return BlocProvider<MealAnalysisCubit>(
      create: (_) => sl<MealAnalysisCubit>(),
      child: const _MealAnalysisView(),
    );
  }
}

enum _InputMode {
  description,
  photo,
}

enum _PickerError {
  unavailable,
  invalidSize,
}

// ============================================================
// Main analysis presentation.
// ============================================================

class _MealAnalysisView extends StatefulWidget {
  const _MealAnalysisView();

  @override
  State<_MealAnalysisView> createState() =>
      _MealAnalysisViewState();
}

class _MealAnalysisViewState extends State<_MealAnalysisView> {
  final TextEditingController _description =
  TextEditingController();

  final ImagePicker _picker = ImagePicker();

  _InputMode _mode = _InputMode.description;

  Uint8List? _photo;

  _PickerError? _pickerError;

  bool _picking = false;

  bool _returningResult = false;

  static const int _maxImageBytes = 5 * 1024 * 1024;

  // ==========================================================
  // Select a photo using the camera or gallery.
  // ==========================================================

  Future<void> _pickImage(ImageSource source) async {
    final cubit = context.read<MealAnalysisCubit>();

    if (_picking ||
        cubit.state.isBusy ||
        !cubit.hasCurrentSession) {
      return;
    }

    setState(() {
      _picking = true;
      _pickerError = null;
    });

    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );

      if (!mounted ||
          cubit.isClosed ||
          !cubit.hasCurrentSession ||
          file == null) {
        return;
      }

      final length = await file.length();

      if (!mounted ||
          cubit.isClosed ||
          !cubit.hasCurrentSession) {
        return;
      }

      if (length <= 0 || length > _maxImageBytes) {
        setState(() {
          _photo = null;
          _pickerError = _PickerError.invalidSize;
        });

        return;
      }

      final bytes = await file.readAsBytes();

      if (!mounted ||
          cubit.isClosed ||
          !cubit.hasCurrentSession) {
        return;
      }

      if (bytes.isEmpty ||
          bytes.lengthInBytes > _maxImageBytes) {
        setState(() {
          _photo = null;
          _pickerError = _PickerError.invalidSize;
        });

        return;
      }

      setState(() {
        _photo = bytes;
        _pickerError = null;
      });

      cubit.reset();
    } catch (_) {
      if (!mounted ||
          cubit.isClosed ||
          !cubit.hasCurrentSession) {
        return;
      }

      setState(() {
        _photo = null;
        _pickerError = _PickerError.unavailable;
      });
    } finally {
      if (mounted) {
        setState(() => _picking = false);
      }
    }
  }

  // ==========================================================
  // Analyze meal.
  // ==========================================================

  Future<void> _analyze() async {
    final cubit = context.read<MealAnalysisCubit>();

    if (_picking ||
        cubit.isClosed ||
        cubit.state.isBusy ||
        !cubit.hasCurrentSession) {
      return;
    }

    final description = _description.text.trim();

    final photo =
    _mode == _InputMode.photo ? _photo : null;

    if (_mode == _InputMode.photo && photo == null) {
      return;
    }

    if (_mode == _InputMode.description &&
        description.isEmpty) {
      return;
    }

    final language =
        Localizations.localeOf(context).languageCode;

    FocusScope.of(context).unfocus();

    await cubit.analyze(
      description: description,
      imageBytes: photo,
      languageCode: language,
    );
  }

  // ==========================================================
  // Confirm reviewed meal.
  // ==========================================================


  Future<void> _confirm() async {
    if (_returningResult ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final cubit = context.read<MealAnalysisCubit>();
    final session = cubit.activeSession;

    if (session == null ||
        !cubit.hasCurrentSession ||
        !cubit.state.canConfirm) {
      return;
    }

    final items = cubit.getConfirmedItems();

    if (items.isEmpty || !cubit.hasCurrentSession) {
      return;
    }

    final originalState = cubit.state;

    setState(() => _returningResult = true);

    try {
      final photo =
      _mode == _InputMode.photo ? _photo : null;

      final compressedPhoto = photo == null
          ? null
          : await MealPhotoService.compress(photo);

      if (!mounted ||
          cubit.isClosed ||
          !cubit.hasCurrentSession ||
          cubit.state != originalState ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }

      Navigator.of(context).pop<MealAnalysisResult>(
        MealAnalysisResult(
          session: session,
          items: items,
          photoBytes: compressedPhoto,
        ),
      );
    } catch (_) {
      if (!mounted || !cubit.hasCurrentSession) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _tr(
              context,
              'Unable to prepare meal photo. Try again.',
              'تعذر تجهيز صورة الوجبة. حاول مرة أخرى.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _returningResult = false);
      }
    }
  }

  @override
  void dispose() {
    _description.dispose();
    _photo = null;
    super.dispose();
  }

  // ==========================================================
  // Main screen.
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MealAnalysisCubit>();

    return BlocConsumer<MealAnalysisCubit, MealAnalysisState>(
      listener: (context, state) {
        if (state.isSessionInvalid) {
          _photo = null;
          _description.clear();
          _pickerError = null;
        }
      },
      builder: (context, state) {
        final invalid = state.isSessionInvalid ||
            !cubit.hasCurrentSession;

        return Scaffold(
          backgroundColor: context.nutriBackground,
          appBar: AppBar(
            backgroundColor: context.nutriBackground,
            foregroundColor: context.nutriTextPrimary,
            elevation: 0,
            title: Text(
              _tr(
                context,
                'AI Meal Analysis',
                'تحليل الوجبة',
              ),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          body: SafeArea(
            child: invalid
                ? _buildInvalidSession(context, state)
                : state.isReview
                ? _buildReview(context, state)
                : _buildInput(context, state),
          ),
        );
      },
    );
  }

  // ==========================================================
  // Invalid session.
  // ==========================================================

  Widget _buildInvalidSession(
      BuildContext context,
      MealAnalysisState state,
      ) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.lock_outline_rounded,
              size: 56,
              color: context.nutriPrimary,
            ),
            const SizedBox(height: 18),
            Text(
              state.error ==
                  MealAnalysisError.authenticationRequired
                  ? _tr(
                context,
                'Sign in to analyze your meals.',
                'سجل الدخول لتحليل وجباتك.',
              )
                  : _tr(
                context,
                'Your session has changed. Reopen this screen.',
                'تغيرت جلسة تسجيل الدخول. أعد فتح الشاشة.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.nutriTextPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // Describe meal or upload a photograph.
  // ==========================================================

  Widget _buildInput(
      BuildContext context,
      MealAnalysisState state,
      ) {
    final cubit = context.read<MealAnalysisCubit>();

    final busy = state.isBusy || _picking;

    final hasInput = _mode == _InputMode.description
        ? _description.text.trim().isNotEmpty
        : _photo != null;

    final pickerError = _pickerError;

    final String buttonLabel;

    if (_picking) {
      buttonLabel = _tr(
        context,
        'Loading image...',
        'جارٍ تحميل الصورة...',
      );
    } else if (state.isRecognizing) {
      buttonLabel = _tr(
        context,
        'Recognizing meal...',
        'جارٍ التعرف على الوجبة...',
      );
    } else if (state.isMatching) {
      buttonLabel = _tr(
        context,
        'Finding nutrition data...',
        'جارٍ البحث عن القيم الغذائية...',
      );
    } else {
      buttonLabel = _tr(
        context,
        'Analyze with AI',
        'تحليل بالذكاء الاصطناعي',
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      keyboardDismissBehavior:
      ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        SegmentedButton<_InputMode>(
          segments: [
            ButtonSegment(
              value: _InputMode.description,
              label: Text(
                _tr(context, 'Describe Meal', 'وصف الوجبة'),
              ),
              icon: const Icon(Icons.edit_note_rounded),
            ),
            ButtonSegment(
              value: _InputMode.photo,
              label: Text(
                _tr(context, 'Meal Photo', 'صورة الوجبة'),
              ),
              icon: const Icon(Icons.camera_alt_outlined),
            ),
          ],
          selected: {_mode},
          showSelectedIcon: false,
          onSelectionChanged: busy
              ? null
              : (selection) {
            setState(() {
              _mode = selection.single;
              _pickerError = null;
            });

            cubit.reset();
          },
        ),

        const SizedBox(height: 24),

        if (_mode == _InputMode.photo) ...[
          _buildPhotoCard(context, busy),
          const SizedBox(height: 20),
        ],

        Text(
          _mode == _InputMode.description
              ? _tr(
            context,
            'Describe your meal',
            'صف وجبتك',
          )
              : _tr(
            context,
            'Additional details (optional)',
            'تفاصيل إضافية (اختياري)',
          ),
          style: TextStyle(
            color: context.nutriTextPrimary,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),

        const SizedBox(height: 10),

        TextField(
          controller: _description,
          enabled: !busy,
          maxLength: 1000,
          minLines: _mode == _InputMode.description ? 5 : 2,
          maxLines: 7,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: _tr(
              context,
              'e.g. grilled chicken with rice and vegetables',
              'مثال: فراخ مشوية مع أرز وخضروات',
            ),
            filled: true,
            fillColor: context.nutriSurface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),

        const SizedBox(height: 12),

        _SurfaceCard(
          child: Text(
            _tr(
              context,
              'Your photo or description will be sent to Gemini '
                  'for analysis. Review estimated portions '
                  'before recording your meal.',
              'سيتم إرسال الصورة أو الوصف إلى Gemini للتحليل. '
                  'راجع الكميات التقديرية قبل تسجيل الوجبة.',
            ),
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 12,
              height: 1.6,
            ),
          ),
        ),

        const SizedBox(height: 18),

        if (pickerError != null)
          _ErrorText(
            message: pickerError == _PickerError.invalidSize
                ? _tr(
              context,
              'Choose a valid image up to 5 MB.',
              'اختر صورة صالحة لا تتجاوز 5 ميجابايت.',
            )
                : _tr(
              context,
              'Unable to open the image. Check permissions.',
              'تعذر فتح الصورة. تحقق من الأذونات.',
            ),
          ),

        if (state.isFailure)
          _ErrorText(
            message: _analysisError(context, state.error),
          ),

        FilledButton.icon(
          key: const ValueKey('analyze_meal_button'),
          onPressed: busy || !hasInput ? null : _analyze,
          icon: busy
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
            ),
          )
              : const Icon(Icons.auto_awesome_rounded),
          label: Text(
            buttonLabel,
            textAlign: TextAlign.center,
          ),
          style: _primaryButtonStyle(context),
        ),
      ],
    );
  }

  // ==========================================================
  // Camera and gallery card.
  // ==========================================================

  Widget _buildPhotoCard(
      BuildContext context,
      bool busy,
      ) {
    final photo = _photo;

    return _SurfaceCard(
      child: Column(
        children: [
          if (photo != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.memory(
                photo,
                width: double.infinity,
                height: 210,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) {
                  return const SizedBox(
                    height: 150,
                    child: Center(
                      child: Icon(
                        Icons.broken_image_outlined,
                        size: 44,
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 10),

            TextButton.icon(
              onPressed: busy
                  ? null
                  : () {
                setState(() {
                  _photo = null;
                  _pickerError = null;
                });
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: Text(
                _tr(context, 'Remove photo', 'إزالة الصورة'),
              ),
            ),
          ] else ...[
            Container(
              width: 74,
              height: 74,
              decoration: BoxDecoration(
                color: context.nutriIconTint,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Icon(
                Icons.add_a_photo_outlined,
                color: context.nutriPrimary,
                size: 36,
              ),
            ),

            const SizedBox(height: 16),

            Text(
              _tr(
                context,
                'Upload or take a meal photo',
                'اختر صورة أو التقط صورة للوجبة',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.nutriTextPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 8),

            Text(
              _tr(
                context,
                'Use a clear photo showing all food components.',
                'استخدم صورة واضحة لجميع مكونات الوجبة.',
              ),
              textAlign: TextAlign.center,
              style: TextStyle(
                color: context.nutriTextSecondary,
                fontSize: 12,
                height: 1.5,
              ),
            ),
          ],

          const SizedBox(height: 18),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey('meal_camera_button'),
              onPressed: busy
                  ? null
                  : () => _pickImage(ImageSource.camera),
              icon: const Icon(Icons.camera_alt_outlined),
              label: Text(
                _tr(context, 'Take Photo', 'التقاط صورة'),
              ),
            ),
          ),

          const SizedBox(height: 8),

          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const ValueKey('meal_gallery_button'),
              onPressed: busy
                  ? null
                  : () => _pickImage(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(
                _tr(
                  context,
                  'Choose from Gallery',
                  'اختيار من المعرض',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // Review analysis results.
  // ==========================================================

  Widget _buildReview(
      BuildContext context,
      MealAnalysisState state,
      ) {
    final cubit = context.read<MealAnalysisCubit>();

    final photo = _photo;

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 30),
      keyboardDismissBehavior:
      ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (_mode == _InputMode.photo && photo != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.memory(
              photo,
              height: 170,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
              const SizedBox.shrink(),
            ),
          ),

          const SizedBox(height: 16),
        ],

        Text(
          _tr(
            context,
            'Review your meal',
            'راجع مكونات وجبتك',
          ),
          style: TextStyle(
            color: context.nutriTextPrimary,
            fontSize: 23,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          _tr(
            context,
            'Select the correct food and confirm its portion. '
                'AI estimates may be inaccurate.',
            'اختر الطعام المطابق وأكد الكمية. '
                'قد تكون تقديرات الذكاء الاصطناعي غير دقيقة.',
          ),
          style: TextStyle(
            color: context.nutriTextSecondary,
            fontSize: 13,
            height: 1.6,
          ),
        ),

        const SizedBox(height: 18),

        _NutritionTotals(state: state),

        const SizedBox(height: 18),

        if (state.error != null)
          _ErrorText(
            message: _analysisError(context, state.error),
          ),

        for (var i = 0; i < state.entries.length; i++) ...[
          _MatchCard(
            key: ValueKey('recognized_food_$i'),
            index: i,
            entry: state.entries[i],
            busy: state.isBusy,
            isMatching: state.matchingIndex == i,
          ),

          const SizedBox(height: 14),
        ],

        if (state.unresolvedCount > 0)
          _ErrorText(
            message: _tr(
              context,
              '${state.unresolvedCount} items require review.',
              'عدد المكونات التي تحتاج مراجعة: '
                  '${state.unresolvedCount}',
            ),
          ),

        FilledButton.icon(
          key: const ValueKey('confirm_analyzed_meal'),
          onPressed: state.canConfirm && !_returningResult
              ? _confirm
              : null,
          icon: const Icon(Icons.check_circle_outline_rounded),
          label: Text(
            _tr(
              context,
              'Confirm & Continue',
              'تأكيد ومتابعة',
            ),
          ),
          style: _primaryButtonStyle(context),
        ),

        const SizedBox(height: 10),

        OutlinedButton.icon(
          onPressed: state.isBusy ? null : cubit.reset,
          icon: const Icon(Icons.edit_outlined),
          label: Text(
            _tr(
              context,
              'Edit Input / Analyze Again',
              'تعديل المدخلات وإعادة التحليل',
            ),
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Food match and portion editor.
// ============================================================

class _MatchCard extends StatefulWidget {
  final int index;
  final MealAnalysisEntry entry;
  final bool busy;
  final bool isMatching;

  const _MatchCard({
    super.key,
    required this.index,
    required this.entry,
    required this.busy,
    required this.isMatching,
  });

  @override
  State<_MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<_MatchCard> {
  late final TextEditingController _query;

  late final TextEditingController _grams;

  @override
  void initState() {
    super.initState();

    _query = TextEditingController(
      text: widget.entry.match.recognizedFood.searchQuery,
    );

    _grams = TextEditingController(
      text: widget.entry.grams?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _query.dispose();
    _grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MealAnalysisCubit>();

    final entry = widget.entry;
    final match = entry.match;
    final selectedFood = entry.selectedFood;
    final confirmed = entry.confirmedItem;

    final enabled = !widget.busy && !entry.excluded;

    final selectedId = match.candidates.any(
          (candidate) => candidate.id == selectedFood?.id,
    )
        ? selectedFood?.id
        : null;

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.restaurant_outlined,
                color: context.nutriPrimary,
              ),

              const SizedBox(width: 10),

              Expanded(
                child: Text(
                  match.recognizedFood.name,
                  style: TextStyle(
                    color: context.nutriTextPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),

              if (confirmed != null)
                Icon(
                  Icons.check_circle_rounded,
                  color: context.nutriPrimary,
                ),
            ],
          ),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(
              _tr(
                context,
                'Exclude this item',
                'استبعاد هذا المكون',
              ),
            ),
            value: entry.excluded,
            onChanged: widget.busy
                ? null
                : (value) => cubit.setExcluded(
              index: widget.index,
              excluded: value,
            ),
          ),

          if (!entry.excluded) ...[
            if (match.hasCandidates) ...[
              Text(
                _tr(
                  context,
                  'Select matching food',
                  'اختر الطعام المطابق',
                ),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 8),

              DropdownButton<String>(
                isExpanded: true,
                value: selectedId,
                hint: Text(
                  _tr(
                    context,
                    'Choose a USDA food',
                    'اختر طعامًا من USDA',
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                items: [
                  for (final candidate in match.candidates)
                    DropdownMenuItem<String>(
                      value: candidate.id,
                      child: Text(
                        '${candidate.name} '
                            '(${candidate.caloriesPer100g.toStringAsFixed(0)} kcal/100g)',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: enabled
                    ? (id) {
                  if (id != null) {
                    cubit.selectCandidate(
                      index: widget.index,
                      foodId: id,
                    );
                  }
                }
                    : null,
              ),
            ] else
              _ErrorText(
                message: match.hasFailed
                    ? _tr(
                  context,
                  'Nutrition search failed.',
                  'تعذر البحث عن القيم الغذائية.',
                )
                    : _tr(
                  context,
                  'No suitable match. Try another search term.',
                  'لا توجد مطابقة مناسبة. جرب كلمة بحث أخرى.',
                ),
              ),

            const SizedBox(height: 12),

            TextField(
              controller: _query,
              enabled: enabled,
              maxLength: 160,
              decoration: InputDecoration(
                counterText: '',
                labelText: _tr(
                  context,
                  'Nutrition search',
                  'البحث عن الطعام',
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),

            const SizedBox(height: 8),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: enabled
                    ? () => cubit.retryMatch(
                  index: widget.index,
                  query: _query.text,
                )
                    : null,
                icon: widget.isMatching
                    ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(Icons.search_rounded),
                label: Text(
                  _tr(context, 'Search Again', 'إعادة البحث'),
                ),
              ),
            ),

            const SizedBox(height: 14),

            TextField(
              key: ValueKey('portion_${widget.index}'),
              controller: _grams,
              enabled: enabled,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _tr(
                  context,
                  'Portion weight',
                  'وزن الحصة',
                ),
                suffixText: _tr(context, 'g', 'جم'),
                helperText: _tr(
                  context,
                  'Review the estimated weight.',
                  'راجع الوزن التقديري.',
                ),
                errorText: entry.grams == null &&
                    _grams.text.trim().isNotEmpty
                    ? _tr(
                  context,
                  'Enter a valid weight up to 5000 g.',
                  'أدخل وزنًا صالحًا حتى 5000 جم.',
                )
                    : null,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onChanged: (value) {
                cubit.updateGrams(
                  index: widget.index,
                  grams: _parseGrams(value),
                );

                setState(() {});
              },
            ),

            if (selectedFood != null) ...[
              const SizedBox(height: 12),

              Text(
                '${selectedFood.name}\n'
                    '${selectedFood.preparation}',
                style: TextStyle(
                  color: context.nutriTextSecondary,
                  fontSize: 12,
                ),
              ),
            ],

            if (confirmed != null) ...[
              const SizedBox(height: 12),

              Text(
                '${confirmed.roundedCalories} '
                    '${_tr(context, 'kcal', 'سعر حراري')}',
                style: TextStyle(
                  color: context.nutriPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// ============================================================
// Nutrition totals.
// ============================================================

class _NutritionTotals extends StatelessWidget {
  final MealAnalysisState state;

  const _NutritionTotals({
    required this.state,
  });

  @override
  Widget build(BuildContext context) {
    final gram = _tr(context, 'g', 'جم');
    final kcal = _tr(context, 'kcal', 'سعر حراري');

    return _SurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr(
              context,
              'Selected Nutrition',
              'القيم الغذائية للعناصر المختارة',
            ),
            style: TextStyle(
              color: context.nutriTextPrimary,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),

          const SizedBox(height: 14),

          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: _tr(context, 'Calories', 'السعرات'),
                  value: '${state.totalCalories.round()} $kcal',
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: _MetricTile(
                  label: _tr(context, 'Protein', 'البروتين'),
                  value: '${state.totalProtein.toStringAsFixed(1)} $gram',
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  label: _tr(context, 'Carbs', 'الكربوهيدرات'),
                  value: '${state.totalCarbs.toStringAsFixed(1)} $gram',
                ),
              ),

              const SizedBox(width: 10),

              Expanded(
                child: _MetricTile(
                  label: _tr(context, 'Fat', 'الدهون'),
                  value: '${state.totalFat.toStringAsFixed(1)} $gram',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;

  const _MetricTile({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.nutriBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: context.nutriTextSecondary,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            value,
            style: TextStyle(
              color: context.nutriPrimary,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// Shared surface and button styling.
// ============================================================

class _SurfaceCard extends StatelessWidget {
  final Widget child;

  const _SurfaceCard({
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: context.nutriSurface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: context.nutriBorder,
        ),
        boxShadow: context.nutriCardShadow,
      ),
      child: child,
    );
  }
}

ButtonStyle _primaryButtonStyle(BuildContext context) {
  return FilledButton.styleFrom(
    backgroundColor: context.nutriPrimary,
    foregroundColor: context.nutriOnPrimary,
    minimumSize: const Size(0, 54),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
    ),
  );
}

// ============================================================
// Error messages.
// ============================================================

class _ErrorText extends StatelessWidget {
  final String message;

  const _ErrorText({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        message,
        style: TextStyle(
          color: colors.onErrorContainer,
          fontSize: 13,
          height: 1.5,
        ),
      ),
    );
  }
}

String _analysisError(
    BuildContext context,
    MealAnalysisError? error,
    ) {
  return switch (error) {
    MealAnalysisError.invalidInput => _tr(
      context,
      'Provide a valid description or image.',
      'أدخل وصفًا أو صورة صالحة.',
    ),
    MealAnalysisError.noFood => _tr(
      context,
      'No food was recognized.',
      'لم يتم التعرف على أي طعام.',
    ),
    MealAnalysisError.unclearImage => _tr(
      context,
      'Try a clearer photo or description.',
      'جرب صورة أو وصفًا أوضح.',
    ),
    MealAnalysisError.matchingFailed => _tr(
      context,
      'Nutrition matching failed. Try again.',
      'تعذرت مطابقة القيم الغذائية. حاول مرة أخرى.',
    ),
    MealAnalysisError.authenticationRequired => _tr(
      context,
      'Sign in to continue.',
      'سجل الدخول للمتابعة.',
    ),
    MealAnalysisError.sessionChanged => _tr(
      context,
      'Your session has changed.',
      'تغيرت جلسة تسجيل الدخول.',
    ),
    _ => _tr(
      context,
      'Analysis failed. Check your connection and try again.',
      'تعذر تحليل الوجبة. تحقق من اتصالك بالإنترنت وحاول مرة أخرى.',
    ),
  };
}
