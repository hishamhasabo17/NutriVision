import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:nutrivision/core/di/injection_container.dart';
import 'package:nutrivision/core/routes/app_routes.dart';
import 'package:nutrivision/core/theme/app_theme_colors.dart';
import 'package:nutrivision/core/widgets/app_back_button.dart';
import 'package:nutrivision/core/widgets/nutri_card.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_cubit.dart';
import 'package:nutrivision/features/food_analysis/presentation/cubit/barcode_lookup_state.dart';
import 'package:nutrivision/l10n/app_localizations.dart';
import 'package:nutrivision/core/services/barcode_platform_service.dart';
import 'package:nutrivision/features/food_analysis/presentation/screens/barcode_scanner_screen.dart';

class BarcodeLookupScreen extends StatelessWidget {
  final String? targetMealId;

  const BarcodeLookupScreen({
    super.key,
    this.targetMealId,
  });

  @override
  Widget build(BuildContext context) {
    return BlocProvider<BarcodeLookupCubit>(
      create: (_) => sl<BarcodeLookupCubit>(),
      child: _BarcodeLookupView(
        targetMealId: targetMealId,
      ),
    );
  }
}

class _BarcodeLookupView extends StatefulWidget {
  final String? targetMealId;

  const _BarcodeLookupView({
    this.targetMealId,
  });

  @override
  State<_BarcodeLookupView> createState() =>
      _BarcodeLookupViewState();
}

class _BarcodeLookupViewState
    extends State<_BarcodeLookupView> {
  final TextEditingController _barcodeController =
  TextEditingController();

  @override
  void dispose() {
    _barcodeController.dispose();
    super.dispose();
  }



  void _lookupBarcode(BuildContext context) {
    if (!mounted ||
        _isScannerOpen ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final cubit = context.read<BarcodeLookupCubit>();

    if (cubit.isClosed || cubit.state.isLoading) {
      return;
    }

    FocusScope.of(context).unfocus();

    cubit.lookupBarcode(
      _barcodeController.text,
    );
  }


  bool _isScannerOpen = false;


  Future<void> _openBarcodeScanner() async {
    if (!mounted || _isScannerOpen) return;

    final cubit = context.read<BarcodeLookupCubit>();

    if (cubit.isClosed || cubit.state.isLoading) {
      return;
    }

    if (!BarcodePlatformService.isCameraSupported) {
      final l10n = AppLocalizations.of(context);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.cameraUnavailable),
        ),
      );

      return;
    }

    FocusScope.of(context).unfocus();

    _isScannerOpen = true;

    try {
      final barcode = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) => const BarcodeScannerScreen(),
        ),
      );

      if (!mounted ||
          barcode == null ||
          barcode.isEmpty ||
          cubit.isClosed) {
        return;
      }

      final normalizedBarcode =
      BarcodeLookupCubit.normalizeBarcode(barcode);

      _barcodeController.text = normalizedBarcode;

      await cubit.lookupBarcode(normalizedBarcode);
    } finally {
      _isScannerOpen = false;
    }
  }



  String? _statusMessage(
      AppLocalizations l10n,
      BarcodeLookupStatus status,
      ) {
    return switch (status) {
      BarcodeLookupStatus.invalidBarcode =>
      l10n.invalidProductBarcode,

      BarcodeLookupStatus.notFound =>
      l10n.barcodeProductNotFound,

      BarcodeLookupStatus.unsupportedProduct =>
      l10n.unsupportedBarcodeProduct,

      BarcodeLookupStatus.failure =>
      l10n.barcodeLookupFailed,

      _ => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final isCameraSupported =
        BarcodePlatformService.isCameraSupported;

    return Scaffold(
      backgroundColor: context.nutriBackground,

      body: SafeArea(
        child: BlocConsumer<
            BarcodeLookupCubit,
            BarcodeLookupState>(
          listenWhen: (previous, current) =>
          current.isSuccess &&
              !previous.isSuccess,


          listener: (context, state) {
            final food = state.food;

            if (food == null || !context.mounted) {
              return;
            }

            if (ModalRoute.of(context)?.isCurrent != true) {
              return;
            }

            Navigator.pushNamed(
              context,
              AppRoutes.foodDetails,
              arguments: FoodDetailsArgs(
                foodId: food.id,
                initialFood: food,
                targetMealId: widget.targetMealId,
              ),
            );
          },


          builder: (context, state) {
            final statusMessage = _statusMessage(
              l10n,
              state.status,
            );

            return SingleChildScrollView(
              keyboardDismissBehavior:
              ScrollViewKeyboardDismissBehavior.onDrag,

              padding: const EdgeInsets.fromLTRB(
                20, 12, 20, 24,
              ),

              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.stretch,

                children: [
                  // Header
                  Row(
                    children: [
                      const AppBackButton(),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Text(
                          l10n.scanBarcode,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            color:
                            context.nutriTextPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Barcode illustration
                  Container(
                    height: 200,
                    decoration: BoxDecoration(
                      color: context.nutriIconTint,
                      borderRadius:
                      BorderRadius.circular(24),
                    ),

                    child: Center(
                      child: Container(
                        width: 220,
                        height: 130,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: primaryColor,
                            width: 2,
                          ),
                          borderRadius:
                          BorderRadius.circular(20),
                        ),

                        child: Icon(
                          Icons.qr_code_scanner_rounded,
                          size: 100,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    l10n.barcodeLookupTitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: context.nutriTextPrimary,
                    ),
                  ),

                  const SizedBox(height: 8),

                  Text(
                    l10n.barcodeLookupSubtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color:
                      context.nutriTextSecondary,
                    ),
                  ),

                  const SizedBox(height: 24),


                  SizedBox(
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: state.isLoading || !isCameraSupported
                          ? null
                          : _openBarcodeScanner,

                      icon: Icon(
                        isCameraSupported
                            ? Icons.camera_alt_rounded
                            : Icons.no_photography_outlined,
                        size: 24,
                      ),

                      label: Text(
                        isCameraSupported
                            ? l10n.openBarcodeCamera
                            : l10n.cameraUnavailable,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),

                      style: FilledButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),

                  if (!isCameraSupported) ...[
                    const SizedBox(height: 12),

                    Text(
                      l10n.enterBarcodeManually,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: context.nutriTextSecondary,
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      const Expanded(
                        child: Divider(),
                      ),

                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        child: Text(
                          l10n.enterBarcodeManually,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: context.nutriTextSecondary,
                          ),
                        ),
                      ),

                      const Expanded(
                        child: Divider(),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),


                  // Manual barcode input
                  NutriCard(
                    padding: const EdgeInsets.all(16),

                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.stretch,

                      children: [
                        Text(
                          l10n.barcodeNumber,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color:
                            context.nutriTextPrimary,
                          ),
                        ),

                        const SizedBox(height: 12),

                        TextField(
                          controller: _barcodeController,

                          enabled: !state.isLoading,

                          keyboardType:
                          TextInputType.number,

                          textInputAction:
                          TextInputAction.search,

                          textDirection:
                          TextDirection.ltr,

                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9٠-٩۰-۹]'),
                            ),

                            TextInputFormatter.withFunction(
                                  (oldValue, newValue) {
                                final normalized =
                                BarcodeLookupCubit.normalizeBarcode(
                                  newValue.text,
                                );

                                return newValue.copyWith(
                                  text: normalized,
                                );
                              },
                            ),

                            LengthLimitingTextInputFormatter(14),
                          ],

                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color:
                            context.nutriTextPrimary,
                          ),

                          decoration: InputDecoration(
                            hintText: l10n.barcodeHint,

                            prefixIcon: Icon(
                              Icons
                                  .qr_code_scanner_rounded,
                              color: primaryColor,
                            ),

                            suffixIcon: IconButton(
                              tooltip: l10n.clearSearch,

                              onPressed: state.isLoading
                                  ? null
                                  : () {
                                _barcodeController
                                    .clear();

                                context
                                    .read<
                                    BarcodeLookupCubit>()
                                    .reset();
                              },

                              icon: const Icon(
                                Icons.close_rounded,
                              ),
                            ),

                            filled: true,

                            fillColor:
                            context.nutriBackground,

                            border: OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                              borderSide:
                              BorderSide.none,
                            ),

                            focusedBorder:
                            OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                              borderSide: BorderSide(
                                color: primaryColor,
                                width: 1.5,
                              ),
                            ),
                          ),

                          onChanged: (_) {
                            context
                                .read<BarcodeLookupCubit>()
                                .reset();
                          },

                          onSubmitted: (_) {
                            _lookupBarcode(context);
                          },
                        ),

                        const SizedBox(height: 16),

                        SizedBox(
                          height: 54,

                          child: FilledButton(
                            onPressed: state.isLoading
                                ? null
                                : () =>
                                _lookupBarcode(context),

                            style:
                            FilledButton.styleFrom(
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius.circular(
                                  14,
                                ),
                              ),
                            ),

                            child: state.isLoading
                                ? Row(
                              mainAxisAlignment:
                              MainAxisAlignment
                                  .center,

                              children: [
                                const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                  CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),

                                const SizedBox(
                                  width: 12,
                                ),

                                Flexible(
                                  child: Text(
                                    l10n
                                        .lookingUpProduct,
                                  ),
                                ),
                              ],
                            )
                                : Text(
                              l10n.findProduct,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight:
                                FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Error and empty states
                  if (statusMessage != null) ...[
                    const SizedBox(height: 16),

                    Container(
                      padding:
                      const EdgeInsets.all(16),

                      decoration: BoxDecoration(
                        color: theme
                            .colorScheme.errorContainer,

                        borderRadius:
                        BorderRadius.circular(16),
                      ),

                      child: Column(
                        children: [
                          Icon(
                            state.isNotFound
                                ? Icons.search_off_rounded
                                : Icons.info_outline_rounded,

                            size: 30,

                            color: theme.colorScheme
                                .onErrorContainer,
                          ),

                          const SizedBox(height: 8),

                          Text(
                            statusMessage,

                            textAlign: TextAlign.center,

                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme
                                  .onErrorContainer,
                            ),
                          ),

                          if (state.status ==
                              BarcodeLookupStatus
                                  .failure) ...[
                            const SizedBox(height: 8),

                            TextButton(
                              onPressed: () {
                                context
                                    .read<
                                    BarcodeLookupCubit>()
                                    .retry();
                              },

                              child: Text(l10n.retry),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),

                  // Data source attribution
                  Row(
                    mainAxisAlignment:
                    MainAxisAlignment.center,

                    children: [
                      Icon(
                        Icons.public_rounded,

                        size: 17,

                        color:
                        context.nutriTextSecondary,
                      ),

                      const SizedBox(width: 8),

                      Flexible(
                        child: Text(
                          l10n.poweredByOpenFoodFacts,

                          textAlign: TextAlign.center,

                          style: TextStyle(
                            fontSize: 12,
                            color:
                            context.nutriTextSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
