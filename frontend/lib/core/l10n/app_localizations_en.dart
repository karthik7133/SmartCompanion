// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Smart Elderly Companion';

  @override
  String get loginTitle => 'Welcome!';

  @override
  String get loginSubtitle => 'Sign in to stay connected.';

  @override
  String get nameLabel => 'Name';

  @override
  String get phoneLabel => 'Phone Number';

  @override
  String get joiningAs => 'I am joining as:';

  @override
  String get elderRole => 'Elder';

  @override
  String get familyRole => 'Family';

  @override
  String get getStarted => 'GET STARTED';

  @override
  String get chatTitle => 'Talk to Companion';

  @override
  String get callHelp => 'CALL FOR HELP';

  @override
  String get viewPhotos => 'VIEW MY PHOTOS';

  @override
  String get inviteCode => 'Invite Code';

  @override
  String get linkElder => 'Link to your Elder';

  @override
  String get submit => 'SUBMIT';

  @override
  String get generateCode => 'Generate Invite Code';
}
