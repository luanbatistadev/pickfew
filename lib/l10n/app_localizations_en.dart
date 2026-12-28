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

  @override
  String get homePro => 'PRO';

  @override
  String get homeDevicePhone => 'Phone';

  @override
  String homeStorageOf(String total) {
    return 'of $total';
  }

  @override
  String get homeLegendPhotos => 'Photos';

  @override
  String get homeLegendVideos => 'Videos';

  @override
  String get homeLegendOther => 'Other';

  @override
  String get homeFreeable => 'You can free up';

  @override
  String get homeTip => 'Tap a category to free up space';

  @override
  String get homeTipOk => 'OK';

  @override
  String get homeSectionClean => 'Clean up';

  @override
  String get homeSectionOthers => 'Others';

  @override
  String get homeSectionOnThisDay => 'On this day';

  @override
  String get homeSectionReview => 'Review';

  @override
  String get homeMostSpace => 'Most space';

  @override
  String get homeAllClean => 'All clean';

  @override
  String get homeReviewTitle => 'Review photos one by one';

  @override
  String get homeReviewSubtitle => 'Keep or archive';

  @override
  String get categoryDuplicates => 'Duplicates';

  @override
  String get categoryBlurry => 'Blurry';

  @override
  String get categoryScreenshots => 'Screenshots';

  @override
  String homePhotosSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0 · $size';
  }

  @override
  String homeVideosSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
    );
    return '$_temp0 · $size';
  }

  @override
  String get permissionTitle => 'Photo access';

  @override
  String get permissionBody =>
      'Pickfew looks at your photos on this phone to find what you can free up.';

  @override
  String get permissionAllow => 'Allow access';

  @override
  String get permissionDeniedBody =>
      'Photo access is off. Turn it on in Settings so Pickfew can find what to free up.';

  @override
  String get permissionOpenSettings => 'Open Settings';

  @override
  String get homeStorageUnavailable => 'Storage unavailable';
}
