import 'dart:async';
import 'dart:typed_data';

import 'models.dart';
import 'pet_models.dart';

abstract interface class FmlService {
  Future<Profile> me();
  Future<Profile?> partner();
  Future<Profile> chooseAvatar(AvatarPreset? preset);
  Future<Profile> uploadAvatar(Uint8List bytes, String contentType);
  Future<Uint8List?> avatarImage(String url);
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

  Future<PetState> petState();
  Future<PetState> createPet(PetPair pair);
  Future<PetState> warmPet(PetPair pair, int id);
  Future<PetState> seePetHatch(PetPair pair, int id);
  Future<PetState> careForPet(
    PetPair pair,
    int id,
    PetCareAction action,
    String day,
  );
  Future<PetState> buyPetItem(PetPair pair, int id, PetItemKind item);
  Future<PetState> renamePet(PetPair pair, int id, String name);
  Future<PetState> strokePet(PetPair pair, int id, String day);
  Future<PetState> restPet(PetPair pair, int id);
  Future<PetState> playPetMission(
    PetPair pair,
    int id,
    PetMission mission,
    Json answer,
  );
  Future<PetState> startPetRound(PetPair pair, int id, PetOffer offer);
  Future<PetRound> petRound(int id, int roundId);
  Future<PetState> playPetRound(
    PetPair pair,
    int id,
    PetRound round,
    List<PetAnswer> answers,
  );
  Future<PetState> retryPetStory(PetPair pair, int id, int roundId);
  Future<PetAlbum> petAlbum(int id, {int? before});
  Future<PetState> setPetShelf(PetPair pair, int id, int entryId, bool onShelf);
}

final class AppError implements Exception {
  const AppError(this.message, {this.status, this.code});

  final String message;
  final int? status;
  final String? code;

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
