import 'dart:async';

import 'models.dart';

abstract interface class FmlService {
  Future<Profile> me();
  Future<Profile?> partner();
  Future<List<PartnerRequest>> partnerRequests();
  Future<void> invite(String username);
  Future<void> answerInvite(int id, {required bool accept});
  Future<void> unpair();
  Future<void> rename(String username);
  Future<void> changePassword(String current, String next);
  Future<String> telegramLink();

  Future<List<Compliment>> compliments({required bool received});
  Future<void> addCompliment(String text);
  Future<void> deleteCompliment(int id);
  Future<String> receiveCompliment();

  Future<List<ImportantDate>> dates();
  Future<void> addDate(DateDraft draft, Profile profile);
  Future<void> editDate(int id, DateDraft draft);
  Future<void> shareDate(int id, bool shared, Profile profile);
  Future<void> deleteDate(int id);

  Future<List<CouplePlan>> plans();
  Future<CouplePlan> plan(int id);
  Future<List<PlanCard>> planOptions(Profile profile, String brief);
  Future<void> proposePlan(
    Profile profile,
    PlanCard card,
    DateTime startsAt,
    String draftId,
  );
  Future<void> changePlan(
    CouplePlan plan,
    PlanAction action, {
    DateTime? startsAt,
  });
}

final class AppError implements Exception {
  const AppError(this.message, {this.status});

  final String message;
  final int? status;

  @override
  String toString() => message;
}

String errorMessage(Object error) => switch (error) {
  AppError(:final message) => message,
  ParallelWaitError(errors: (final AsyncError? first, final AsyncError? second))
      when first != null || second != null =>
    errorMessage((first ?? second!).error),
  _ => 'Что-то пошло не так. Попробуйте ещё раз.',
};
