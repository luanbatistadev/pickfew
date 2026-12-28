import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('es'),
    Locale('pt'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In pt, this message translates to:
  /// **'Pickfew'**
  String get appTitle;

  /// No description provided for @duplicatesTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fotos duplicadas'**
  String get duplicatesTitle;

  /// No description provided for @deleteSelected.
  ///
  /// In pt, this message translates to:
  /// **'Apagar ({count})'**
  String deleteSelected(int count);

  /// No description provided for @scanError.
  ///
  /// In pt, this message translates to:
  /// **'Erro ao analisar as fotos'**
  String get scanError;

  /// No description provided for @retry.
  ///
  /// In pt, this message translates to:
  /// **'Tentar novamente'**
  String get retry;

  /// No description provided for @emptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma duplicata encontrada'**
  String get emptyTitle;

  /// No description provided for @emptySubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Suas fotos estão organizadas.'**
  String get emptySubtitle;

  /// No description provided for @deleting.
  ///
  /// In pt, this message translates to:
  /// **'Apagando arquivos'**
  String get deleting;

  /// No description provided for @deletedSnack.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 arquivo apagado} other{{count} arquivos apagados}}'**
  String deletedSnack(int count);

  /// No description provided for @selectedFilesLabel.
  ///
  /// In pt, this message translates to:
  /// **'arquivos selecionados'**
  String get selectedFilesLabel;

  /// No description provided for @summaryGroups.
  ///
  /// In pt, this message translates to:
  /// **'grupos'**
  String get summaryGroups;

  /// No description provided for @summaryDuplicates.
  ///
  /// In pt, this message translates to:
  /// **'duplicatas'**
  String get summaryDuplicates;

  /// No description provided for @summaryPhotos.
  ///
  /// In pt, this message translates to:
  /// **'fotos'**
  String get summaryPhotos;

  /// No description provided for @phaseLoading.
  ///
  /// In pt, this message translates to:
  /// **'Carregando fotos'**
  String get phaseLoading;

  /// No description provided for @phaseGrouping.
  ///
  /// In pt, this message translates to:
  /// **'Comparando fotos'**
  String get phaseGrouping;

  /// No description provided for @phaseHashing.
  ///
  /// In pt, this message translates to:
  /// **'Comparando imagens'**
  String get phaseHashing;

  /// No description provided for @groupPhotoCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 foto} other{{count} fotos}}'**
  String groupPhotoCount(int count);

  /// No description provided for @groupSelectedCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 selecionada} other{{count} selecionadas}}'**
  String groupSelectedCount(int count);

  /// No description provided for @keep.
  ///
  /// In pt, this message translates to:
  /// **'Manter'**
  String get keep;

  /// No description provided for @deleteCopies.
  ///
  /// In pt, this message translates to:
  /// **'Apagar cópias'**
  String get deleteCopies;

  /// No description provided for @copyLabel.
  ///
  /// In pt, this message translates to:
  /// **'Cópia'**
  String get copyLabel;

  /// No description provided for @largeVideosTitle.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos grandes'**
  String get largeVideosTitle;

  /// No description provided for @allClean.
  ///
  /// In pt, this message translates to:
  /// **'Tudo limpo por aqui'**
  String get allClean;

  /// No description provided for @videosSelectionLabel.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 vídeo} other{{count} vídeos}}, {size}'**
  String videosSelectionLabel(int count, String size);

  /// No description provided for @homePro.
  ///
  /// In pt, this message translates to:
  /// **'PRO'**
  String get homePro;

  /// No description provided for @homeDevicePhone.
  ///
  /// In pt, this message translates to:
  /// **'Celular'**
  String get homeDevicePhone;

  /// No description provided for @homeStorageOf.
  ///
  /// In pt, this message translates to:
  /// **'de {total}'**
  String homeStorageOf(String total);

  /// No description provided for @homeLegendPhotos.
  ///
  /// In pt, this message translates to:
  /// **'Fotos'**
  String get homeLegendPhotos;

  /// No description provided for @homeLegendVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos'**
  String get homeLegendVideos;

  /// No description provided for @homeLegendOther.
  ///
  /// In pt, this message translates to:
  /// **'Outros'**
  String get homeLegendOther;

  /// No description provided for @homeFreeable.
  ///
  /// In pt, this message translates to:
  /// **'Dá para liberar'**
  String get homeFreeable;

  /// No description provided for @homeTip.
  ///
  /// In pt, this message translates to:
  /// **'Toque numa categoria para liberar espaço'**
  String get homeTip;

  /// No description provided for @homeTipOk.
  ///
  /// In pt, this message translates to:
  /// **'OK'**
  String get homeTipOk;

  /// No description provided for @homeSectionClean.
  ///
  /// In pt, this message translates to:
  /// **'Limpar'**
  String get homeSectionClean;

  /// No description provided for @homeSectionOthers.
  ///
  /// In pt, this message translates to:
  /// **'Outras'**
  String get homeSectionOthers;

  /// No description provided for @homeSectionOnThisDay.
  ///
  /// In pt, this message translates to:
  /// **'Neste dia'**
  String get homeSectionOnThisDay;

  /// No description provided for @homeSectionReview.
  ///
  /// In pt, this message translates to:
  /// **'Revisar'**
  String get homeSectionReview;

  /// No description provided for @homeMostSpace.
  ///
  /// In pt, this message translates to:
  /// **'Mais espaço'**
  String get homeMostSpace;

  /// No description provided for @homeAllClean.
  ///
  /// In pt, this message translates to:
  /// **'Tudo limpo'**
  String get homeAllClean;

  /// No description provided for @homeReviewTitle.
  ///
  /// In pt, this message translates to:
  /// **'Revisar fotos uma a uma'**
  String get homeReviewTitle;

  /// No description provided for @homeReviewSubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Manter ou arquivar'**
  String get homeReviewSubtitle;

  /// No description provided for @categoryDuplicates.
  ///
  /// In pt, this message translates to:
  /// **'Duplicadas'**
  String get categoryDuplicates;

  /// No description provided for @categoryBlurry.
  ///
  /// In pt, this message translates to:
  /// **'Borradas'**
  String get categoryBlurry;

  /// No description provided for @categoryScreenshots.
  ///
  /// In pt, this message translates to:
  /// **'Prints'**
  String get categoryScreenshots;

  /// No description provided for @homePhotosSize.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 foto} other{{count} fotos}} · {size}'**
  String homePhotosSize(int count, String size);

  /// No description provided for @homeVideosSize.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =1{1 vídeo} other{{count} vídeos}} · {size}'**
  String homeVideosSize(int count, String size);

  /// No description provided for @permissionTitle.
  ///
  /// In pt, this message translates to:
  /// **'Acesso às fotos'**
  String get permissionTitle;

  /// No description provided for @permissionBody.
  ///
  /// In pt, this message translates to:
  /// **'O Pickfew olha suas fotos no próprio celular para achar o que dá para liberar.'**
  String get permissionBody;

  /// No description provided for @permissionAllow.
  ///
  /// In pt, this message translates to:
  /// **'Permitir acesso'**
  String get permissionAllow;

  /// No description provided for @permissionDeniedBody.
  ///
  /// In pt, this message translates to:
  /// **'O acesso às fotos está desligado. Ative nos Ajustes para o Pickfew achar o que dá para liberar.'**
  String get permissionDeniedBody;

  /// No description provided for @permissionOpenSettings.
  ///
  /// In pt, this message translates to:
  /// **'Abrir Ajustes'**
  String get permissionOpenSettings;

  /// No description provided for @homeStorageUnavailable.
  ///
  /// In pt, this message translates to:
  /// **'Armazenamento indisponível'**
  String get homeStorageUnavailable;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'es', 'pt'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
