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
      zero: 'No files deleted',
    );
    return '$_temp0';
  }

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
      zero: 'No photos',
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
  String get loadingFromICloud => 'Loading from iCloud';

  @override
  String get videoLoadFailed => 'Couldn\'t load the video';

  @override
  String get selectVideos => 'Select videos';

  @override
  String videosSelectionLabel(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
      zero: 'No videos',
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
  String homeFreeableSplit(String iphone, String cloud) {
    return '$iphone on iPhone · $cloud in iCloud';
  }

  @override
  String get homeScanGallery => 'Checking your gallery';

  @override
  String homeScanGalleryCount(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Checking your gallery · $doneString of $totalString';
  }

  @override
  String get homeScanPaused => 'Paused to keep your iPhone cool';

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
  String get homeReviewSubtitle => 'Keep or delete';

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
      zero: 'No photos',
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
      zero: 'No videos',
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

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String get continueLabel => 'Continue';

  @override
  String get undo => 'Undo';

  @override
  String get select => 'Select';

  @override
  String get deselect => 'Deselect';

  @override
  String get selectAll => 'Select all';

  @override
  String get deselectAll => 'Deselect all';

  @override
  String estimatedSavings(String size) {
    return 'Frees up ~$size';
  }

  @override
  String selectedFilesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files selected',
      one: '1 file selected',
      zero: 'Nothing selected',
    );
    return '$_temp0';
  }

  @override
  String selectedPhotosTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos selected',
      one: '1 photo selected',
      zero: 'No photos selected',
    );
    return '$_temp0';
  }

  @override
  String selectedPrintsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count screenshots selected',
      one: '1 screenshot selected',
      zero: 'No screenshots selected',
    );
    return '$_temp0';
  }

  @override
  String deletedPhotosSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos deleted',
      one: '1 photo deleted',
      zero: 'No photos deleted',
    );
    return '$_temp0';
  }

  @override
  String deletedPrintsSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count screenshots deleted',
      one: '1 screenshot deleted',
      zero: 'No screenshots deleted',
    );
    return '$_temp0';
  }

  @override
  String keptFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files kept',
      one: '1 file kept',
      zero: 'No files kept',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
      zero: 'No files',
    );
    return '$_temp0';
  }

  @override
  String filesToDelete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files to delete',
      one: '1 file to delete',
      zero: 'No files to delete',
    );
    return '$_temp0';
  }

  @override
  String deletingFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Deleting $count files...',
      one: 'Deleting 1 file...',
      zero: 'Deleting...',
    );
    return '$_temp0';
  }

  @override
  String positionOfTotal(int current, int total) {
    return '$current of $total';
  }

  @override
  String get gallery => 'Gallery';

  @override
  String get allMedia => 'All media';

  @override
  String yearsAgo(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years years ago',
      one: '1 year ago',
      zero: 'This year',
    );
    return '$_temp0';
  }

  @override
  String get loadingFiles => 'Loading files...';

  @override
  String get reviewAgain => 'Review again';

  @override
  String get chooseAnotherPeriod => 'Choose another period';

  @override
  String get nothingLeft => 'You have no photos or videos left.';

  @override
  String get reviewDone => 'Review complete!';

  @override
  String get deleteNowOrContinue => 'Delete now or keep going?';

  @override
  String get printsScanError => 'Could not look for screenshots';

  @override
  String get printsEmptyTitle => 'No screenshots found';

  @override
  String get scanningMorePrints => 'Looking for more screenshots...';

  @override
  String groupPrintCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count screenshots',
      one: '1 screenshot',
      zero: 'No screenshots',
    );
    return '$_temp0';
  }

  @override
  String printsSectionMeta(int count, String size) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString · $size';
  }

  @override
  String get printsMarkAll => 'Select all';

  @override
  String get printsUnmarkAll => 'Deselect';

  @override
  String printsDeleteButton(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count screenshots · $size',
      one: 'Delete 1 screenshot · $size',
      zero: 'No screenshots selected',
    );
    return '$_temp0';
  }

  @override
  String get ageLastWeek => 'Last week';

  @override
  String get ageLastMonth => 'Last month';

  @override
  String get ageLast3Months => 'Last 3 months';

  @override
  String get ageLast6Months => 'Last 6 months';

  @override
  String get ageOlderThan6Months => 'Older than 6 months';

  @override
  String get blurryTitle => 'Blurry photos';

  @override
  String get blurryEmptyTitle => 'No blurry photos found';

  @override
  String get blurryEmptySubtitle => 'Your photos are sharp!';

  @override
  String blurryCount(int count, String plus) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count$plus blurry photos',
      one: '1$plus blurry photo',
      zero: 'No blurry photos',
    );
    return '$_temp0';
  }

  @override
  String get blurryHint => 'Photos that are not sharp';

  @override
  String get analyzingPhotos => 'Analyzing photos...';

  @override
  String get infoName => 'Name';

  @override
  String get infoDate => 'Date';

  @override
  String get infoSize => 'Size';

  @override
  String get infoCalculating => 'Calculating...';

  @override
  String get infoDimensions => 'Dimensions';

  @override
  String get infoDuration => 'Duration';

  @override
  String get infoType => 'Type';

  @override
  String get unknownTitle => 'Untitled';

  @override
  String get unknownDate => 'Unknown date';

  @override
  String shareError(String error) {
    return 'Could not share: $error';
  }

  @override
  String get markToDelete => 'Mark for deletion';

  @override
  String get markedToDelete => 'Selected';

  @override
  String get notifChannelCleanup => 'Cleanup notifications';

  @override
  String get notifChannelCleanupDescription =>
      'Alerts about cleaning up and organizing photos';

  @override
  String get notifChannelWeekly => 'Weekly cleanup';

  @override
  String get notifChannelWeeklyDescription =>
      'Weekly reminders to clean up your gallery';

  @override
  String get notifChannelOnThisDayDescription => 'Daily memory reminders';

  @override
  String get notifCleanupTitle => 'Time to clean up!';

  @override
  String notifCleanupBody(String items, String size) {
    return '$items. Free up $size GB!';
  }

  @override
  String notifBlurryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count blurry photos',
      one: '1 blurry photo',
      zero: 'No blurry photos',
    );
    return '$_temp0';
  }

  @override
  String notifDuplicatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicates',
      one: '1 duplicate',
      zero: 'No duplicates',
    );
    return '$_temp0';
  }

  @override
  String get notifStorageTitle => 'Gallery full!';

  @override
  String notifStorageBody(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
      zero: 'no photos',
    );
    return 'You have $_temp0. Free up $size GB.';
  }

  @override
  String notifMemoriesTitle(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Memories from $years years ago',
      one: 'Memories from 1 year ago',
      zero: 'Memories from this day',
    );
    return '$_temp0';
  }

  @override
  String notifMemoriesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
      zero: 'no photos',
    );
    return 'You have $_temp0 to review';
  }

  @override
  String get notifOldPhotosTitle => 'Old photos';

  @override
  String notifOldPhotosBody(int count, int year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
      zero: 'no photos',
    );
    return 'You have $_temp0 from $year that were never organized';
  }

  @override
  String get notifWeeklyTitle => 'Time to tidy up your gallery?';

  @override
  String get notifWeeklyBody =>
      'Some photos are waiting to be cleaned up. Take a look!';

  @override
  String get notifOnThisDayBody =>
      'There are memories from years ago waiting for you';
}
