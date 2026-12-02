<div align="center">

# Paymate - Flutter Digital Banking App
### A Digital Banking and Financial Management Application Built with Flutter

## 🛠️ Tech Stack
![Flutter](https://img.shields.io/badge/Flutter-Mobile_Development-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-Programming_Language-0175C2?logo=dart&logoColor=white)
![BLoC](https://img.shields.io/badge/BLoC%20%2F%20Cubit-State_Management-6750A4)
![Firebase](https://img.shields.io/badge/Firebase-Authentication_%26_Firestore-FFCA28?logo=firebase&logoColor=black)
![Supabase](https://img.shields.io/badge/Supabase-Storage_%26_Edge_Functions-3ECF8E?logo=supabase&logoColor=white)
![Dio](https://img.shields.io/badge/Dio-REST_API_Integration-2563EB)
![SharedPreferences](https://img.shields.io/badge/SharedPreferences-Local_Storage-607D8B)
![QR Payments](https://img.shields.io/badge/Payments-QR_Code-00897B)

</div>

Paymate is a Flutter digital banking application for managing virtual funds, transferring money, making QR payments, managing virtual debit cards, and tracking financial activities. It uses Firebase for authentication and data management, Supabase Edge Functions for backend operations, BLoC and Cubit for state management, and GetIt for dependency injection.

---

## 📱 Screenshots

The following screenshots show the main Paymate features, from authentication and account management to money transfers, QR payments, virtual cards, and financial analytics.

<div align="center">

<img width="1992" height="3042" alt="Paymate_GitHub_Collection_QR_Visible" src="https://github.com/user-attachments/assets/00932091-4ec9-4590-9512-779818a4e152" />

</div>

---

## 🌟 Features

### 🔐 Authentication

- Register and sign in using Firebase Authentication.
- Create a new account using email and password.
- Recover a forgotten password through email.
- Restore the authenticated session when the application is reopened.
- Change the account password.
- Log out securely from the application.

### 🏦 Banking Dashboard

- View the available account balance.
- Display account information and account number.
- Access banking features through quick actions.
- View recent financial transactions.
- Show or hide the available balance.
- Refresh account information and transaction data.

### 💰 Add Money

- Add virtual funds to the account balance.
- Enter custom top-up amounts.
- Validate minimum and maximum top-up amounts.
- Enforce a daily top-up limit of PKR 50,000.
- Process top-up requests through Supabase Edge Functions.
- Prevent duplicate balance credits using unique request identifiers.
- Display completed top-ups in transaction history.

### 👥 Beneficiary Management

- Add beneficiaries using account information.
- View saved beneficiaries.
- Validate beneficiary details.
- Prevent duplicate beneficiary records.
- Remove saved beneficiaries.
- Select beneficiaries when making money transfers.

### 💸 Money Transfer

- Transfer virtual funds between registered Paymate accounts.
- Send money using saved beneficiaries.
- Enter a recipient's account number manually.
- Review transaction details before confirmation.
- Verify the transaction PIN before processing payments.
- Validate the available account balance.
- Update sender and receiver balances atomically.
- Prevent duplicate transactions.
- Display transaction confirmation and reference information.

### 🔢 Transaction PIN

- Create a transaction PIN.
- Change an existing transaction PIN.
- Verify the PIN before processing money transfers.
- Protect transaction PINs through backend-side hashing.
- Restrict repeated incorrect PIN attempts.
- Recover a forgotten PIN through email verification.
- Reset the transaction PIN after successful verification.

### 📲 QR Payments

- Generate a personal QR payment code.
- Display the QR code for receiving money.
- Scan another user's QR code using the device camera.
- Verify recipient information through the backend.
- Enter the payment amount and confirm the transaction.
- Process QR payments using transaction PIN verification.
- View sent and received QR payments in transaction history.

### 💳 Virtual Debit Card

- Create a virtual debit card.
- Display virtual card information.
- View the card number and expiry date.
- Show or hide sensitive card details.
- Freeze and unfreeze the virtual card.
- View the current card status.
- Manage virtual card information through the application.

### 📜 Transaction History

- View completed financial transactions.
- Display sent and received transactions.
- View Add Money transactions.
- Identify normal transfers and QR payments.
- Filter transaction records.
- View detailed transaction information.
- Display transaction references, amounts, timestamps, and payment methods.
- Copy transaction reference numbers.

### 📄 PDF Transaction Receipts

- Generate PDF receipts for supported completed transfers.
- Generate receipts through Supabase Edge Functions.
- Include verified transaction information in PDF receipts.
- Store generated receipts in private Supabase Storage.
- View and download transaction receipts.
- Share PDF receipts through supported applications.

### 📊 Financial Analytics

- Analyze financial activity through interactive charts.
- View weekly, monthly, and yearly financial summaries.
- Track money added to the account.
- Track money received and money sent.
- Calculate total inflow and outflow.
- Display net financial inflow.
- Visualize transaction breakdowns.
- Display financial activity using bar and pie charts.
- Hide financial amounts and charts when balance privacy is enabled.

### 👤 Profile Management

- View account profile information.
- Update personal profile details.
- Select a profile picture from the device gallery.
- Process and upload profile images to Supabase Storage.
- Store updated profile information in Cloud Firestore.

### ⚙️ Account Settings

- View account information.
- Change the account password.
- Manage the transaction PIN.
- Recover a forgotten transaction PIN.
- Configure balance visibility preferences.
- Save preferences locally on the device.
- Apply balance privacy to financial analytics.
- Manage account logout.

### 🛡️ Backend Security

- Verify Firebase ID tokens on backend requests.
- Validate active Firebase authentication sessions.
- Restrict access to user-owned financial records.
- Process financial operations through backend Edge Functions.
- Apply server-side transaction validation.
- Use atomic Firestore operations for balance updates.
- Prevent duplicate financial requests through idempotency.
- Apply server-side API rate limiting.
- Protect transaction PINs using backend-side verification.
- Store sensitive local transaction references using secure storage.
- Restrict access to private PDF receipts.

---

## 🏗️ Architecture

Paymate uses a **feature-based folder structure with the Repository Pattern**.

Application logic, UI, models, repositories, and state management are organized by feature. Shared functionality, service configurations, dependency injection, and theme definitions are maintained inside the `core/` directory.

```text
lib/
├── app.dart
├── main.dart
├── firebase_options.dart
│
├── core/
│   ├── constants/
│   ├── di/
│   │   └── injection.dart
│   ├── firebase_setup/
│   ├── network/
│   ├── shared_preferences/
│   ├── supabase_setup/
│   ├── theme/
│   ├── utils/
│   └── widgets/
│
├── features/
│   ├── accounts/
│   ├── add_money/
│   ├── auth/
│   ├── beneficiaries/
│   ├── cards/
│   ├── dashboard/
│   ├── financial_analytics/
│   ├── navigation/
│   ├── onboarding/
│   ├── profile/
│   ├── qr_payment/
│   ├── settings/
│   ├── transaction_pin/
│   ├── transactions/
│   └── transfer/
│
└── shared/
    └── widgets/
```

Each feature contains its relevant components, including:

```text
feature/
├── bloc/ or cubit/
├── models/
├── repository/
├── screens/
└── widgets/
```

---

## 🧠 State Management

The application uses **BLoC and Cubit** (`flutter_bloc`) to separate business logic from the user interface and manage authentication, banking operations, application state, and financial data.

**Equatable** is used for state comparison.

| BLoC / Cubit | Responsibility |
|---|---|
| `AuthBloc` | Manage authentication and user sessions |
| `AccountCubit` | Load and manage account information |
| `DashboardCubit` | Manage account balance and dashboard data |
| `AddMoneyCubit` | Handle virtual fund top-up operations |
| `BeneficiaryCubit` | Manage saved beneficiaries |
| `TransferBloc` | Manage money transfer events and transaction states |
| `PinCubit` | Create, change, and manage transaction PINs |
| `PinRecoveryCubit` | Manage transaction PIN recovery and reset |
| `QrPaymentCubit` | Manage personal QR payment information |
| `TransactionCubit` | Load and filter transaction history |
| `TransactionDetailsCubit` | Manage detailed transaction information |
| `CardCubit` | Manage virtual debit cards and card status |
| `FinancialAnalyticsCubit` | Manage financial summaries and chart data |
| `ProfileCubit` | Load and update user profile information |
| `SettingsCubit` | Manage account settings and privacy preferences |
| `OnboardingCubit` | Manage onboarding state |
| `NavigationCubit` | Manage application navigation state |

---

## 💉 Dependency Injection

The application uses **GetIt** for dependency injection and centralized dependency management.

Repositories, services, BLoCs, and Cubits are registered in a central dependency injection file.

```text
lib/core/di/injection.dart
```

This approach helps separate dependencies from UI components and makes the application easier to maintain and extend.

---

## ☁️ Backend Integration

Paymate integrates Firebase and Supabase for authentication, financial data management, storage, and backend processing.

### Firebase Authentication

- Email and password authentication.
- User session management.
- Password recovery.
- Firebase ID token generation.

### Cloud Firestore

- User profile information.
- Account balances and account information.
- Beneficiary records.
- Financial transactions.
- Transaction history.
- Virtual debit card information.
- Transaction PIN records.
- Unique transaction requests.
- Daily top-up limits.

### Supabase Edge Functions

Backend functions are written in **TypeScript** and accessed through REST API requests.

- Firebase session verification.
- Secure money transfer processing.
- Add Money operations.
- Transaction PIN verification and recovery.
- Virtual card operations.
- PDF receipt generation.
- Profile image processing.
- Backend request validation and rate limiting.

### Supabase Storage

- User profile image storage.
- Private transaction receipt storage.
- Controlled access to generated PDF receipts.

### Dio

The application uses **Dio** for communication between the Flutter frontend and Supabase Edge Functions.

- REST API requests.
- Firebase authentication token handling.
- Request and response processing.
- Network error handling.
- Backend communication.

---

## 📦 Dependencies

These libraries are used in the application. See `pubspec.yaml` for the installed package versions.

| Package | Purpose |
|---|---|
| `flutter_bloc` | BLoC and Cubit state management |
| `equatable` | State and model comparison |
| `get_it` | Dependency injection |
| `firebase_core` | Firebase initialization |
| `firebase_auth` | User authentication |
| `cloud_firestore` | Financial data and account management |
| `supabase_flutter` | Supabase integration and storage |
| `dio` | REST API communication |
| `mobile_scanner` | QR code scanning |
| `qr_flutter` | QR code generation |
| `image_picker` | Profile image selection |
| `image` | Image processing |
| `intl` | Date, currency, and number formatting |
| `uuid` | Unique transaction identifiers |
| `flutter_secure_storage` | Secure local data storage |
| `pdf` | PDF document utilities |
| `printing` | PDF viewing and sharing |
| `shared_preferences` | Local application preferences |
| `fl_chart` | Financial charts and analytics |

---

## 🎨 UI Design

The application uses a custom **Gradient Aurora** design with Flutter Material Design.

- Dark navy application background.
- Purple, blue, and cyan gradients.
- Glass-style cards and containers.
- Gradient buttons and banking cards.
- Consistent typography and color styling.
- Rounded input fields and interface components.
- Financial charts with clear visual indicators.
- Balance visibility controls.
- Responsive layouts for different Android screen sizes.

---

## 🚀 Getting Started

### 1. Clone the Repository

```bash
git clone https://github.com/AliZaidiSyed/finetech-app.git
cd finetech-app
```

### 2. Install Dependencies

```bash
flutter pub get
```

### 3. Run the Application

```bash
flutter run
```

> Firebase and Supabase services must be correctly configured and active for backend-dependent features to work.

---

## 👨‍💻 Developer

**Muhammad Ali**  
Flutter Developer  
GitHub: [AliZaidiSyed](https://github.com/AliZaidiSyed)

---

<div align="center">

### Made with Flutter

**Paymate - Flutter Digital Banking App**

</div>
