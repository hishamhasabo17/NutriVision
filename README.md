# 🥗 NutriVision — AI-Driven Dietary Health Assistant

### 💚 Making Healthier Food Choices Easier

![Flutter](https://img.shields.io/badge/Flutter-Mobile-02569B?logo=flutter&logoColor=white) ![Dart](https://img.shields.io/badge/Dart-Language-0175C2?logo=dart&logoColor=white) ![Firebase](https://img.shields.io/badge/Firebase-Cloud-FFCA28?logo=firebase&logoColor=black) ![Gemini](https://img.shields.io/badge/Gemini-AI-4285F4?logo=googlegemini&logoColor=white) ![Cloudflare](https://img.shields.io/badge/Cloudflare-Workers%20%26%20D1-F38020?logo=cloudflare&logoColor=white) ![Tests](https://img.shields.io/badge/Local%20tests-1498%20passed-16865D) ![Analysis](https://img.shields.io/badge/Local%20analysis-0%20issues-16865D)

NutriVision is an intelligent mobile application that combines AI-powered food recognition, real nutritional data, personalized meal recommendations, and daily nutrition tracking in one unified experience. Users can discover foods, scan barcodes, analyze meal images, log meals, and monitor their dietary goals without relying exclusively on manual calorie calculations.

Developed as part of the **Digital Egypt Pioneers Initiative (DEPI)**, NutriVision emphasizes modular software engineering, secure cloud integration, accessibility, and practical everyday nutrition management.

> **Project milestone:** Integrated on `main` (merge commit `ba524a7`, [PR #17](https://github.com/iamahmedzz8/NutriVision-Nutriai-/pull/17)). The test badges summarize the latest reported local test run, not a live CI status.

---

## 📚 Contents

- [Project objectives](#project-objectives)
- [Key features](#key-features)
- [Artificial intelligence](#artificial-intelligence)
- [Technology stack](#technology-stack)
- [Software architecture](#software-architecture)
- [API integration](#api-integration)
- [Data management](#data-management)
- [Security and privacy](#security-and-privacy)
- [Getting started](#getting-started)
- [Testing and quality assurance](#testing-and-quality-assurance)
- [Project planning and requirements](#project-planning-and-requirements)
- [Team and responsibilities](#team-and-responsibilities)
- [Limitations and future scope](#limitations-and-future-scope)
- [Project information](#project-information)

---

## Project objectives

- Make nutritional information easier to discover and understand.
- Reduce the effort required to log meals and calculate nutritional values.
- Combine AI-assisted recognition with food database matching.
- Support informed food choices through personalized suggestions and meal planning.
- Help users track daily calories, macronutrients, hydration, weight, and goals.
- Deliver an accessible bilingual experience with maintainable, testable software.

## Key features

| Module | Capabilities |
| --- | --- |
| Authentication & personalization | Email/password and Google sign-in, registration, password recovery, onboarding, profile and dietary preferences. |
| Home dashboard | Daily calorie and macronutrient overview, water intake, meal previews, and quick actions. |
| Smart food search | USDA-backed food discovery, featured foods, Arabic query support, pagination, relevance filtering, deduplication, and image fallbacks. |
| Food details | Nutritional values, serving-size adjustments, portion-based calculations, and meal logging. |
| Barcode scanner | Camera-based scanning and packaged product lookup through Open Food Facts. |
| Manual food entry | Create, validate, store, and reuse custom foods. |
| AI meal scanner | Analyze a photo or meal description, identify components, estimate portions, match nutrition data, review results, and log meals. |
| Meal management | Breakfast, lunch, dinner, and snacks; add/remove items, adjust quantities, calculate totals, and manage saved meals. |
| Meal image persistence | Compress and save meal images and display them in supported meal views. |
| Favorites | Save and retrieve favorite foods, meals, and recipes. |
| NutriAI assistant | AI-powered conversational nutrition assistance. |
| AI recommendations | Recipe suggestions, ingredients, preparation steps, and estimated nutrition. |
| AI meal planning | Generate plans, swap meals, regenerate suggestions, save plans, and retrieve them from My Meal Plans. |
| History & progress | Meal history, weight records, and progress visualization. |
| Goals & hydration | Editable calorie, protein, carbohydrate, fat, water, and target-weight goals; daily water logging. |
| Profile & settings | Account management, notification-related features, application preferences, Arabic/English localization, and light/dark themes. |
| FatSecret explorer | Additional live food search, images, and details through an authenticated backend. |

The application supports Arabic and English, including RTL/LTR layouts, and light and dark appearances. Developer navigation tools provide access to supported debugging and preview workflows.

## Artificial intelligence

NutriVision integrates **Google Gemini through Firebase AI Logic**. It uses an existing multimodal generative AI model rather than a proprietary model trained by the project team.

### AI capabilities

1. **Meal recognition:** identify food components from meal images or descriptions and estimate quantities.
2. **Conversational assistance:** answer nutrition-related questions through NutriAI.
3. **Recommendations:** generate personalized food and recipe suggestions.
4. **Meal planning:** generate, modify, validate, and save meal plans.

### Hybrid meal analysis pipeline

```mermaid
flowchart TD
    A[Meal photo or description] --> B[Gemini analysis]
    B --> C[Food components and estimated portions]
    C --> D[Nutritional database matching]
    D --> E[Serving-based nutrition calculation]
    E --> F[User review and confirmation]
    F --> G[Meal persistence]
    G --> H[Dashboard and meal history]
```

The recognition pipeline attempts to match identified foods with nutritional data instead of treating AI-generated nutrition as measured fact. Recognition, portions, and recommendations remain estimates and should be reviewed by the user.

## Technology stack

| Area | Technologies |
| --- | --- |
| Mobile development | Flutter, Dart, Material widgets |
| State management | BLoC / Cubit |
| Dependency injection | GetIt |
| Networking | Dio, HTTPS |
| Authentication | Firebase Authentication, Google Sign-In |
| Cloud persistence | Cloud Firestore |
| AI integration | Firebase AI Logic, Google Gemini |
| Notifications | Firebase Cloud Messaging (FCM) |
| Application protection | Firebase App Check configuration, Firestore rules, session guards |
| Serverless backend | Cloudflare Workers |
| Rate-limit persistence | Cloudflare D1 |
| Nutritional data | USDA FoodData Central, Open Food Facts, FatSecret |
| Local storage | SharedPreferences, Flutter Secure Storage |
| Testing | Flutter Test, Dart static analysis |
| Version control | Git, GitHub |

## Software architecture

NutriVision uses a **feature-based Clean Architecture approach** with shared infrastructure and dependency injection. Core features are organized around presentation, domain, and data responsibilities; some modules retain their existing directory layouts.

```mermaid
flowchart TD
    UI[Presentation: screens, widgets, Cubits and states] --> DOMAIN[Domain: entities, use cases and repository contracts]
    DATA[Data: models, repository implementations and data sources] --> DOMAIN
    UI --> DI[Shared core: dependency injection and services]
    DI --> DATA
    DATA --> REMOTE[Remote APIs and Firebase]
    DATA --> LOCAL[Local persistence]
```

- **Presentation:** user interaction, screen state, navigation, and UI rendering.
- **Domain:** application business logic, entities, repository abstractions, and use cases.
- **Data:** serialization, persistence, external API access, and repository implementations.
- **Shared core:** networking, dependency injection, routing, authentication-session handling, shared widgets, theme, localization, and utilities.

### Repository layout

```text
lib/
├── core/                  # Shared services, configuration, DI, routing and widgets
├── features/
│   ├── ai/                # NutriAI, recommendations and saved meal plans
│   ├── auth/              # Authentication
│   ├── favorites/         # Favorite items and persistence
│   ├── food_analysis/     # Search, barcode, manual entry and AI meal scanner
│   ├── goals/             # Nutrition and weight targets
│   ├── home/              # Dashboard and main navigation
│   ├── meal_history/      # Historical meals
│   ├── meal_tracking/     # Meal creation, details and persistence
│   ├── personalization/   # User preferences
│   ├── profile/           # Profile and settings
│   ├── progress/          # Progress and weight tracking
│   └── recommendations/   # Recipe details and recommendation integration
├── l10n/                  # English and Arabic localization
└── main.dart              # Application entry point

test/                      # Automated test suite
firestore.rules            # Firestore security rules source
pubspec.yaml               # Flutter dependencies and configuration
```

The tree lists selected principal directories rather than every file or feature folder.

## API integration

| Service | Role |
| --- | --- |
| [USDA FoodData Central](https://fdc.nal.usda.gov/) | Primary source for general food search and nutrition data used in meal logging. |
| [Open Food Facts](https://world.openfoodfacts.org/) | Packaged-food identification and nutritional data through barcode lookup. |
| [FatSecret Platform](https://platform.fatsecret.com/) | Additional food search, images, and details through a secure server-side integration. |
| [Firebase](https://firebase.google.com/) | Authentication, Firestore, AI integration, App Check, and messaging. |
| [Cloudflare Workers](https://workers.cloudflare.com/) & D1 | Server-side FatSecret proxy, token verification, allowlisting, and request-rate accounting. |

### High-level system architecture

```mermaid
flowchart LR
    User[User] --> App[NutriVision Flutter app]
    App --> Auth[Firebase Authentication]
    App --> DB[Cloud Firestore]
    App --> AI[Firebase AI Logic]
    AI --> Gemini[Google Gemini]
    App --> FCM[Firebase Cloud Messaging]
    App --> USDA[USDA FoodData Central]
    App --> OFF[Open Food Facts]
    App --> Local[Local storage]
    App -->|Firebase ID token| Worker[Cloudflare Worker]
    Worker --> D1[Cloudflare D1]
    Worker -->|OAuth-signed requests| FS[FatSecret API]
```

### FatSecret backend integration

The separately deployed Cloudflare Worker (reported backend version **1.2.0**) is dedicated to FatSecret integration. It does not handle all application services.

```mermaid
sequenceDiagram
    participant A as Flutter app
    participant W as Cloudflare Worker
    participant D as Cloudflare D1
    participant F as FatSecret API
    A->>W: Search or details request + Firebase ID token
    Note over W: Verify JWT and authorized account
    W->>D: Check and increment request counter
    D-->>W: Rate-limit result
    W->>F: OAuth-signed request if authorized and within limit
    F-->>W: Food data
    W-->>A: Validated response
```

The backend implements a fixed-minute rate limit of **20 requests per authorized account** and keeps provider credentials server-side. FatSecret supplies live food search, images, and details, while USDA remains the primary general-food logging source.

## Data management

Cloud Firestore supports user-specific application data, while local storage supports preferences and selected cached or manually entered data. Cloudflare D1 is dedicated to the FatSecret rate limiter.

The main logical data areas are user profiles, preferences, nutritional goals, meals and meal items, meal images, favorites, hydration, weight records, saved meal plans, and custom foods. These are conceptual data groups, not a declaration of exact Firestore paths or schemas.

Meal images are compressed before persistence. The food search layer also uses caching and image mapping where appropriate. Provider-specific data must be handled according to its applicable terms.

## Security and privacy

Implemented or configured safeguards include:

- Firebase Authentication and authentication-session checks for asynchronous operations.
- Account-scoped data handling and Firestore security rules in the repository.
- Firebase App Check configuration for supported services.
- Server-side FatSecret credential handling and OAuth signing.
- Firebase JWT verification and authorized tester allowlisting at the FatSecret proxy.
- D1-backed request rate limiting.
- Input validation, error handling, and request/session ownership checks.
- Secure local storage where appropriate and HTTPS for remote requests.

Never commit real API secrets, service-account private keys, debug App Check tokens, signing credentials, or personal user data. Client-side configuration and compile-time values are not a substitute for server-side secret storage.

These mechanisms do not constitute an independent security audit.

## Getting started

### Prerequisites

- Flutter SDK and Dart compatible with the project's `pubspec.yaml`.
- An Android development environment (Android Studio/SDK or another configured Flutter IDE).
- Git.
- An authorized Firebase project configuration and access to required services.
- A USDA API key for normal API usage; the code uses `DEMO_KEY` when no key is supplied, which has limited usage.

### Clone and install

```bash
git clone https://github.com/iamahmedzz8/NutriVision-Nutriai-.git
cd NutriVision-Nutriai-
flutter pub get
```

### Run the application

```bash
flutter run --dart-define=USDA_API_KEY=YOUR_USDA_API_KEY
```

Replace the placeholder locally with your own authorized key. Do not commit it. `--dart-define` values can be recoverable from a built application and must not be used for confidential server credentials.

Ensure Firebase Authentication, Firestore, AI Logic, App Check, and other services used by your selected flows are configured for the authorized project. Google Sign-In and App Check may require platform-specific setup.

## Testing and quality assurance

Run the analyzer and full test suite from the project root:

```bash
flutter analyze --no-pub
flutter test --no-pub
```

### Latest reported local results

| Metric | Result |
| --- | ---: |
| Automated tests passed | **1,498** |
| Automated tests failed | **0** |
| Test pass rate | **100%** |
| Static analysis issues | **0** |
| Analyzer execution time | 33.2 seconds |
| Test execution time | 74 seconds |

```text
No issues found! (ran in 33.2s)
01:14 +1498: All tests passed!
```

The final reported run was performed before the merge of the latest documentation files and PR #17 into `main`. GitHub showed no registered checks for that PR; the results above are local verification, not CI certification. A 100% pass rate does not imply 100% code coverage.

Test areas include food search and pagination, barcode handling, Arabic query translation, food image mapping, manual food entry, nutritional model validation, favorites, meal management, AI meal analysis, saved meal plans, session handling, and widget/navigation behavior.

## Project planning and requirements

The project's planning and analysis scope includes:

- Project proposal and stakeholder analysis.
- User stories and use cases.
- Functional and non-functional requirements.
- Software architecture and data modeling.
- Implementation, system integration, testing, and quality assurance.

Development followed an incremental approach, moving from foundational mobile features and mock data toward live integrations and the consolidated development version. Modularity, reusable components, clear navigation, and reliable data handling guide the implementation.

## Team and responsibilities

The following reflects the project's planned responsibility allocation and collaborative integration work; it is not an exclusive attribution of every file or commit.

| Team member | Main responsibilities |
| --- | --- |
| Ahmed | Team coordination, core architecture, food analysis, food APIs, barcode, favorites, backend/security engineering, and cross-feature integration. |
| Nour Ahmed | Authentication, onboarding, and personalization. |
| Hisham | NutriAI assistant, recommendations, and AI meal planning. |
| Mayar Saber | Home dashboard, meal tracking, and hydration. |
| Mohamed Aly Elshenawy | Meal history, progress, weight tracking, and goals. |
| Asmaa Attia | Profile, settings, notifications, and application preferences. |

Ahmed's additional engineering work includes the secure FatSecret proxy and D1 rate limiter, AI meal image recognition and nutrition matching, meal image persistence, manual food entry, session protection, cross-module integration, debugging, and testing contributions. The 1,498 passing tests represent the entire project's suite.

## Limitations and future scope

### Current limitations

- AI food identification, portion estimates, and recommendations are approximate.
- Food database completeness and accuracy vary by product and region.
- Live API and AI workflows require connectivity and service availability.

### Potential future improvements

- Broader regional food database coverage.
- More accurate portion estimation and food recognition.
- Expanded offline support and dietary analytics.
- Wearable and health-platform integrations.
- Additional personalization.

These are potential extensions, not claims of current functionality.

## Project information

| | |
| --- | --- |
| **Project** | NutriVision |
| **Full title** | AI-Driven Dietary Health Assistant |
| **Category** | Healthcare & Nutrition / Mobile Software Engineering |
| **Platform** | Flutter mobile application |
| **Program** | DEPI — Digital Egypt Pioneers Initiative |
| **Repository** | [NutriVision-Nutriai-](https://github.com/iamahmedzz8/NutriVision-Nutriai-) |
| **Development branch** | [`main`](https://github.com/iamahmedzz8/NutriVision-Nutriai-/tree/main) |

### Data attribution and health disclaimer

Nutritional information is sourced from USDA FoodData Central, Open Food Facts, and FatSecret, subject to the respective providers' terms and attribution requirements. AI-generated guidance is powered by Google Gemini. NutriVision is an educational nutrition and lifestyle assistant, not a medical device or substitute for professional medical or dietary advice.

---

### 🌱 Our vision

*Making nutritional information, healthier food choices, and everyday dietary management smarter, simpler, and more accessible.*
