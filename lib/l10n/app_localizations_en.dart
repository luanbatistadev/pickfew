// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Pickfew';

  @override
  String get duplicatesTitle => 'Duplicate photos';

  @override
  String deleteSelected(int count) {
    return 'Delete ($count)';
  }

  @override
  String get scanError => 'Could not scan your photos';

  @override
  String get retry => 'Try again';

  @override
  String get emptyTitle => 'No duplicates found';

  @override
  String get emptySubtitle => 'Your photos are organized.';

  @override
  String get deleting => 'Deleting files';

  @override
  String deletedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files deleted',
      one: '1 file deleted',
    );
    return '$_temp0';
  }

  @override
  String get selectedFilesLabel => 'selected files';

  @override
  String get summaryGroups => 'groups';

  @override
  String get summaryDuplicates => 'duplicates';

  @override
  String get summaryPhotos => 'photos';

  @override
  String get phaseLoading => 'Loading photos';

  @override
  String get phaseGrouping => 'Comparing photos';

  @override
  String get phaseHashing => 'Comparing images';

  @override
  String groupPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String groupSelectedCount(int count) {
    return '$count selected';
  }

  @override
  String get keep => 'Keep';

  @override
  String get deleteCopies => 'Delete copies';

  @override
  String get copyLabel => 'Copy';

  @override
  String get largeVideosTitle => 'Large videos';

  @override
  String get allClean => 'All clean here';

  @override
  String videosSelectionLabel(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
    );
    return '$_temp0, $size';
  }
}
