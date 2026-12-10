import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'NutriVision'**
  String get appName;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @search.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get search;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progress;

  /// No description provided for @nutriAI.
  ///
  /// In en, this message translates to:
  /// **'NutriAI'**
  String get nutriAI;

  /// No description provided for @favorites.
  ///
  /// In en, this message translates to:
  /// **'Favorites'**
  String get favorites;

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change Password'**
  String get changePassword;

  /// No description provided for @preferences.
  ///
  /// In en, this message translates to:
  /// **'Preferences'**
  String get preferences;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @units.
  ///
  /// In en, this message translates to:
  /// **'Units'**
  String get units;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @darkMode.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get darkMode;

  /// No description provided for @useDeviceSetting.
  ///
  /// In en, this message translates to:
  /// **'Use device setting'**
  String get useDeviceSetting;

  /// No description provided for @on.
  ///
  /// In en, this message translates to:
  /// **'On'**
  String get on;

  /// No description provided for @off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get off;

  /// No description provided for @system.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get system;

  /// No description provided for @privacyAndSecurity.
  ///
  /// In en, this message translates to:
  /// **'Privacy & Security'**
  String get privacyAndSecurity;

  /// No description provided for @privacyPolicy.
  ///
  /// In en, this message translates to:
  /// **'Privacy Policy'**
  String get privacyPolicy;

  /// No description provided for @security.
  ///
  /// In en, this message translates to:
  /// **'Security'**
  String get security;

  /// No description provided for @support.
  ///
  /// In en, this message translates to:
  /// **'Support'**
  String get support;

  /// No description provided for @helpCenter.
  ///
  /// In en, this message translates to:
  /// **'Help Center'**
  String get helpCenter;

  /// No description provided for @aboutNutriVision.
  ///
  /// In en, this message translates to:
  /// **'About NutriVision'**
  String get aboutNutriVision;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'{feature} is coming soon.'**
  String comingSoon(String feature);

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @arabic.
  ///
  /// In en, this message translates to:
  /// **'العربية'**
  String get arabic;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @continueLabel.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueLabel;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @skip.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skip;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading...'**
  String get loading;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Try Again'**
  String get retry;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get error;

  /// No description provided for @noInternetConnection.
  ///
  /// In en, this message translates to:
  /// **'No internet connection'**
  String get noInternetConnection;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Log In'**
  String get login;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get register;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Log Out'**
  String get logout;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @calories.
  ///
  /// In en, this message translates to:
  /// **'Calories'**
  String get calories;

  /// No description provided for @protein.
  ///
  /// In en, this message translates to:
  /// **'Protein'**
  String get protein;

  /// No description provided for @carbs.
  ///
  /// In en, this message translates to:
  /// **'Carbs'**
  String get carbs;

  /// No description provided for @fat.
  ///
  /// In en, this message translates to:
  /// **'Fat'**
  String get fat;

  /// No description provided for @fiber.
  ///
  /// In en, this message translates to:
  /// **'Fiber'**
  String get fiber;

  /// No description provided for @sugar.
  ///
  /// In en, this message translates to:
  /// **'Sugar'**
  String get sugar;

  /// No description provided for @nutritionNotAvailable.
  ///
  /// In en, this message translates to:
  /// **'N/A'**
  String get nutritionNotAvailable;

  /// No description provided for @water.
  ///
  /// In en, this message translates to:
  /// **'Water'**
  String get water;

  /// No description provided for @breakfast.
  ///
  /// In en, this message translates to:
  /// **'Breakfast'**
  String get breakfast;

  /// No description provided for @lunch.
  ///
  /// In en, this message translates to:
  /// **'Lunch'**
  String get lunch;

  /// No description provided for @dinner.
  ///
  /// In en, this message translates to:
  /// **'Dinner'**
  String get dinner;

  /// No description provided for @snacks.
  ///
  /// In en, this message translates to:
  /// **'Snacks'**
  String get snacks;

  /// No description provided for @addMeal.
  ///
  /// In en, this message translates to:
  /// **'Add Meal'**
  String get addMeal;

  /// No description provided for @editMeal.
  ///
  /// In en, this message translates to:
  /// **'Edit Meal'**
  String get editMeal;

  /// No description provided for @deleteMeal.
  ///
  /// In en, this message translates to:
  /// **'Delete Meal'**
  String get deleteMeal;

  /// No description provided for @mealDetails.
  ///
  /// In en, this message translates to:
  /// **'Meal Details'**
  String get mealDetails;

  /// No description provided for @foodDetails.
  ///
  /// In en, this message translates to:
  /// **'Food Details'**
  String get foodDetails;

  /// No description provided for @searchFood.
  ///
  /// In en, this message translates to:
  /// **'Search Food'**
  String get searchFood;

  /// No description provided for @dailyGoals.
  ///
  /// In en, this message translates to:
  /// **'Daily Goals'**
  String get dailyGoals;

  /// No description provided for @weight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get weight;

  /// No description provided for @height.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get height;

  /// No description provided for @age.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get age;

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @weekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly'**
  String get weekly;

  /// No description provided for @monthly.
  ///
  /// In en, this message translates to:
  /// **'Monthly'**
  String get monthly;

  /// No description provided for @mealPlan.
  ///
  /// In en, this message translates to:
  /// **'Meal Plan'**
  String get mealPlan;

  /// No description provided for @recommendations.
  ///
  /// In en, this message translates to:
  /// **'Recommendations'**
  String get recommendations;

  /// No description provided for @scanBarcode.
  ///
  /// In en, this message translates to:
  /// **'Scan Barcode'**
  String get scanBarcode;

  /// No description provided for @noMeals.
  ///
  /// In en, this message translates to:
  /// **'No meals logged yet'**
  String get noMeals;

  /// No description provided for @noResults.
  ///
  /// In en, this message translates to:
  /// **'No results found'**
  String get noResults;

  /// No description provided for @onboardingNutritionTitle.
  ///
  /// In en, this message translates to:
  /// **'Understand Your Nutrition'**
  String get onboardingNutritionTitle;

  /// No description provided for @onboardingNutritionSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track calories, macros, and meals effortlessly.'**
  String get onboardingNutritionSubtitle;

  /// No description provided for @onboardingAiTitle.
  ///
  /// In en, this message translates to:
  /// **'Let AI Guide You'**
  String get onboardingAiTitle;

  /// No description provided for @onboardingAiSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Get personalized nutrition recommendations powered by AI.'**
  String get onboardingAiSubtitle;

  /// No description provided for @onboardingGoalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reach Your Goals'**
  String get onboardingGoalsTitle;

  /// No description provided for @onboardingGoalsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Track your progress and build healthier habits.'**
  String get onboardingGoalsSubtitle;

  /// No description provided for @getStarted.
  ///
  /// In en, this message translates to:
  /// **'Get Started'**
  String get getStarted;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get welcomeBack;

  /// No description provided for @signInSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to continue your journey.'**
  String get signInSubtitle;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your Email'**
  String get enterEmail;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterPassword;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get dontHaveAccount;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @continueWithGoogle.
  ///
  /// In en, this message translates to:
  /// **'Continue with Google'**
  String get continueWithGoogle;

  /// No description provided for @signUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Start your AI nutrition journey'**
  String get signUpSubtitle;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullName;

  /// No description provided for @enterName.
  ///
  /// In en, this message translates to:
  /// **'Enter your name'**
  String get enterName;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @reEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Re-enter your password'**
  String get reEnterPassword;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @forgotPasswordSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your email and we\'ll send you a link to reset your password.'**
  String get forgotPasswordSubtitle;

  /// No description provided for @sendResetLink.
  ///
  /// In en, this message translates to:
  /// **'Send Reset Link'**
  String get sendResetLink;

  /// No description provided for @backToSignIn.
  ///
  /// In en, this message translates to:
  /// **'Back to Sign In'**
  String get backToSignIn;

  /// No description provided for @bodyInformation.
  ///
  /// In en, this message translates to:
  /// **'Body Information'**
  String get bodyInformation;

  /// No description provided for @bodyInformationSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us about your body so NutriAI can personalize your plan.'**
  String get bodyInformationSubtitle;

  /// No description provided for @stepOf.
  ///
  /// In en, this message translates to:
  /// **'STEP {current} OF {total}'**
  String stepOf(int current, int total);

  /// No description provided for @centimeters.
  ///
  /// In en, this message translates to:
  /// **'cm'**
  String get centimeters;

  /// No description provided for @kilograms.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get kilograms;

  /// No description provided for @gender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get gender;

  /// No description provided for @male.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get male;

  /// No description provided for @female.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get female;

  /// No description provided for @mealHistory.
  ///
  /// In en, this message translates to:
  /// **'Meal History'**
  String get mealHistory;

  /// No description provided for @week.
  ///
  /// In en, this message translates to:
  /// **'Week'**
  String get week;

  /// No description provided for @month.
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get month;

  /// No description provided for @dailyTotal.
  ///
  /// In en, this message translates to:
  /// **'Daily Total'**
  String get dailyTotal;

  /// No description provided for @kcalUnit.
  ///
  /// In en, this message translates to:
  /// **'kcal'**
  String get kcalUnit;

  /// No description provided for @gramUnit.
  ///
  /// In en, this message translates to:
  /// **'g'**
  String get gramUnit;

  /// No description provided for @milliliterUnit.
  ///
  /// In en, this message translates to:
  /// **'ml'**
  String get milliliterUnit;

  /// No description provided for @oatmealBanana.
  ///
  /// In en, this message translates to:
  /// **'Oatmeal + Banana'**
  String get oatmealBanana;

  /// No description provided for @grilledChickenRice.
  ///
  /// In en, this message translates to:
  /// **'Grilled Chicken + Rice'**
  String get grilledChickenRice;

  /// No description provided for @tunaPotatoBowl.
  ///
  /// In en, this message translates to:
  /// **'Tuna Potato Bowl'**
  String get tunaPotatoBowl;

  /// No description provided for @calorieProgress.
  ///
  /// In en, this message translates to:
  /// **'{current} / {target} kcal'**
  String calorieProgress(String current, String target);

  /// No description provided for @calorieAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount} kcal'**
  String calorieAmount(int amount);

  /// No description provided for @proteinAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount}g protein'**
  String proteinAmount(int amount);

  /// No description provided for @yourProgress.
  ///
  /// In en, this message translates to:
  /// **'Your Progress'**
  String get yourProgress;

  /// No description provided for @threeMonths.
  ///
  /// In en, this message translates to:
  /// **'3 Months'**
  String get threeMonths;

  /// No description provided for @weightProgress.
  ///
  /// In en, this message translates to:
  /// **'Weight Progress'**
  String get weightProgress;

  /// No description provided for @averageCalories.
  ///
  /// In en, this message translates to:
  /// **'Avg {amount} kcal'**
  String averageCalories(String amount);

  /// No description provided for @averageProtein.
  ///
  /// In en, this message translates to:
  /// **'Avg {amount}g/day'**
  String averageProtein(int amount);

  /// No description provided for @activity.
  ///
  /// In en, this message translates to:
  /// **'Activity'**
  String get activity;

  /// No description provided for @literUnit.
  ///
  /// In en, this message translates to:
  /// **'L'**
  String get literUnit;

  /// No description provided for @mondayShort.
  ///
  /// In en, this message translates to:
  /// **'M'**
  String get mondayShort;

  /// No description provided for @tuesdayShort.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get tuesdayShort;

  /// No description provided for @wednesdayShort.
  ///
  /// In en, this message translates to:
  /// **'W'**
  String get wednesdayShort;

  /// No description provided for @thursdayShort.
  ///
  /// In en, this message translates to:
  /// **'T'**
  String get thursdayShort;

  /// No description provided for @fridayShort.
  ///
  /// In en, this message translates to:
  /// **'F'**
  String get fridayShort;

  /// No description provided for @saturdayShort.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get saturdayShort;

  /// No description provided for @sundayShort.
  ///
  /// In en, this message translates to:
  /// **'S'**
  String get sundayShort;

  /// No description provided for @sevenDayStreak.
  ///
  /// In en, this message translates to:
  /// **'7 Day Streak'**
  String get sevenDayStreak;

  /// No description provided for @proteinGoalHit.
  ///
  /// In en, this message translates to:
  /// **'Protein Goal Hit'**
  String get proteinGoalHit;

  /// No description provided for @healthyMealsAchievement.
  ///
  /// In en, this message translates to:
  /// **'25 Healthy Meals'**
  String get healthyMealsAchievement;

  /// No description provided for @calorieGoalAchieved.
  ///
  /// In en, this message translates to:
  /// **'Calorie Goal Achieved'**
  String get calorieGoalAchieved;

  /// No description provided for @goals.
  ///
  /// In en, this message translates to:
  /// **'Goals'**
  String get goals;

  /// No description provided for @dailyCalories.
  ///
  /// In en, this message translates to:
  /// **'Daily Calories'**
  String get dailyCalories;

  /// No description provided for @weightGoal.
  ///
  /// In en, this message translates to:
  /// **'Weight Goal'**
  String get weightGoal;

  /// No description provided for @editGoal.
  ///
  /// In en, this message translates to:
  /// **'Edit {label}'**
  String editGoal(String label);

  /// No description provided for @saveGoals.
  ///
  /// In en, this message translates to:
  /// **'Save Goals'**
  String get saveGoals;

  /// No description provided for @goalsSaved.
  ///
  /// In en, this message translates to:
  /// **'Goals saved'**
  String get goalsSaved;

  /// No description provided for @invalidGoalValue.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid positive number.'**
  String get invalidGoalValue;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @aiAssistantSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your personal AI nutrition assistant'**
  String get aiAssistantSubtitle;

  /// No description provided for @aiDemoUserMessage.
  ///
  /// In en, this message translates to:
  /// **'I want a high-protein dinner under 500 calories.'**
  String get aiDemoUserMessage;

  /// No description provided for @aiDemoAssistantMessage.
  ///
  /// In en, this message translates to:
  /// **'Absolutely! Here are three options that fit your goal.'**
  String get aiDemoAssistantMessage;

  /// No description provided for @grilledChickenBowl.
  ///
  /// In en, this message translates to:
  /// **'Grilled Chicken Bowl'**
  String get grilledChickenBowl;

  /// No description provided for @turkeyRiceBowl.
  ///
  /// In en, this message translates to:
  /// **'Turkey Rice Bowl'**
  String get turkeyRiceBowl;

  /// No description provided for @aiPromptToday.
  ///
  /// In en, this message translates to:
  /// **'What should I eat today?'**
  String get aiPromptToday;

  /// No description provided for @aiPromptHighProtein.
  ///
  /// In en, this message translates to:
  /// **'High-protein meal'**
  String get aiPromptHighProtein;

  /// No description provided for @viewRecipe.
  ///
  /// In en, this message translates to:
  /// **'View Recipe'**
  String get viewRecipe;

  /// No description provided for @addToMealPlan.
  ///
  /// In en, this message translates to:
  /// **'Add to Meal Plan'**
  String get addToMealPlan;

  /// No description provided for @askNutriAI.
  ///
  /// In en, this message translates to:
  /// **'Ask NutriAI anything...'**
  String get askNutriAI;

  /// No description provided for @sendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send message'**
  String get sendMessage;

  /// No description provided for @yourAiMealPlan.
  ///
  /// In en, this message translates to:
  /// **'Your AI Meal Plan'**
  String get yourAiMealPlan;

  /// No description provided for @personalizedForGoal.
  ///
  /// In en, this message translates to:
  /// **'Personalized for your goal'**
  String get personalizedForGoal;

  /// No description provided for @proteinOatmeal.
  ///
  /// In en, this message translates to:
  /// **'Protein Oatmeal'**
  String get proteinOatmeal;

  /// No description provided for @greekYogurtBerries.
  ///
  /// In en, this message translates to:
  /// **'Greek Yogurt & Berries'**
  String get greekYogurtBerries;

  /// No description provided for @snack.
  ///
  /// In en, this message translates to:
  /// **'Snack'**
  String get snack;

  /// No description provided for @regenerateWithAI.
  ///
  /// In en, this message translates to:
  /// **'Regenerate with AI'**
  String get regenerateWithAI;

  /// No description provided for @swapMeal.
  ///
  /// In en, this message translates to:
  /// **'Swap Meal'**
  String get swapMeal;

  /// No description provided for @addToPlan.
  ///
  /// In en, this message translates to:
  /// **'Add to Plan'**
  String get addToPlan;

  /// No description provided for @kcalPerDay.
  ///
  /// In en, this message translates to:
  /// **'kcal / day'**
  String get kcalPerDay;

  /// No description provided for @minutesShort.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String minutesShort(int minutes);

  /// No description provided for @aiRecommendations.
  ///
  /// In en, this message translates to:
  /// **'AI Recommendations'**
  String get aiRecommendations;

  /// No description provided for @aiRecommendationsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Personalized recommendations based on your goals'**
  String get aiRecommendationsSubtitle;

  /// No description provided for @highProtein.
  ///
  /// In en, this message translates to:
  /// **'High Protein'**
  String get highProtein;

  /// No description provided for @lowCalorie.
  ///
  /// In en, this message translates to:
  /// **'Low Calorie'**
  String get lowCalorie;

  /// No description provided for @muscleGain.
  ///
  /// In en, this message translates to:
  /// **'Muscle Gain'**
  String get muscleGain;

  /// No description provided for @lemonHerbChickenBowl.
  ///
  /// In en, this message translates to:
  /// **'Lemon Herb Chicken Bowl'**
  String get lemonHerbChickenBowl;

  /// No description provided for @generatedByNutriAI.
  ///
  /// In en, this message translates to:
  /// **'Generated by NutriAI'**
  String get generatedByNutriAI;

  /// No description provided for @swap.
  ///
  /// In en, this message translates to:
  /// **'Swap'**
  String get swap;

  /// No description provided for @aiThinking.
  ///
  /// In en, this message translates to:
  /// **'NutriAI is thinking...'**
  String get aiThinking;

  /// No description provided for @creatingMealPlan.
  ///
  /// In en, this message translates to:
  /// **'Creating your personalized meal plan...'**
  String get creatingMealPlan;

  /// No description provided for @popularCategories.
  ///
  /// In en, this message translates to:
  /// **'Popular Categories'**
  String get popularCategories;

  /// No description provided for @noFoodsFound.
  ///
  /// In en, this message translates to:
  /// **'No foods found'**
  String get noFoodsFound;

  /// No description provided for @noFoodsFoundMessage.
  ///
  /// In en, this message translates to:
  /// **'No results matched your search or selected category.'**
  String get noFoodsFoundMessage;

  /// No description provided for @clearFilters.
  ///
  /// In en, this message translates to:
  /// **'Clear filters'**
  String get clearFilters;

  /// No description provided for @foodSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search foods, meals, brands...'**
  String get foodSearchHint;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear search'**
  String get clearSearch;

  /// No description provided for @failedToLoadFoods.
  ///
  /// In en, this message translates to:
  /// **'Failed to load foods. Please try again.'**
  String get failedToLoadFoods;

  /// No description provided for @unableToSearchFoods.
  ///
  /// In en, this message translates to:
  /// **'Unable to search foods right now.'**
  String get unableToSearchFoods;

  /// No description provided for @unableToFilterFoods.
  ///
  /// In en, this message translates to:
  /// **'Unable to filter by category.'**
  String get unableToFilterFoods;

  /// No description provided for @unableToSortFoods.
  ///
  /// In en, this message translates to:
  /// **'Unable to sort foods.'**
  String get unableToSortFoods;

  /// No description provided for @adjustServingSize.
  ///
  /// In en, this message translates to:
  /// **'Adjust Serving Size'**
  String get adjustServingSize;

  /// No description provided for @applyServing.
  ///
  /// In en, this message translates to:
  /// **'Apply Serving'**
  String get applyServing;

  /// No description provided for @servingSize.
  ///
  /// In en, this message translates to:
  /// **'Serving Size'**
  String get servingSize;

  /// No description provided for @servingAmount.
  ///
  /// In en, this message translates to:
  /// **'{amount}g serving'**
  String servingAmount(String amount);

  /// No description provided for @addToMeal.
  ///
  /// In en, this message translates to:
  /// **'Add to Meal'**
  String get addToMeal;

  /// No description provided for @addingToMeal.
  ///
  /// In en, this message translates to:
  /// **'Adding...'**
  String get addingToMeal;

  /// No description provided for @addedToMeal.
  ///
  /// In en, this message translates to:
  /// **'Added to {mealName}'**
  String addedToMeal(String mealName);

  /// No description provided for @addedToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Added to Favorites'**
  String get addedToFavorites;

  /// No description provided for @addToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Add to Favorites'**
  String get addToFavorites;

  /// No description provided for @somethingWentWrong.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong'**
  String get somethingWentWrong;

  /// No description provided for @goBack.
  ///
  /// In en, this message translates to:
  /// **'Go Back'**
  String get goBack;

  /// No description provided for @failedToLoadFoodDetails.
  ///
  /// In en, this message translates to:
  /// **'Unable to load food details. Please try again.'**
  String get failedToLoadFoodDetails;

  /// No description provided for @foodNotFound.
  ///
  /// In en, this message translates to:
  /// **'Food item could not be found.'**
  String get foodNotFound;

  /// No description provided for @failedToAddFood.
  ///
  /// In en, this message translates to:
  /// **'Failed to add food to meal.'**
  String get failedToAddFood;

  /// No description provided for @categoryChicken.
  ///
  /// In en, this message translates to:
  /// **'Chicken'**
  String get categoryChicken;

  /// No description provided for @categoryRice.
  ///
  /// In en, this message translates to:
  /// **'Rice'**
  String get categoryRice;

  /// No description provided for @categoryEggs.
  ///
  /// In en, this message translates to:
  /// **'Eggs'**
  String get categoryEggs;

  /// No description provided for @categoryTuna.
  ///
  /// In en, this message translates to:
  /// **'Tuna'**
  String get categoryTuna;

  /// No description provided for @categoryPotatoes.
  ///
  /// In en, this message translates to:
  /// **'Potatoes'**
  String get categoryPotatoes;

  /// No description provided for @categoryOats.
  ///
  /// In en, this message translates to:
  /// **'Oats'**
  String get categoryOats;

  /// No description provided for @categoryFruits.
  ///
  /// In en, this message translates to:
  /// **'Fruits'**
  String get categoryFruits;

  /// No description provided for @categoryVegetables.
  ///
  /// In en, this message translates to:
  /// **'Vegetables'**
  String get categoryVegetables;

  /// No description provided for @chickenBreast.
  ///
  /// In en, this message translates to:
  /// **'Chicken Breast'**
  String get chickenBreast;

  /// No description provided for @boiledEgg.
  ///
  /// In en, this message translates to:
  /// **'Boiled Egg'**
  String get boiledEgg;

  /// No description provided for @tunaInWater.
  ///
  /// In en, this message translates to:
  /// **'Tuna in Water'**
  String get tunaInWater;

  /// No description provided for @whiteRice.
  ///
  /// In en, this message translates to:
  /// **'White Rice'**
  String get whiteRice;

  /// No description provided for @brownRice.
  ///
  /// In en, this message translates to:
  /// **'Brown Rice'**
  String get brownRice;

  /// No description provided for @salad.
  ///
  /// In en, this message translates to:
  /// **'Salad'**
  String get salad;

  /// No description provided for @bakedSweetPotato.
  ///
  /// In en, this message translates to:
  /// **'Baked Sweet Potato'**
  String get bakedSweetPotato;

  /// No description provided for @banana.
  ///
  /// In en, this message translates to:
  /// **'Banana'**
  String get banana;

  /// No description provided for @steamedBroccoli.
  ///
  /// In en, this message translates to:
  /// **'Steamed Broccoli'**
  String get steamedBroccoli;

  /// No description provided for @preparationGrilled.
  ///
  /// In en, this message translates to:
  /// **'Grilled'**
  String get preparationGrilled;

  /// No description provided for @preparationHardBoiled.
  ///
  /// In en, this message translates to:
  /// **'Hard boiled'**
  String get preparationHardBoiled;

  /// No description provided for @preparationDrained.
  ///
  /// In en, this message translates to:
  /// **'Drained'**
  String get preparationDrained;

  /// No description provided for @preparationSteamed.
  ///
  /// In en, this message translates to:
  /// **'Steamed'**
  String get preparationSteamed;

  /// No description provided for @preparationCooked.
  ///
  /// In en, this message translates to:
  /// **'Cooked'**
  String get preparationCooked;

  /// No description provided for @preparationCookedWithMilk.
  ///
  /// In en, this message translates to:
  /// **'Cooked with milk'**
  String get preparationCookedWithMilk;

  /// No description provided for @preparationMixedGreens.
  ///
  /// In en, this message translates to:
  /// **'Fresh mixed greens'**
  String get preparationMixedGreens;

  /// No description provided for @preparationRoasted.
  ///
  /// In en, this message translates to:
  /// **'Roasted'**
  String get preparationRoasted;

  /// No description provided for @preparationFresh.
  ///
  /// In en, this message translates to:
  /// **'Fresh'**
  String get preparationFresh;

  /// No description provided for @oneLargeServing.
  ///
  /// In en, this message translates to:
  /// **'1 large'**
  String get oneLargeServing;

  /// No description provided for @bowlServing.
  ///
  /// In en, this message translates to:
  /// **'{amount}g bowl'**
  String bowlServing(String amount);

  /// No description provided for @mediumServing.
  ///
  /// In en, this message translates to:
  /// **'{amount}g medium'**
  String mediumServing(String amount);

  /// No description provided for @oneMediumServing.
  ///
  /// In en, this message translates to:
  /// **'1 medium ({amount}g)'**
  String oneMediumServing(String amount);

  /// No description provided for @favoriteFoods.
  ///
  /// In en, this message translates to:
  /// **'Foods'**
  String get favoriteFoods;

  /// No description provided for @favoriteRecipes.
  ///
  /// In en, this message translates to:
  /// **'Recipes'**
  String get favoriteRecipes;

  /// No description provided for @favoriteMeals.
  ///
  /// In en, this message translates to:
  /// **'Meals'**
  String get favoriteMeals;

  /// No description provided for @noFavoriteFoods.
  ///
  /// In en, this message translates to:
  /// **'No favorite foods yet'**
  String get noFavoriteFoods;

  /// No description provided for @noFavoriteFoodsMessage.
  ///
  /// In en, this message translates to:
  /// **'Save foods from Search Food to access them quickly here.'**
  String get noFavoriteFoodsMessage;

  /// No description provided for @noSavedRecipes.
  ///
  /// In en, this message translates to:
  /// **'No saved recipes yet'**
  String get noSavedRecipes;

  /// No description provided for @noSavedRecipesMessage.
  ///
  /// In en, this message translates to:
  /// **'Save AI recipes from Recipe Details to view them here.'**
  String get noSavedRecipesMessage;

  /// No description provided for @noFavoriteMeals.
  ///
  /// In en, this message translates to:
  /// **'No favorite meals yet'**
  String get noFavoriteMeals;

  /// No description provided for @noFavoriteMealsMessage.
  ///
  /// In en, this message translates to:
  /// **'Your favorite meals will appear here.'**
  String get noFavoriteMealsMessage;

  /// No description provided for @browseRecipe.
  ///
  /// In en, this message translates to:
  /// **'Browse Recipe'**
  String get browseRecipe;

  /// No description provided for @viewMeal.
  ///
  /// In en, this message translates to:
  /// **'View Meal'**
  String get viewMeal;

  /// No description provided for @removeFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Remove from Favorites'**
  String get removeFromFavorites;

  /// No description provided for @failedToLoadFavorites.
  ///
  /// In en, this message translates to:
  /// **'Unable to load favorites. Please try again.'**
  String get failedToLoadFavorites;

  /// No description provided for @all.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get all;

  /// No description provided for @notificationStreak.
  ///
  /// In en, this message translates to:
  /// **'You\'re on a 7-day streak!'**
  String get notificationStreak;

  /// No description provided for @notificationProteinGoal.
  ///
  /// In en, this message translates to:
  /// **'You reached your protein goal today.'**
  String get notificationProteinGoal;

  /// No description provided for @notificationNewMealPlan.
  ///
  /// In en, this message translates to:
  /// **'NutriAI created a new meal plan for you.'**
  String get notificationNewMealPlan;

  /// No description provided for @notificationDrinkWater.
  ///
  /// In en, this message translates to:
  /// **'Don\'t forget to drink water.'**
  String get notificationDrinkWater;

  /// No description provided for @notificationCalorieGoal.
  ///
  /// In en, this message translates to:
  /// **'You\'re close to reaching today\'s calorie goal.'**
  String get notificationCalorieGoal;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String minutesAgo(int minutes);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hoursAgo(int hours);

  /// No description provided for @yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get yesterday;

  /// No description provided for @mealName.
  ///
  /// In en, this message translates to:
  /// **'Meal Name'**
  String get mealName;

  /// No description provided for @time.
  ///
  /// In en, this message translates to:
  /// **'Time'**
  String get time;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @changeServing.
  ///
  /// In en, this message translates to:
  /// **'Change Serving'**
  String get changeServing;

  /// No description provided for @scaleMealPortions.
  ///
  /// In en, this message translates to:
  /// **'Scale all food portions in this meal.'**
  String get scaleMealPortions;

  /// No description provided for @applyServingMultiplier.
  ///
  /// In en, this message translates to:
  /// **'Apply Serving ({multiplier}x)'**
  String applyServingMultiplier(String multiplier);

  /// No description provided for @kcalTotal.
  ///
  /// In en, this message translates to:
  /// **'kcal total'**
  String get kcalTotal;

  /// No description provided for @foodsInMeal.
  ///
  /// In en, this message translates to:
  /// **'Foods in this meal'**
  String get foodsInMeal;

  /// No description provided for @addFood.
  ///
  /// In en, this message translates to:
  /// **'Add Food'**
  String get addFood;

  /// No description provided for @noFoodsInMeal.
  ///
  /// In en, this message translates to:
  /// **'No foods in this meal'**
  String get noFoodsInMeal;

  /// No description provided for @noFoodsInMealMessage.
  ///
  /// In en, this message translates to:
  /// **'Add foods to calculate your meal macros.'**
  String get noFoodsInMealMessage;

  /// No description provided for @failedToLoadMeal.
  ///
  /// In en, this message translates to:
  /// **'Unable to load meal details. Please try again.'**
  String get failedToLoadMeal;

  /// No description provided for @logFirstMeal.
  ///
  /// In en, this message translates to:
  /// **'Log your first meal to start tracking your nutrition.'**
  String get logFirstMeal;

  /// No description provided for @aiGenerated.
  ///
  /// In en, this message translates to:
  /// **'AI Generated'**
  String get aiGenerated;

  /// No description provided for @level.
  ///
  /// In en, this message translates to:
  /// **'Level'**
  String get level;

  /// No description provided for @ingredients.
  ///
  /// In en, this message translates to:
  /// **'Ingredients'**
  String get ingredients;

  /// No description provided for @steps.
  ///
  /// In en, this message translates to:
  /// **'Steps'**
  String get steps;

  /// No description provided for @saved.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get saved;

  /// No description provided for @saveRecipe.
  ///
  /// In en, this message translates to:
  /// **'Save Recipe'**
  String get saveRecipe;

  /// No description provided for @recipeSavedToFavorites.
  ///
  /// In en, this message translates to:
  /// **'Recipe saved to Favorites'**
  String get recipeSavedToFavorites;

  /// No description provided for @removedFromFavorites.
  ///
  /// In en, this message translates to:
  /// **'Removed from Favorites'**
  String get removedFromFavorites;

  /// No description provided for @mealAddedToPlan.
  ///
  /// In en, this message translates to:
  /// **'{mealName} added to your meal plan'**
  String mealAddedToPlan(String mealName);

  /// No description provided for @failedToLoadRecipe.
  ///
  /// In en, this message translates to:
  /// **'Unable to load recipe details. Please try again.'**
  String get failedToLoadRecipe;

  /// No description provided for @failedToAddMealToPlan.
  ///
  /// In en, this message translates to:
  /// **'Unable to add the meal to your plan.'**
  String get failedToAddMealToPlan;

  /// No description provided for @difficultyEasy.
  ///
  /// In en, this message translates to:
  /// **'Easy'**
  String get difficultyEasy;

  /// No description provided for @difficultyMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get difficultyMedium;

  /// No description provided for @difficultyHard.
  ///
  /// In en, this message translates to:
  /// **'Hard'**
  String get difficultyHard;

  /// No description provided for @removeFood.
  ///
  /// In en, this message translates to:
  /// **'Remove food'**
  String get removeFood;

  /// No description provided for @proteinOatmealBowl.
  ///
  /// In en, this message translates to:
  /// **'Protein Oatmeal Bowl'**
  String get proteinOatmealBowl;

  /// No description provided for @plannedMeal.
  ///
  /// In en, this message translates to:
  /// **'Planned Meal'**
  String get plannedMeal;

  /// No description provided for @amShort.
  ///
  /// In en, this message translates to:
  /// **'AM'**
  String get amShort;

  /// No description provided for @pmShort.
  ///
  /// In en, this message translates to:
  /// **'PM'**
  String get pmShort;

  /// No description provided for @lemonChickenDescription.
  ///
  /// In en, this message translates to:
  /// **'High-protein grilled chicken bowl tossed with zesty lemon, herbs, and steamed rice.'**
  String get lemonChickenDescription;

  /// No description provided for @tunaPotatoDescription.
  ///
  /// In en, this message translates to:
  /// **'Balanced high-protein dinner pairing flaky tuna with roasted sweet potato and greens.'**
  String get tunaPotatoDescription;

  /// No description provided for @recipeChickenIngredient1.
  ///
  /// In en, this message translates to:
  /// **'200g Chicken breast'**
  String get recipeChickenIngredient1;

  /// No description provided for @recipeChickenIngredient2.
  ///
  /// In en, this message translates to:
  /// **'150g Cooked rice'**
  String get recipeChickenIngredient2;

  /// No description provided for @recipeChickenIngredient3.
  ///
  /// In en, this message translates to:
  /// **'1 Lemon, juiced'**
  String get recipeChickenIngredient3;

  /// No description provided for @recipeChickenStep1.
  ///
  /// In en, this message translates to:
  /// **'Season chicken with lemon and herbs.'**
  String get recipeChickenStep1;

  /// No description provided for @recipeChickenStep2.
  ///
  /// In en, this message translates to:
  /// **'Grill 6 min each side.'**
  String get recipeChickenStep2;

  /// No description provided for @recipeChickenStep3.
  ///
  /// In en, this message translates to:
  /// **'Serve over rice with salad.'**
  String get recipeChickenStep3;

  /// No description provided for @recipeTunaIngredient1.
  ///
  /// In en, this message translates to:
  /// **'150g Tuna in water'**
  String get recipeTunaIngredient1;

  /// No description provided for @recipeTunaIngredient2.
  ///
  /// In en, this message translates to:
  /// **'150g Baked sweet potato'**
  String get recipeTunaIngredient2;

  /// No description provided for @recipeTunaIngredient3.
  ///
  /// In en, this message translates to:
  /// **'100g Steamed broccoli'**
  String get recipeTunaIngredient3;

  /// No description provided for @recipeTunaStep1.
  ///
  /// In en, this message translates to:
  /// **'Roast cubed sweet potato until tender.'**
  String get recipeTunaStep1;

  /// No description provided for @recipeTunaStep2.
  ///
  /// In en, this message translates to:
  /// **'Drain tuna and flake with lemon juice.'**
  String get recipeTunaStep2;

  /// No description provided for @recipeTunaStep3.
  ///
  /// In en, this message translates to:
  /// **'Assemble bowl with steamed broccoli.'**
  String get recipeTunaStep3;

  /// No description provided for @barcodeLookupTitle.
  ///
  /// In en, this message translates to:
  /// **'Find a product'**
  String get barcodeLookupTitle;

  /// No description provided for @barcodeLookupSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the barcode printed on the food package to find its nutrition information.'**
  String get barcodeLookupSubtitle;

  /// No description provided for @barcodeNumber.
  ///
  /// In en, this message translates to:
  /// **'Barcode number'**
  String get barcodeNumber;

  /// No description provided for @barcodeHint.
  ///
  /// In en, this message translates to:
  /// **'Enter product barcode'**
  String get barcodeHint;

  /// No description provided for @findProduct.
  ///
  /// In en, this message translates to:
  /// **'Find Product'**
  String get findProduct;

  /// No description provided for @lookingUpProduct.
  ///
  /// In en, this message translates to:
  /// **'Looking up product...'**
  String get lookingUpProduct;

  /// No description provided for @barcodeProductNotFound.
  ///
  /// In en, this message translates to:
  /// **'This product was not found in the database.'**
  String get barcodeProductNotFound;

  /// No description provided for @invalidProductBarcode.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid product barcode.'**
  String get invalidProductBarcode;

  /// No description provided for @unsupportedBarcodeProduct.
  ///
  /// In en, this message translates to:
  /// **'Product nutrition information is incomplete or unsupported.'**
  String get unsupportedBarcodeProduct;

  /// No description provided for @barcodeLookupFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to load product. Please try again.'**
  String get barcodeLookupFailed;

  /// No description provided for @poweredByOpenFoodFacts.
  ///
  /// In en, this message translates to:
  /// **'Powered by Open Food Facts'**
  String get poweredByOpenFoodFacts;

  /// No description provided for @openBarcodeCamera.
  ///
  /// In en, this message translates to:
  /// **'Open Camera'**
  String get openBarcodeCamera;

  /// No description provided for @barcodeScannerInstruction.
  ///
  /// In en, this message translates to:
  /// **'Position the barcode inside the frame.'**
  String get barcodeScannerInstruction;

  /// No description provided for @barcodeScannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'The barcode will be detected automatically.'**
  String get barcodeScannerSubtitle;

  /// No description provided for @enterBarcodeManually.
  ///
  /// In en, this message translates to:
  /// **'Enter Barcode Manually'**
  String get enterBarcodeManually;

  /// No description provided for @cameraUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Unable to access the camera. Please check camera permissions.'**
  String get cameraUnavailable;

  /// No description provided for @toggleFlash.
  ///
  /// In en, this message translates to:
  /// **'Toggle Flash'**
  String get toggleFlash;

  /// No description provided for @switchCamera.
  ///
  /// In en, this message translates to:
  /// **'Switch Camera'**
  String get switchCamera;

  /// No description provided for @cameraActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to perform camera action.'**
  String get cameraActionFailed;

  /// No description provided for @failedToUpdateFavorite.
  ///
  /// In en, this message translates to:
  /// **'Unable to update favorites. Please try again.'**
  String get failedToUpdateFavorite;

  /// No description provided for @failedToRemoveFavorite.
  ///
  /// In en, this message translates to:
  /// **'Unable to remove favorite. Please try again.'**
  String get failedToRemoveFavorite;

  /// No description provided for @failedToLoadFavoriteStatus.
  ///
  /// In en, this message translates to:
  /// **'Unable to load favorite status.'**
  String get failedToLoadFavoriteStatus;

  /// No description provided for @signInToSeeProfile.
  ///
  /// In en, this message translates to:
  /// **'Sign in to see your profile'**
  String get signInToSeeProfile;

  /// No description provided for @profileLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your profile.'**
  String get profileLoadError;

  /// No description provided for @profileSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save your profile.'**
  String get profileSaveError;

  /// No description provided for @name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get name;

  /// No description provided for @nameRequired.
  ///
  /// In en, this message translates to:
  /// **'Enter your name.'**
  String get nameRequired;

  /// No description provided for @nameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Name must be 80 characters or fewer.'**
  String get nameTooLong;

  /// No description provided for @dietaryPreferences.
  ///
  /// In en, this message translates to:
  /// **'Dietary preferences'**
  String get dietaryPreferences;

  /// No description provided for @profileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated'**
  String get profileUpdated;

  /// No description provided for @settingsSavedOnDevice.
  ///
  /// In en, this message translates to:
  /// **'Language and theme work offline. Account preferences sync when you sign in.'**
  String get settingsSavedOnDevice;

  /// No description provided for @noNotificationsYet.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get noNotificationsYet;

  /// No description provided for @mealReminders.
  ///
  /// In en, this message translates to:
  /// **'Meal reminders'**
  String get mealReminders;

  /// No description provided for @hydrationReminders.
  ///
  /// In en, this message translates to:
  /// **'Hydration reminders'**
  String get hydrationReminders;

  /// No description provided for @notificationsEnabled.
  ///
  /// In en, this message translates to:
  /// **'Notifications enabled'**
  String get notificationsEnabled;

  /// No description provided for @remindersNotScheduled.
  ///
  /// In en, this message translates to:
  /// **'Reminder settings are saved, but scheduled notifications are not available yet.'**
  String get remindersNotScheduled;

  /// No description provided for @persBodyInfoTitle.
  ///
  /// In en, this message translates to:
  /// **'Body Information'**
  String get persBodyInfoTitle;

  /// No description provided for @persGoalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Goals & Preferences'**
  String get persGoalsTitle;

  /// No description provided for @persStep.
  ///
  /// In en, this message translates to:
  /// **'STEP {step} OF {total}'**
  String persStep(int step, int total);

  /// No description provided for @persBodySubtitle.
  ///
  /// In en, this message translates to:
  /// **'Tell us about your body so NutriAI can personalize your plan.'**
  String get persBodySubtitle;

  /// No description provided for @persHeight.
  ///
  /// In en, this message translates to:
  /// **'Height'**
  String get persHeight;

  /// No description provided for @persWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get persWeight;

  /// No description provided for @persAge.
  ///
  /// In en, this message translates to:
  /// **'Age'**
  String get persAge;

  /// No description provided for @persTargetWeight.
  ///
  /// In en, this message translates to:
  /// **'Target weight'**
  String get persTargetWeight;

  /// No description provided for @persCm.
  ///
  /// In en, this message translates to:
  /// **'cm'**
  String get persCm;

  /// No description provided for @persKg.
  ///
  /// In en, this message translates to:
  /// **'kg'**
  String get persKg;

  /// No description provided for @persYears.
  ///
  /// In en, this message translates to:
  /// **'years'**
  String get persYears;

  /// No description provided for @persGender.
  ///
  /// In en, this message translates to:
  /// **'Gender'**
  String get persGender;

  /// No description provided for @persMale.
  ///
  /// In en, this message translates to:
  /// **'Male'**
  String get persMale;

  /// No description provided for @persFemale.
  ///
  /// In en, this message translates to:
  /// **'Female'**
  String get persFemale;

  /// No description provided for @persGenderHint.
  ///
  /// In en, this message translates to:
  /// **'Gender is used to estimate your energy needs.'**
  String get persGenderHint;

  /// No description provided for @persContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get persContinue;

  /// No description provided for @persFinish.
  ///
  /// In en, this message translates to:
  /// **'Finish & Save'**
  String get persFinish;

  /// No description provided for @persRetry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get persRetry;

  /// No description provided for @persLoadError.
  ///
  /// In en, this message translates to:
  /// **'Could not load your profile.'**
  String get persLoadError;

  /// No description provided for @persSaveError.
  ///
  /// In en, this message translates to:
  /// **'Could not save your data. Check your connection and try again.'**
  String get persSaveError;

  /// No description provided for @persHeightError.
  ///
  /// In en, this message translates to:
  /// **'Enter a height between 100 and 250 cm'**
  String get persHeightError;

  /// No description provided for @persWeightError.
  ///
  /// In en, this message translates to:
  /// **'Enter a weight between 25 and 300 kg'**
  String get persWeightError;

  /// No description provided for @persAgeError.
  ///
  /// In en, this message translates to:
  /// **'Enter an age between 10 and 100'**
  String get persAgeError;

  /// No description provided for @persTargetError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid target weight (25–300 kg)'**
  String get persTargetError;

  /// No description provided for @persChooseGender.
  ///
  /// In en, this message translates to:
  /// **'Please choose your gender'**
  String get persChooseGender;

  /// No description provided for @persChooseGoal.
  ///
  /// In en, this message translates to:
  /// **'Please choose your goal'**
  String get persChooseGoal;

  /// No description provided for @persChooseActivity.
  ///
  /// In en, this message translates to:
  /// **'Please choose your activity level'**
  String get persChooseActivity;

  /// No description provided for @persGoalTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s your goal?'**
  String get persGoalTitle;

  /// No description provided for @persGoal.
  ///
  /// In en, this message translates to:
  /// **'Goal'**
  String get persGoal;

  /// No description provided for @persGoalLose.
  ///
  /// In en, this message translates to:
  /// **'Lose weight'**
  String get persGoalLose;

  /// No description provided for @persGoalMaintain.
  ///
  /// In en, this message translates to:
  /// **'Maintain weight'**
  String get persGoalMaintain;

  /// No description provided for @persGoalGain.
  ///
  /// In en, this message translates to:
  /// **'Gain weight'**
  String get persGoalGain;

  /// No description provided for @persActivityTitle.
  ///
  /// In en, this message translates to:
  /// **'Activity level'**
  String get persActivityTitle;

  /// No description provided for @persActivitySedentary.
  ///
  /// In en, this message translates to:
  /// **'Sedentary'**
  String get persActivitySedentary;

  /// No description provided for @persActivitySedentaryHint.
  ///
  /// In en, this message translates to:
  /// **'Little or no exercise'**
  String get persActivitySedentaryHint;

  /// No description provided for @persActivityLight.
  ///
  /// In en, this message translates to:
  /// **'Lightly active'**
  String get persActivityLight;

  /// No description provided for @persActivityLightHint.
  ///
  /// In en, this message translates to:
  /// **'1–3 workouts a week'**
  String get persActivityLightHint;

  /// No description provided for @persActivityModerate.
  ///
  /// In en, this message translates to:
  /// **'Moderately active'**
  String get persActivityModerate;

  /// No description provided for @persActivityModerateHint.
  ///
  /// In en, this message translates to:
  /// **'3–5 workouts a week'**
  String get persActivityModerateHint;

  /// No description provided for @persActivityHigh.
  ///
  /// In en, this message translates to:
  /// **'Very active'**
  String get persActivityHigh;

  /// No description provided for @persActivityHighHint.
  ///
  /// In en, this message translates to:
  /// **'6–7 workouts a week'**
  String get persActivityHighHint;

  /// No description provided for @persActivityVeryHigh.
  ///
  /// In en, this message translates to:
  /// **'Extra active'**
  String get persActivityVeryHigh;

  /// No description provided for @persActivityVeryHighHint.
  ///
  /// In en, this message translates to:
  /// **'Hard training or a physical job'**
  String get persActivityVeryHighHint;

  /// No description provided for @persDietTitle.
  ///
  /// In en, this message translates to:
  /// **'Diet type'**
  String get persDietTitle;

  /// No description provided for @persDietNone.
  ///
  /// In en, this message translates to:
  /// **'No specific diet'**
  String get persDietNone;

  /// No description provided for @persDietVegetarian.
  ///
  /// In en, this message translates to:
  /// **'Vegetarian'**
  String get persDietVegetarian;

  /// No description provided for @persDietVegan.
  ///
  /// In en, this message translates to:
  /// **'Vegan'**
  String get persDietVegan;

  /// No description provided for @persDietKeto.
  ///
  /// In en, this message translates to:
  /// **'Keto'**
  String get persDietKeto;

  /// No description provided for @persDietLowCarb.
  ///
  /// In en, this message translates to:
  /// **'Low carb'**
  String get persDietLowCarb;

  /// No description provided for @persDietHalal.
  ///
  /// In en, this message translates to:
  /// **'Halal'**
  String get persDietHalal;

  /// No description provided for @persAllergiesTitle.
  ///
  /// In en, this message translates to:
  /// **'Allergies'**
  String get persAllergiesTitle;

  /// No description provided for @persDislikedTitle.
  ///
  /// In en, this message translates to:
  /// **'Foods you dislike'**
  String get persDislikedTitle;

  /// No description provided for @persRestrictionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Dietary restrictions'**
  String get persRestrictionsTitle;

  /// No description provided for @persNone.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get persNone;

  /// No description provided for @persPeanuts.
  ///
  /// In en, this message translates to:
  /// **'Peanuts'**
  String get persPeanuts;

  /// No description provided for @persTreeNuts.
  ///
  /// In en, this message translates to:
  /// **'Tree nuts'**
  String get persTreeNuts;

  /// No description provided for @persMilk.
  ///
  /// In en, this message translates to:
  /// **'Milk'**
  String get persMilk;

  /// No description provided for @persEggs.
  ///
  /// In en, this message translates to:
  /// **'Eggs'**
  String get persEggs;

  /// No description provided for @persGluten.
  ///
  /// In en, this message translates to:
  /// **'Gluten'**
  String get persGluten;

  /// No description provided for @persFish.
  ///
  /// In en, this message translates to:
  /// **'Fish'**
  String get persFish;

  /// No description provided for @persShellfish.
  ///
  /// In en, this message translates to:
  /// **'Shellfish'**
  String get persShellfish;

  /// No description provided for @persMushrooms.
  ///
  /// In en, this message translates to:
  /// **'Mushrooms'**
  String get persMushrooms;

  /// No description provided for @persOnions.
  ///
  /// In en, this message translates to:
  /// **'Onions'**
  String get persOnions;

  /// No description provided for @persSeafood.
  ///
  /// In en, this message translates to:
  /// **'Seafood'**
  String get persSeafood;

  /// No description provided for @persLiver.
  ///
  /// In en, this message translates to:
  /// **'Liver'**
  String get persLiver;

  /// No description provided for @persSpicy.
  ///
  /// In en, this message translates to:
  /// **'Spicy food'**
  String get persSpicy;

  /// No description provided for @persLactoseFree.
  ///
  /// In en, this message translates to:
  /// **'Lactose-free'**
  String get persLactoseFree;

  /// No description provided for @persGlutenFree.
  ///
  /// In en, this message translates to:
  /// **'Gluten-free'**
  String get persGlutenFree;

  /// No description provided for @persLowSodium.
  ///
  /// In en, this message translates to:
  /// **'Low sodium'**
  String get persLowSodium;

  /// No description provided for @persLowSugar.
  ///
  /// In en, this message translates to:
  /// **'Low sugar'**
  String get persLowSugar;

  /// No description provided for @persReviewTitle.
  ///
  /// In en, this message translates to:
  /// **'Review your info'**
  String get persReviewTitle;

  /// No description provided for @persDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'Nutrition calculations are estimates, not medical advice.'**
  String get persDisclaimer;

  /// No description provided for @barcodeCameraPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'Camera permission denied'**
  String get barcodeCameraPermissionDenied;

  /// No description provided for @barcodeCameraPermissionInstructions.
  ///
  /// In en, this message translates to:
  /// **'Allow camera access in your device or browser settings, then try again.'**
  String get barcodeCameraPermissionInstructions;

  /// No description provided for @barcodeCameraUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Barcode scanning is not supported on this device.'**
  String get barcodeCameraUnsupported;

  /// No description provided for @barcodeCameraRetry.
  ///
  /// In en, this message translates to:
  /// **'Try camera again'**
  String get barcodeCameraRetry;

  /// No description provided for @barcodeCameraError.
  ///
  /// In en, this message translates to:
  /// **'Unable to start the camera. Please try again or enter the barcode manually.'**
  String get barcodeCameraError;

  /// No description provided for @manualFoodTitle.
  ///
  /// In en, this message translates to:
  /// **'Add Food Manually'**
  String get manualFoodTitle;

  /// No description provided for @manualFoodHeading.
  ///
  /// In en, this message translates to:
  /// **'Create your own food'**
  String get manualFoodHeading;

  /// No description provided for @manualFoodDescription.
  ///
  /// In en, this message translates to:
  /// **'Enter the nutritional information of your food.'**
  String get manualFoodDescription;

  /// No description provided for @manualFoodName.
  ///
  /// In en, this message translates to:
  /// **'Food name'**
  String get manualFoodName;

  /// No description provided for @manualFoodNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. Homemade chicken sandwich'**
  String get manualFoodNameHint;

  /// No description provided for @manualFoodServingSize.
  ///
  /// In en, this message translates to:
  /// **'Serving size'**
  String get manualFoodServingSize;

  /// No description provided for @manualFoodServingUnit.
  ///
  /// In en, this message translates to:
  /// **'Serving unit'**
  String get manualFoodServingUnit;

  /// No description provided for @manualFoodGrams.
  ///
  /// In en, this message translates to:
  /// **'Grams (g)'**
  String get manualFoodGrams;

  /// No description provided for @manualFoodMilliliters.
  ///
  /// In en, this message translates to:
  /// **'Milliliters (ml)'**
  String get manualFoodMilliliters;

  /// No description provided for @manualFoodNutrition.
  ///
  /// In en, this message translates to:
  /// **'Nutrition per serving'**
  String get manualFoodNutrition;

  /// No description provided for @manualFoodCalories.
  ///
  /// In en, this message translates to:
  /// **'Calories (kcal)'**
  String get manualFoodCalories;

  /// No description provided for @manualFoodProtein.
  ///
  /// In en, this message translates to:
  /// **'Protein (g)'**
  String get manualFoodProtein;

  /// No description provided for @manualFoodCarbs.
  ///
  /// In en, this message translates to:
  /// **'Carbohydrates (g)'**
  String get manualFoodCarbs;

  /// No description provided for @manualFoodFat.
  ///
  /// In en, this message translates to:
  /// **'Fat (g)'**
  String get manualFoodFat;

  /// No description provided for @manualFoodFiber.
  ///
  /// In en, this message translates to:
  /// **'Fiber (g) — optional'**
  String get manualFoodFiber;

  /// No description provided for @manualFoodSugar.
  ///
  /// In en, this message translates to:
  /// **'Sugar (g) — optional'**
  String get manualFoodSugar;

  /// No description provided for @manualFoodSave.
  ///
  /// In en, this message translates to:
  /// **'Save Food'**
  String get manualFoodSave;

  /// No description provided for @manualFoodSaving.
  ///
  /// In en, this message translates to:
  /// **'Saving food...'**
  String get manualFoodSaving;

  /// No description provided for @manualFoodSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Unable to save food. Please try again.'**
  String get manualFoodSaveFailed;

  /// No description provided for @manualFoodInvalidName.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid food name (1–120 characters).'**
  String get manualFoodInvalidName;

  /// No description provided for @manualFoodInvalidServing.
  ///
  /// In en, this message translates to:
  /// **'Enter a serving size between 10 and 1500, with up to two decimal places.'**
  String get manualFoodInvalidServing;

  /// No description provided for @manualFoodInvalidNutrient.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid non-negative number.'**
  String get manualFoodInvalidNutrient;

  /// No description provided for @manualFoodInvalidNutrition.
  ///
  /// In en, this message translates to:
  /// **'Please check the serving size and nutritional values.'**
  String get manualFoodInvalidNutrition;

  /// No description provided for @manualFoodSourceNote.
  ///
  /// In en, this message translates to:
  /// **'Nutritional information is provided by you.'**
  String get manualFoodSourceNote;

  /// No description provided for @manualFoodAddAction.
  ///
  /// In en, this message translates to:
  /// **'Add food manually'**
  String get manualFoodAddAction;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
