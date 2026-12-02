import 'package:finetech_app/core/network/dio_client.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../shared_preferences/app_preferences.dart';

import 'package:finetech_app/core/firebase_setup/firebase_auth_service.dart';
import 'package:finetech_app/core/firebase_setup/firestore_service.dart';
import 'package:finetech_app/core/supabase_setup/supabase_storage_service.dart';

import '../supabase_setup/supabase_initializer.dart';

import '../../features/auth/bloc/auth_bloc.dart';
import '../../features/auth/repository/auth_repository.dart';

import '../../features/accounts/cubit/account_cubit.dart';
import '../../features/accounts/repository/account_repository.dart';

import '../../features/dashboard/cubit/dashboard_cubit.dart';
import '../../features/dashboard/repository/dashboard_repository.dart';

import '../../features/beneficiaries/cubit/beneficiary_cubit.dart';
import '../../features/beneficiaries/repository/beneficiary_repository.dart';

import '../../features/transfer/bloc/transfer_bloc.dart';
import '../../features/transfer/repository/transfer_repository.dart';

import '../../features/transaction_pin/cubit/pin_cubit.dart';
import '../../features/transaction_pin/repository/pin_repository.dart';

import '../../features/qr_payment/cubit/qr_payment_cubit.dart';
import '../../features/qr_payment/repository/qr_payment_repository.dart';

import '../../features/transaction_pin/cubit/pin_recovery_cubit.dart';
import '../../features/transaction_pin/repository/pin_recovery_repository.dart';

import '../../features/transactions/cubit/transaction_cubit.dart';
import '../../features/transactions/repository/transaction_repository.dart';
import '../../features/transactions/cubit/transaction_details_cubit.dart';
import '../../features/transactions/services/transaction_receipt_service.dart';

import '../../features/cards/cubit/card_cubit.dart';
import '../../features/cards/repository/card_repository.dart';

import '../../features/profile/repository/profile_repository.dart';
import '../../features/profile/cubit/profile_cubit.dart';
import '../../features/profile/services/profile_photo_service.dart';

import '../../features/add_money/repository/add_money_repository.dart';
import '../../features/add_money/cubit/add_money_cubit.dart';

import '../../features/navigation/cubit/navigation_cubit.dart';

import '../../features/settings/repository/settings_repository.dart';
import '../../features/settings/cubit/settings_cubit.dart';

import '../../features/onboarding/repository/onboarding_repository.dart';
import '../../features/onboarding/cubit/onboarding_cubit.dart';

import '../../features/financial_analytics/repository/financial_analytics_repository.dart';
import '../../features/financial_analytics/cubit/financial_analytics_cubit.dart';

final getIt = GetIt.instance;

void setupDependencies() {
  getIt.registerLazySingleton<FirebaseAuth>(() => FirebaseAuth.instance);

  getIt.registerLazySingleton<FirebaseFirestore>(
    () => FirebaseFirestore.instance,
  );

  getIt.registerLazySingleton<SupabaseClient>(() => Supabase.instance.client);

  getIt.registerLazySingleton<Dio>(() => Dio());

  getIt.registerLazySingleton<AppPreferences>(() => AppPreferences());

  getIt.registerLazySingleton<FirebaseAuthService>(
    () => FirebaseAuthService(getIt<FirebaseAuth>()),
  );

  getIt.registerLazySingleton<FirestoreService>(
    () => FirestoreService(getIt<FirebaseFirestore>()),
  );

  getIt.registerLazySingleton<SupabaseStorageService>(
    () => SupabaseStorageService(getIt<SupabaseClient>()),
  );

  getIt.registerLazySingleton<OnboardingRepository>(
    () => OnboardingRepository(),
  );

  getIt.registerFactory<OnboardingCubit>(
    () => OnboardingCubit(getIt<OnboardingRepository>()),
  );

  getIt.registerLazySingleton<AuthRepository>(
    () => AuthRepository(getIt<FirebaseAuthService>()),
  );

  getIt.registerFactory<AuthBloc>(() => AuthBloc(getIt<AuthRepository>()));

  getIt.registerLazySingleton<AccountRepository>(
    () => AccountRepository(getIt<FirebaseFirestore>(), getIt<FirebaseAuth>()),
  );

  getIt.registerFactory<AccountCubit>(
    () => AccountCubit(getIt<AccountRepository>()),
  );

  getIt.registerLazySingleton<TransactionRepository>(
    () => TransactionRepository(
      getIt<FirebaseFirestore>(),
      getIt<FirebaseAuth>(),
    ),
  );

  getIt.registerFactory<TransactionCubit>(
    () => TransactionCubit(getIt<TransactionRepository>()),
  );

  getIt.registerFactory<TransactionDetailsCubit>(
    () => TransactionDetailsCubit(getIt<TransactionRepository>()),
  );

  getIt.registerLazySingleton<TransactionReceiptService>(
    () => TransactionReceiptService(
      DioClient.withTimeouts(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 60),
      ),

      getIt<FirebaseAuth>(),

      SupabaseInitializer.supabasePublishableKey,
    ),
  );

  getIt.registerLazySingleton<PinRepository>(
    () => PinRepository(
      DioClient.withTimeouts(connectTimeout: const Duration(seconds: 20)),

      getIt<FirebaseAuth>(),

      SupabaseInitializer.supabasePublishableKey,
    ),
  );

  getIt.registerFactory<PinCubit>(() => PinCubit(getIt<PinRepository>()));

  getIt.registerLazySingleton<SettingsRepository>(
    () => SettingsRepository(
      getIt<FirebaseAuth>(),
      getIt<PinRepository>(),
      getIt<AppPreferences>(),
    ),
  );

  getIt.registerFactory<SettingsCubit>(
    () => SettingsCubit(getIt<SettingsRepository>()),
  );

  getIt.registerLazySingleton<DashboardRepository>(
    () => DashboardRepository(
      getIt<AccountRepository>(),
      getIt<TransactionRepository>(),
    ),
  );

  getIt.registerFactory<DashboardCubit>(
    () => DashboardCubit(
      getIt<DashboardRepository>(),
      getIt<SettingsRepository>(),
    ),
  );

  getIt.registerLazySingleton<BeneficiaryRepository>(
    () => BeneficiaryRepository(
      getIt<FirebaseFirestore>(),
      getIt<FirebaseAuth>(),
    ),
  );

  getIt.registerFactory<BeneficiaryCubit>(
    () => BeneficiaryCubit(getIt<BeneficiaryRepository>()),
  );

  getIt.registerLazySingleton<TransferRepository>(
    () => TransferRepository(
      getIt<Dio>(),
      getIt<FirebaseAuth>(),
      getIt<BeneficiaryRepository>(),
    ),
  );

  getIt.registerFactory<TransferBloc>(
    () => TransferBloc(getIt<TransferRepository>()),
  );

  getIt.registerLazySingleton<QrPaymentRepository>(
    () =>
        QrPaymentRepository(getIt<TransferRepository>(), getIt<FirebaseAuth>()),
  );

  getIt.registerFactory<QrPaymentCubit>(
    () => QrPaymentCubit(getIt<QrPaymentRepository>()),
  );

  getIt.registerLazySingleton<PinRecoveryRepository>(
    () => PinRecoveryRepository(
      DioClient.withTimeouts(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),

      getIt<FirebaseAuth>(),

      SupabaseInitializer.supabasePublishableKey,
    ),
  );

  getIt.registerFactory<PinRecoveryCubit>(
    () => PinRecoveryCubit(getIt<PinRecoveryRepository>()),
  );

  getIt.registerLazySingleton<CardRepository>(
    () => CardRepository(getIt<FirebaseFirestore>(), getIt<FirebaseAuth>()),
  );

  getIt.registerFactory<CardCubit>(() => CardCubit(getIt<CardRepository>()));

  getIt.registerLazySingleton<ProfilePhotoService>(
    () => ProfilePhotoService(
      DioClient.withTimeouts(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),

      getIt<FirebaseAuth>(),

      SupabaseInitializer.supabasePublishableKey,
    ),
  );

  getIt.registerLazySingleton<ProfileRepository>(
    () => ProfileRepository(
      getIt<FirebaseFirestore>(),
      getIt<FirebaseAuth>(),
      getIt<ProfilePhotoService>(),
    ),
  );

  getIt.registerFactory<ProfileCubit>(
    () => ProfileCubit(getIt<ProfileRepository>()),
  );

  getIt.registerLazySingleton<AddMoneyRepository>(
    () => AddMoneyRepository(
      getIt<AccountRepository>(),
      getIt<FirebaseAuth>(),
      DioClient.withTimeouts(
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),
    ),
  );

  getIt.registerFactory<AddMoneyCubit>(
    () => AddMoneyCubit(getIt<AddMoneyRepository>()),
  );

  getIt.registerLazySingleton<FinancialAnalyticsRepository>(
    () => FinancialAnalyticsRepository(
      getIt<FirebaseFirestore>(),
      getIt<FirebaseAuth>(),
    ),
  );

  getIt.registerFactory<FinancialAnalyticsCubit>(
    () => FinancialAnalyticsCubit(getIt<FinancialAnalyticsRepository>()),
  );

  getIt.registerFactory<NavigationCubit>(() => NavigationCubit());
}
