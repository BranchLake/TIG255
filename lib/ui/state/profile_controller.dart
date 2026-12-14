import 'package:flutter/foundation.dart';

import '../../storage/storage.dart';

/// Holds the saved shelter profile and writes changes to the database.
class ProfileController extends ValueNotifier<ShelterProfile> {
  ProfileController(this._database) : super(_database.profile.read());

  final ShelterDatabase _database;

  /// Saves [profile] and publishes the stored version.
  /// Throws if the database write fails; callers show the error.
  void save(ShelterProfile profile) {
    value = _database.profile.save(profile);
  }
}
