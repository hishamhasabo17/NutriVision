
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/services/auth_session_service.dart';

import 'package:nutrivision/features/food_analysis/domain/entities/recognized_meal.dart';
import 'package:nutrivision/features/food_analysis/domain/entities/analyzed_meal_item.dart';
import 'package:nutrivision/features/food_analysis/domain/repositories/meal_recognition_repository.dart';
import 'package:nutrivision/features/food_analysis/domain/services/meal_nutrition_matching_service.dart';

import 'meal_analysis_state.dart';

class MealAnalysisCubit extends Cubit<MealAnalysisState> {
  final MealRecognitionRepository recognitionRepository;

  final MealNutritionMatchingService matchingService;

  final AuthSessionService authSessionService;

  AuthSessionSnapshot? _session;

  StreamSubscription<AuthSessionSnapshot>?
  _sessionSubscription;

  int _requestRevision = 0;

  bool _closing = false;

  MealAnalysisCubit({
    required this.recognitionRepository,
    required this.matchingService,
    required this.authSessionService,
  }) : super(const MealAnalysisState()) {
    _initializeSession();
  }

  // ==========================================================
  // Authentication session protection.
  // ==========================================================

  void _initializeSession() {
    try {
      final session = authSessionService.capture();

      authSessionService.ensureCurrent(session);

      _session = session;

      _sessionSubscription =
          authSessionService.changes.listen(
                (_) {
              if (!hasCurrentSession) {
                _invalidateSession(
                  MealAnalysisError.sessionChanged,
                );
              }
            },
            onError: (Object error, StackTrace stackTrace) {
              _invalidateSession(
                MealAnalysisError.sessionChanged,
              );
            },
            onDone: () {
              _invalidateSession(
                MealAnalysisError.sessionChanged,
              );
            },
          );

      _ensureSession();
    } on AuthSessionRequiredException {
      _invalidateSession(
        MealAnalysisError.authenticationRequired,
      );
    } catch (_) {
      _invalidateSession(
        MealAnalysisError.sessionChanged,
      );
    }
  }

  bool get hasCurrentSession {
    final session = _session;

    if (_closing ||
        isClosed ||
        state.isSessionInvalid ||
        session == null ||
        !session.isAuthenticated) {
      return false;
    }

    try {
      return authSessionService.isCurrent(session);
    } catch (_) {
      return false;
    }
  }

  AuthSessionSnapshot? get activeSession =>
      hasCurrentSession ? _session : null;

  void _invalidateSession(
      MealAnalysisError error,
      ) {
    if (_closing ||
        isClosed ||
        state.isSessionInvalid) {
      return;
    }

    _requestRevision++;

    _session = null;

    emit(
      MealAnalysisState(
        status: MealAnalysisStatus.sessionInvalid,
        error: error,
      ),
    );
  }

  bool _ensureSession() {
    if (_closing || isClosed) {
      return false;
    }

    if (!hasCurrentSession) {
      _invalidateSession(
        MealAnalysisError.sessionChanged,
      );

      return false;
    }

    return true;
  }

  bool _acceptResult(int revision) {
    if (_closing ||
        isClosed ||
        revision != _requestRevision) {
      return false;
    }

    return _ensureSession();
  }

  // ==========================================================
  // Analyze meal description or photograph.
  // ==========================================================

  Future<void> analyze({
    String? description,
    Uint8List? imageBytes,
    String languageCode = 'en',
  }) async {
    if (!_ensureSession() || state.isBusy) {
      return;
    }

    final text = description?.trim() ?? '';

    if ((text.isEmpty && imageBytes == null) ||
        text.length > 1000 ||
        (imageBytes != null &&
            (imageBytes.isEmpty ||
                imageBytes.lengthInBytes >
                    5 * 1024 * 1024))) {
      emit(
        const MealAnalysisState(
          status: MealAnalysisStatus.failure,
          error: MealAnalysisError.invalidInput,
        ),
      );

      return;
    }

    final session = _session!;

    final revision = ++_requestRevision;

    emit(
      const MealAnalysisState(
        status: MealAnalysisStatus.recognizing,
      ),
    );

    RecognizedMeal recognized;

    try {
      recognized =
      await recognitionRepository.recognize(
        session: session,
        description: text,
        imageBytes: imageBytes,
        languageCode: languageCode,
      );
    } catch (_) {
      if (!_acceptResult(revision)) {
        return;
      }

      emit(
        const MealAnalysisState(
          status: MealAnalysisStatus.failure,
          error: MealAnalysisError.recognitionFailed,
        ),
      );

      return;
    }

    if (!_acceptResult(revision)) {
      return;
    }

    if (recognized.status ==
        MealRecognitionStatus.noFood) {
      emit(
        const MealAnalysisState(
          status: MealAnalysisStatus.failure,
          error: MealAnalysisError.noFood,
        ),
      );

      return;
    }

    if (recognized.status ==
        MealRecognitionStatus.unclear ||
        !recognized.hasFoods) {
      emit(
        const MealAnalysisState(
          status: MealAnalysisStatus.failure,
          error: MealAnalysisError.unclearImage,
        ),
      );

      return;
    }

    // ========================================================
    // Search USDA for recognized food components.
    // ========================================================

    emit(
      const MealAnalysisState(
        status: MealAnalysisStatus.matching,
      ),
    );

    try {
      final matches = await matchingService.matchMeal(
        meal: recognized,
        session: session,
      );

      if (!_acceptResult(revision)) {
        return;
      }

      if (matches.length != recognized.foods.length) {
        throw const FormatException(
          'Incomplete meal matching result.',
        );
      }

      final entries = matches
          .map(MealAnalysisEntry.fromMatch)
          .toList(growable: false);

      emit(
        MealAnalysisState(
          status: MealAnalysisStatus.review,
          entries:
          List<MealAnalysisEntry>.unmodifiable(
            entries,
          ),
        ),
      );
    } catch (_) {
      if (!_acceptResult(revision)) {
        return;
      }

      emit(
        const MealAnalysisState(
          status: MealAnalysisStatus.failure,
          error: MealAnalysisError.matchingFailed,
        ),
      );
    }
  }

  // ==========================================================
  // Entry editing helpers.
  // ==========================================================

  bool _canEdit(int index) {
    return _ensureSession() &&
        state.isReview &&
        !state.isBusy &&
        index >= 0 &&
        index < state.entries.length;
  }

  void _replaceEntry(
      int index,
      MealAnalysisEntry entry,
      ) {
    final entries =
    List<MealAnalysisEntry>.of(state.entries);

    entries[index] = entry;

    emit(
      MealAnalysisState(
        status: MealAnalysisStatus.review,
        entries:
        List<MealAnalysisEntry>.unmodifiable(
          entries,
        ),
      ),
    );
  }

  // ==========================================================
  // Select an exact USDA candidate.
  // ==========================================================

  void selectCandidate({
    required int index,
    required String foodId,
  }) {
    if (!_canEdit(index)) {
      return;
    }

    final entry = state.entries[index];

    if (entry.excluded) {
      return;
    }

    final candidates = entry.match.candidates;

    for (final food in candidates) {
      if (food.id != foodId) {
        continue;
      }

      _replaceEntry(
        index,
        MealAnalysisEntry(
          match: entry.match,
          selectedFood: food,
          grams: entry.grams,
        ),
      );

      return;
    }
  }

  // ==========================================================
  // Update the actual consumed portion.
  // ==========================================================

  void updateGrams({
    required int index,
    required double? grams,
  }) {
    if (!_canEdit(index)) {
      return;
    }

    final entry = state.entries[index];

    if (entry.excluded) {
      return;
    }

    final validGrams = grams != null &&
        grams.isFinite &&
        grams > 0 &&
        grams <= 5000
        ? grams
        : null;

    _replaceEntry(
      index,
      MealAnalysisEntry(
        match: entry.match,
        selectedFood: entry.selectedFood,
        grams: validGrams,
      ),
    );
  }

  // ==========================================================
  // Explicitly exclude or restore a recognized item.
  // ==========================================================

  void setExcluded({
    required int index,
    required bool excluded,
  }) {
    if (!_canEdit(index)) {
      return;
    }

    final entry = state.entries[index];

    _replaceEntry(
      index,
      MealAnalysisEntry(
        match: entry.match,
        selectedFood: entry.selectedFood,
        grams: entry.grams,
        excluded: excluded,
      ),
    );
  }

  // ==========================================================
  // Retry matching with the original or edited query.
  // ==========================================================

  Future<void> retryMatch({
    required int index,
    String? query,
  }) async {
    if (!_canEdit(index)) {
      return;
    }

    final entry = state.entries[index];

    if (entry.excluded) {
      return;
    }

    final searchQuery =
    (query ?? entry.match.recognizedFood.searchQuery)
        .trim();

    if (searchQuery.isEmpty ||
        searchQuery.length > 160) {
      return;
    }

    final session = _session!;

    final revision = ++_requestRevision;

    emit(
      MealAnalysisState(
        status: MealAnalysisStatus.review,
        entries: state.entries,
        matchingIndex: index,
      ),
    );

    try {
      final match = await matchingService.matchFood(
        food: entry.match.recognizedFood,
        session: session,
        customQuery: searchQuery,
      );

      if (!_acceptResult(revision)) {
        return;
      }

      // A new search requires a new explicit selection.

      _replaceEntry(
        index,
        MealAnalysisEntry(
          match: match,
          grams: entry.grams,
        ),
      );
    } catch (_) {
      if (!_acceptResult(revision)) {
        return;
      }

      emit(
        MealAnalysisState(
          status: MealAnalysisStatus.review,
          entries: state.entries,
          error: MealAnalysisError.matchingFailed,
        ),
      );
    }
  }

  // ==========================================================
  // Return reviewed food items without persisting them.
  // ==========================================================

  List<AnalyzedMealItem> getConfirmedItems() {
    if (!_ensureSession() ||
        !state.canConfirm) {
      throw StateError(
        'Meal analysis is not ready for confirmation.',
      );
    }

    return state.selectedItems;
  }

  // ==========================================================
  // Start another meal analysis.
  // ==========================================================

  void reset() {
    if (!_ensureSession() || state.isBusy) {
      return;
    }

    _requestRevision++;

    emit(const MealAnalysisState());
  }

  // ==========================================================
  // Lifecycle cleanup.
  // ==========================================================

  @override
  Future<void> close() async {
    if (_closing || isClosed) {
      return;
    }

    _closing = true;

    _requestRevision++;

    _session = null;

    try {
      await _sessionSubscription?.cancel();
    } finally {
      _sessionSubscription = null;

      await super.close();
    }
  }
}
