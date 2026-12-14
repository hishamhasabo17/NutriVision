import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/services/auth_session_service.dart';
import 'package:nutrivision/features/food_analysis/data/datasources/fatsecret_remote_datasource.dart';

/// Live search preview, deliberately not a meal logging or caching surface.
class FatSecretExplorerScreen extends StatefulWidget {
  const FatSecretExplorerScreen({super.key, this.initialQuery = ''});

  final String initialQuery;

  @override
  State<FatSecretExplorerScreen> createState() => _FatSecretExplorerScreenState();
}

class _FatSecretExplorerScreenState extends State<FatSecretExplorerScreen>
    with WidgetsBindingObserver {
  final _query = TextEditingController();
  final _sessions = sl<AuthSessionService>();
  late final FatSecretRemoteDataSource _source;
  StreamSubscription<AuthSessionSnapshot>? _subscription;
  CancelToken? _cancel;
  CancelToken? _detailsCancel;
  int _detailsRequestId = 0;
  String? _selectedId;
  FatSecretFood? _details;
  String? _detailsError;
  bool _detailsLoading = false;
  AuthSessionSnapshot? _session;
  Timer? _expiry;
  DateTime? _expiresAt;
  List<FatSecretFood> _foods = const [];
  String? _error;
  bool _loading = false;
  bool _searched = false;
  int _requestId = 0;

  bool get _arabic => Localizations.localeOf(context).languageCode == 'ar';
  String _tr(String en, String ar) => _arabic ? ar : en;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _source = FatSecretRemoteDataSource(
      auth: sl<FirebaseAuth>(),
      sessions: _sessions,
    );
    try {
      _session = _sessions.capture();
      _subscription = _sessions.changes.listen((_) {
        if (mounted && !_sessionCurrent) _clear(sessionInvalid: true);
      }, onError: (Object _) {
        if (mounted) _clear(sessionInvalid: true);
      }, onDone: () {
        if (mounted) _clear(sessionInvalid: true);
      });
    } catch (_) {
      _error = 'sign_in';
    }
    final initial = widget.initialQuery.trim();
    if (initial.isNotEmpty && initial.length <= 100) {
      _query.text = initial;
      if (initial.length >= 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _sessionCurrent && _query.text == initial &&
              !_loading && !_searched) {
            unawaited(_search());
          }
        });
      }
    }
  }

  bool get _sessionCurrent {
    final session = _session;
    if (session == null) return false;
    try {
      return _sessions.isCurrent(session);
    } catch (_) {
      return false;
    }
  }

  void _resetDetails() {
    _detailsRequestId++;
    _detailsCancel?.cancel();
    _detailsCancel = null;
    _selectedId = null;
    _details = null;
    _detailsError = null;
    _detailsLoading = false;
  }

  Future<void> _openDetails(FatSecretFood food) async {
    if (!_sessionCurrent || _expiresAt == null ||
        !DateTime.now().isBefore(_expiresAt!)) {
      return;
    }
    final wasSelected = _selectedId == food.id;
    setState(_resetDetails);
    if (wasSelected) return;
    final requestId = _detailsRequestId;
    final cancel = CancelToken();
    _detailsCancel = cancel;
    setState(() {
      _selectedId = food.id;
      _detailsLoading = true;
    });
    try {
      final details = await _source.getFoodDetails(
        foodId: food.id, cancelToken: cancel,
      );
      if (!mounted || requestId != _detailsRequestId || !_sessionCurrent) return;
      if (_expiresAt == null || !DateTime.now().isBefore(_expiresAt!)) {
        _clear();
        return;
      }
      setState(() => _details = details);
    } on FatSecretRequestException catch (error) {
      if (!mounted || requestId != _detailsRequestId || !_sessionCurrent) return;
      if (error.code != 'cancelled') setState(() => _detailsError = error.code);
    } finally {
      if (mounted && requestId == _detailsRequestId && _sessionCurrent) {
        setState(() => _detailsLoading = false);
      }
    }
  }

  void _clear({bool sessionInvalid = false}) {
    _requestId++;
    _cancel?.cancel();
    _expiry?.cancel();
    _expiresAt = null;
    if (sessionInvalid) _session = null;
    if (!mounted) return;
    setState(() {
      _resetDetails();
      _foods = const [];
      _loading = false;
      _searched = false;
      _error = sessionInvalid ? 'sign_in' : null;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!_sessionCurrent) {
        _clear(sessionInvalid: true);
      } else if (_expiresAt != null &&
          !DateTime.now().isBefore(_expiresAt!)) {
        _clear();
      }
    }
  }

  Future<void> _search() async {
    final query = _query.text.trim();
    if (query.isEmpty || !_sessionCurrent) return;
    final requestId = ++_requestId;
    _cancel?.cancel();
    _expiry?.cancel();
    _expiresAt = null;
    final cancel = CancelToken();
    _cancel = cancel;
    setState(() {
      _resetDetails();
      _foods = const [];
      _error = null;
      _loading = true;
      _searched = true;
    });
    try {
      final foods = await _source.search(query: query, cancelToken: cancel);
      if (!mounted || requestId != _requestId || !_sessionCurrent) return;
      setState(() => _foods = foods);
      // Keep only short-lived in-memory results; never write provider data.
      _expiresAt = DateTime.now().add(const Duration(minutes: 15));
      _expiry = Timer(const Duration(minutes: 15), _clear);
    } on FatSecretRequestException catch (e) {
      if (!mounted || requestId != _requestId || !_sessionCurrent) return;
      if (e.code != 'cancelled') setState(() => _error = e.code);
    } finally {
      if (mounted && requestId == _requestId && _sessionCurrent) {
        setState(() => _loading = false);
      }
    }
  }

  String _errorMessage(String code) => switch (code) {
    'sign_in' => _tr('Sign in and reopen this screen.', 'سجل الدخول وافتح الشاشة مرة أخرى.'),
    'access_denied' => _tr('This account is not authorized for the preview.', 'هذا الحساب غير مصرح له باستخدام المعاينة.'),
    'rate_limit' => _tr('Request limit reached. Try again later.', 'تم بلوغ حد الطلبات. حاول لاحقًا.'),
    'invalid_response' => _tr('The provider returned an unexpected response.', 'أعاد المصدر استجابة غير متوقعة.'),
    'invalid_query' => _tr('Enter 2–100 characters.', 'أدخل من حرفين إلى 100 حرف.'),
    _ => _tr('Search is temporarily unavailable. Try again.', 'البحث غير متاح مؤقتًا. حاول مرة أخرى.'),
  };

  Future<void> _openLink(String url) async {
    bool opened = false;
    try {
      opened = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      // Show a safe, localized message instead of a raw platform exception.
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_tr('Unable to open link.', 'تعذر فتح الرابط.')),
      ));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _requestId++;
    _resetDetails();
    _cancel?.cancel();
    _expiry?.cancel();
    unawaited(_subscription?.cancel());
    _source.dispose();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(_tr('FatSecret food explorer', 'استكشاف أطعمة FatSecret'))),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _query,
                maxLength: 100,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                decoration: InputDecoration(
                  labelText: _tr('Search in English', 'ابحث باللغة الإنجليزية'),
                  hintText: 'Chicken, banana, rice...',
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: IconButton(
                    tooltip: _tr('Search', 'بحث'),
                    onPressed: _search,
                    icon: const Icon(Icons.arrow_forward_rounded),
                  ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ),
            TextButton(
              onPressed: () => _openLink('https://platform.fatsecret.com'),
              child: const Text('Powered by fatsecret Platform API'),
            ),
            TextButton(
              onPressed: () => _openLink('https://platform.fatsecret.com/terms'),
              child: Text(_tr('Provider terms of use', 'شروط استخدام المصدر')),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                _tr('US dataset · Live reference only. Go back to the main search to log food from existing sources.',
                    'بيانات أمريكية · عرض مباشر فقط. ارجع للبحث الأساسي لتسجيل الطعام من المصادر الحالية.'),
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            if (_loading) const LinearProgressIndicator(),
            Expanded(
              child: _error != null
                  ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_errorMessage(_error!), textAlign: TextAlign.center)))
                  : _foods.isEmpty
                      ? Center(child: Text(_loading ? _tr('Searching...', 'جاري البحث...') : _searched ? _tr('No foods found.', 'لا توجد نتائج.') : _tr('Search for a food to get started.', 'ابحث عن طعام للبدء.')))
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: _foods.length,
                          itemBuilder: (context, index) {
                            final food = _foods[index];
                            final selected = _selectedId == food.id;
                            return Column(
                              key: ValueKey(food.id),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _FoodCard(food: food, arabic: _arabic),
                                TextButton.icon(
                                  onPressed: () => _openDetails(food),
                                  icon: Icon(selected ? Icons.expand_less : Icons.expand_more),
                                  label: Text(selected
                                    ? _tr('Hide details', 'إخفاء التفاصيل')
                                    : _tr('View details', 'عرض التفاصيل')),
                                ),
                                if (selected) ...[
                                  if (_detailsLoading) const LinearProgressIndicator(),
                                  if (_detailsError != null)
                                    Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: Text(_errorMessage(_detailsError!)),
                                    ),
                                  if (_details != null) ...[
                                    Text(_tr('Live food details', 'تفاصيل الطعام المباشرة'),
                                      style: theme.textTheme.titleSmall),
                                    _FoodCard(food: _details!, arabic: _arabic),
                                  ],
                                ],
                                const SizedBox(height: 8),
                              ],
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FoodCard extends StatelessWidget {
  const _FoodCard({required this.food, required this.arabic});
  final FatSecretFood food;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final n = food.nutrition;
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            _LiveFoodImage(url: food.imageUrl),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(food.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                  if (food.brand != null) Text(food.brand!, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 6),
                  if (n != null) ...[
                    Text('${n.calories.toStringAsFixed(0)} kcal / 100 g', textDirection: TextDirection.ltr),
                    Text('P ${n.protein.toStringAsFixed(1)} g · C ${n.carbs.toStringAsFixed(1)} g · F ${n.fat.toStringAsFixed(1)} g', textDirection: TextDirection.ltr, style: theme.textTheme.bodySmall),
                  ] else
                    Text(arabic ? 'القيم لكل 100 جم غير متاحة' : 'Nutrition per 100 g unavailable', style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Use Flutter's temporary in-memory image provider, not the disk cache.
class _LiveFoodImage extends StatefulWidget {
  const _LiveFoodImage({required this.url});
  final String? url;

  @override
  State<_LiveFoodImage> createState() => _LiveFoodImageState();
}

class _LiveFoodImageState extends State<_LiveFoodImage> {
  NetworkImage? _image;

  @override
  void initState() {
    super.initState();
    _setImage();
  }

  void _setImage() {
    final url = widget.url;
    _image = url == null ? null : NetworkImage(url);
  }

  @override
  void didUpdateWidget(covariant _LiveFoodImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      unawaited(_image?.evict());
      _setImage();
    }
  }

  @override
  void dispose() {
    unawaited(_image?.evict());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Center(child: Icon(Icons.restaurant_rounded, color: Theme.of(context).colorScheme.primary));
    final image = _image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 64,
        height: 64,
        child: ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: image == null ? fallback : Image(
            image: image,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
          ),
        ),
      ),
    );
  }
}
