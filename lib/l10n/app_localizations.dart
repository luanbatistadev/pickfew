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
  /// **'{count, plural, =0{Nenhum arquivo apagado} =1{1 arquivo apagado} other{{count} arquivos apagados}}'**
  String deletedSnack(int count);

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

  /// No description provided for @groupPhotoCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma foto} =1{1 foto} other{{count} fotos}}'**
  String groupPhotoCount(int count);

  /// No description provided for @groupSelectedCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma selecionada} =1{1 selecionada} other{{count} selecionadas}}'**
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

  /// No description provided for @loadingFromICloud.
  ///
  /// In pt, this message translates to:
  /// **'Carregando do iCloud'**
  String get loadingFromICloud;

  /// No description provided for @videoLoadFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não deu para carregar o vídeo'**
  String get videoLoadFailed;

  /// No description provided for @selectVideos.
  ///
  /// In pt, this message translates to:
  /// **'Selecione vídeos'**
  String get selectVideos;

  /// No description provided for @videosSelectionLabel.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum vídeo} =1{1 vídeo} other{{count} vídeos}}, {size}'**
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

  /// No description provided for @homeFreeableCloudOnly.
  ///
  /// In pt, this message translates to:
  /// **'{cloud} no iCloud'**
  String homeFreeableCloudOnly(String cloud);

  /// No description provided for @homeFreeableSplit.
  ///
  /// In pt, this message translates to:
  /// **'{iphone} no iPhone · {cloud} no iCloud'**
  String homeFreeableSplit(String iphone, String cloud);

  /// No description provided for @homeScanGallery.
  ///
  /// In pt, this message translates to:
  /// **'Analisando sua galeria'**
  String get homeScanGallery;

  /// No description provided for @homeScanGalleryCount.
  ///
  /// In pt, this message translates to:
  /// **'Analisando sua galeria · {done} de {total}'**
  String homeScanGalleryCount(int done, int total);

  /// No description provided for @homeScanPaused.
  ///
  /// In pt, this message translates to:
  /// **'Pausado para não esquentar o iPhone'**
  String get homeScanPaused;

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

  /// No description provided for @onThisDayItems.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum item} =1{1 item} other{{count} itens}}'**
  String onThisDayItems(int count);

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
  /// **'Manter ou apagar'**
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
  /// **'{count, plural, =0{Nenhuma foto} =1{1 foto} other{{count} fotos}} · {size}'**
  String homePhotosSize(int count, String size);

  /// No description provided for @homeVideosSize.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum vídeo} =1{1 vídeo} other{{count} vídeos}} · {size}'**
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

  /// No description provided for @delete.
  ///
  /// In pt, this message translates to:
  /// **'Apagar'**
  String get delete;

  /// No description provided for @cancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @continueLabel.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get continueLabel;

  /// No description provided for @undo.
  ///
  /// In pt, this message translates to:
  /// **'Desfazer'**
  String get undo;

  /// No description provided for @select.
  ///
  /// In pt, this message translates to:
  /// **'Selecionar'**
  String get select;

  /// No description provided for @deselect.
  ///
  /// In pt, this message translates to:
  /// **'Desmarcar'**
  String get deselect;

  /// No description provided for @estimatedSavings.
  ///
  /// In pt, this message translates to:
  /// **'Libera ~{size}'**
  String estimatedSavings(String size);

  /// No description provided for @selectedFilesTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nada selecionado} =1{1 arquivo selecionado} other{{count} arquivos selecionados}}'**
  String selectedFilesTitle(int count);

  /// No description provided for @selectedPhotosTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma foto selecionada} =1{1 foto selecionada} other{{count} fotos selecionadas}}'**
  String selectedPhotosTitle(int count);

  /// No description provided for @selectedPrintsTitle.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum print selecionado} =1{1 print selecionado} other{{count} prints selecionados}}'**
  String selectedPrintsTitle(int count);

  /// No description provided for @deletedPhotosSnack.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma foto apagada} =1{1 foto apagada} other{{count} fotos apagadas}}'**
  String deletedPhotosSnack(int count);

  /// No description provided for @deletedPrintsSnack.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum print apagado} =1{1 print apagado} other{{count} prints apagados}}'**
  String deletedPrintsSnack(int count);

  /// No description provided for @keptFiles.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum arquivo mantido} =1{1 arquivo mantido} other{{count} arquivos mantidos}}'**
  String keptFiles(int count);

  /// No description provided for @filesCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum arquivo} =1{1 arquivo} other{{count} arquivos}}'**
  String filesCount(int count);

  /// No description provided for @filesToDelete.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum arquivo para apagar} =1{1 arquivo para apagar} other{{count} arquivos para apagar}}'**
  String filesToDelete(int count);

  /// No description provided for @deletingFilesCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Apagando...} =1{Apagando 1 arquivo...} other{Apagando {count} arquivos...}}'**
  String deletingFilesCount(int count);

  /// No description provided for @positionOfTotal.
  ///
  /// In pt, this message translates to:
  /// **'{current} de {total}'**
  String positionOfTotal(int current, int total);

  /// No description provided for @gallery.
  ///
  /// In pt, this message translates to:
  /// **'Galeria'**
  String get gallery;

  /// No description provided for @allMedia.
  ///
  /// In pt, this message translates to:
  /// **'Todas as mídias'**
  String get allMedia;

  /// No description provided for @yearsAgo.
  ///
  /// In pt, this message translates to:
  /// **'{years, plural, =0{Este ano} =1{1 ano atrás} other{{years} anos atrás}}'**
  String yearsAgo(int years);

  /// No description provided for @loadingFiles.
  ///
  /// In pt, this message translates to:
  /// **'Carregando arquivos...'**
  String get loadingFiles;

  /// No description provided for @reviewAgain.
  ///
  /// In pt, this message translates to:
  /// **'Revisar de novo'**
  String get reviewAgain;

  /// No description provided for @chooseAnotherPeriod.
  ///
  /// In pt, this message translates to:
  /// **'Escolher outro período'**
  String get chooseAnotherPeriod;

  /// No description provided for @nothingLeft.
  ///
  /// In pt, this message translates to:
  /// **'Você não tem mais fotos nem vídeos.'**
  String get nothingLeft;

  /// No description provided for @reviewDone.
  ///
  /// In pt, this message translates to:
  /// **'Revisão concluída!'**
  String get reviewDone;

  /// No description provided for @deleteNowOrContinue.
  ///
  /// In pt, this message translates to:
  /// **'Apagar agora ou continuar?'**
  String get deleteNowOrContinue;

  /// No description provided for @printsEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhum print encontrado'**
  String get printsEmptyTitle;

  /// No description provided for @groupPrintCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum print} =1{1 print} other{{count} prints}}'**
  String groupPrintCount(int count);

  /// No description provided for @printsSectionMeta.
  ///
  /// In pt, this message translates to:
  /// **'{count} · {size}'**
  String printsSectionMeta(int count, String size);

  /// No description provided for @printsMarkAll.
  ///
  /// In pt, this message translates to:
  /// **'Marcar todos'**
  String get printsMarkAll;

  /// No description provided for @printsUnmarkAll.
  ///
  /// In pt, this message translates to:
  /// **'Desmarcar'**
  String get printsUnmarkAll;

  /// No description provided for @printsDeleteButton.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhum print selecionado} =1{Apagar 1 print · {size}} other{Apagar {count} prints · {size}}}'**
  String printsDeleteButton(int count, String size);

  /// No description provided for @ageLastWeek.
  ///
  /// In pt, this message translates to:
  /// **'Última semana'**
  String get ageLastWeek;

  /// No description provided for @ageLastMonth.
  ///
  /// In pt, this message translates to:
  /// **'Último mês'**
  String get ageLastMonth;

  /// No description provided for @ageLast3Months.
  ///
  /// In pt, this message translates to:
  /// **'Últimos 3 meses'**
  String get ageLast3Months;

  /// No description provided for @ageLast6Months.
  ///
  /// In pt, this message translates to:
  /// **'Últimos 6 meses'**
  String get ageLast6Months;

  /// No description provided for @ageOlderThan6Months.
  ///
  /// In pt, this message translates to:
  /// **'Mais de 6 meses'**
  String get ageOlderThan6Months;

  /// No description provided for @blurryTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fotos borradas'**
  String get blurryTitle;

  /// No description provided for @blurryEmptyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma foto borrada encontrada'**
  String get blurryEmptyTitle;

  /// No description provided for @blurLevelHeavy.
  ///
  /// In pt, this message translates to:
  /// **'Muito borrada'**
  String get blurLevelHeavy;

  /// No description provided for @blurLevelMedium.
  ///
  /// In pt, this message translates to:
  /// **'Borrada'**
  String get blurLevelMedium;

  /// No description provided for @blurLevelLight.
  ///
  /// In pt, this message translates to:
  /// **'Levemente borrada'**
  String get blurLevelLight;

  /// No description provided for @blurryEmptySubtitle.
  ///
  /// In pt, this message translates to:
  /// **'Suas fotos estão nítidas!'**
  String get blurryEmptySubtitle;

  /// No description provided for @blurryCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma foto borrada} =1{1{plus} foto borrada} other{{count}{plus} fotos borradas}}'**
  String blurryCount(int count, String plus);

  /// No description provided for @blurryHint.
  ///
  /// In pt, this message translates to:
  /// **'Fotos com pouca nitidez'**
  String get blurryHint;

  /// No description provided for @infoName.
  ///
  /// In pt, this message translates to:
  /// **'Nome'**
  String get infoName;

  /// No description provided for @infoDate.
  ///
  /// In pt, this message translates to:
  /// **'Data'**
  String get infoDate;

  /// No description provided for @infoSize.
  ///
  /// In pt, this message translates to:
  /// **'Tamanho'**
  String get infoSize;

  /// No description provided for @infoCalculating.
  ///
  /// In pt, this message translates to:
  /// **'Calculando...'**
  String get infoCalculating;

  /// No description provided for @infoDimensions.
  ///
  /// In pt, this message translates to:
  /// **'Dimensões'**
  String get infoDimensions;

  /// No description provided for @infoDuration.
  ///
  /// In pt, this message translates to:
  /// **'Duração'**
  String get infoDuration;

  /// No description provided for @infoType.
  ///
  /// In pt, this message translates to:
  /// **'Tipo'**
  String get infoType;

  /// No description provided for @unknownTitle.
  ///
  /// In pt, this message translates to:
  /// **'Sem título'**
  String get unknownTitle;

  /// No description provided for @unknownDate.
  ///
  /// In pt, this message translates to:
  /// **'Data desconhecida'**
  String get unknownDate;

  /// No description provided for @shareError.
  ///
  /// In pt, this message translates to:
  /// **'Erro ao compartilhar: {error}'**
  String shareError(String error);

  /// No description provided for @markToDelete.
  ///
  /// In pt, this message translates to:
  /// **'Marcar para apagar'**
  String get markToDelete;

  /// No description provided for @markedToDelete.
  ///
  /// In pt, this message translates to:
  /// **'Selecionada'**
  String get markedToDelete;

  /// No description provided for @notifChannelCleanup.
  ///
  /// In pt, this message translates to:
  /// **'Notificações de limpeza'**
  String get notifChannelCleanup;

  /// No description provided for @notifChannelCleanupDescription.
  ///
  /// In pt, this message translates to:
  /// **'Avisos sobre limpeza e organização de fotos'**
  String get notifChannelCleanupDescription;

  /// No description provided for @notifChannelWeekly.
  ///
  /// In pt, this message translates to:
  /// **'Limpeza semanal'**
  String get notifChannelWeekly;

  /// No description provided for @notifChannelWeeklyDescription.
  ///
  /// In pt, this message translates to:
  /// **'Lembretes semanais para limpar a galeria'**
  String get notifChannelWeeklyDescription;

  /// No description provided for @notifChannelOnThisDayDescription.
  ///
  /// In pt, this message translates to:
  /// **'Lembretes diários de memórias'**
  String get notifChannelOnThisDayDescription;

  /// No description provided for @notifCleanupTitle.
  ///
  /// In pt, this message translates to:
  /// **'Hora de limpar!'**
  String get notifCleanupTitle;

  /// No description provided for @notifCleanupBody.
  ///
  /// In pt, this message translates to:
  /// **'{items}. Libere {size} GB!'**
  String notifCleanupBody(String items, String size);

  /// No description provided for @notifBlurryCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma foto borrada} =1{1 foto borrada} other{{count} fotos borradas}}'**
  String notifBlurryCount(int count);

  /// No description provided for @notifDuplicatesCount.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Nenhuma duplicada} =1{1 duplicada} other{{count} duplicadas}}'**
  String notifDuplicatesCount(int count);

  /// No description provided for @notifStorageTitle.
  ///
  /// In pt, this message translates to:
  /// **'Galeria cheia!'**
  String get notifStorageTitle;

  /// No description provided for @notifStorageBody.
  ///
  /// In pt, this message translates to:
  /// **'Você tem {count, plural, =0{nenhuma foto} =1{1 foto} other{{count} fotos}}. Libere {size} GB.'**
  String notifStorageBody(int count, String size);

  /// No description provided for @notifMemoriesTitle.
  ///
  /// In pt, this message translates to:
  /// **'{years, plural, =0{Memórias deste dia} =1{Memórias de 1 ano atrás} other{Memórias de {years} anos atrás}}'**
  String notifMemoriesTitle(int years);

  /// No description provided for @notifMemoriesBody.
  ///
  /// In pt, this message translates to:
  /// **'Você tem {count, plural, =0{nenhuma foto} =1{1 foto} other{{count} fotos}} para revisar'**
  String notifMemoriesBody(int count);

  /// No description provided for @notifOldPhotosTitle.
  ///
  /// In pt, this message translates to:
  /// **'Fotos antigas'**
  String get notifOldPhotosTitle;

  /// No description provided for @notifOldPhotosBody.
  ///
  /// In pt, this message translates to:
  /// **'Você tem {count, plural, =0{nenhuma foto} =1{1 foto} other{{count} fotos}} de {year} que nunca foram organizadas'**
  String notifOldPhotosBody(int count, int year);

  /// No description provided for @notifWeeklyTitle.
  ///
  /// In pt, this message translates to:
  /// **'Que tal organizar a galeria?'**
  String get notifWeeklyTitle;

  /// No description provided for @notifWeeklyBody.
  ///
  /// In pt, this message translates to:
  /// **'Tem fotos esperando por uma limpeza. Dá uma olhada!'**
  String get notifWeeklyBody;

  /// No description provided for @notifOnThisDayBody.
  ///
  /// In pt, this message translates to:
  /// **'Tem memórias de anos atrás esperando por você'**
  String get notifOnThisDayBody;

  /// No description provided for @limitTitle.
  ///
  /// In pt, this message translates to:
  /// **'Você já escolheu'**
  String get limitTitle;

  /// No description provided for @limitItems.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{nenhum item} =1{1 item} other{{count} itens}}'**
  String limitItems(int count);

  /// No description provided for @limitBody.
  ///
  /// In pt, this message translates to:
  /// **'No grátis dá para apagar {limit} itens por dia. Com o PRO você apaga tudo agora.'**
  String limitBody(int limit);

  /// No description provided for @limitUnlock.
  ///
  /// In pt, this message translates to:
  /// **'Liberar com o PRO'**
  String get limitUnlock;

  /// No description provided for @limitDeleteOnly.
  ///
  /// In pt, this message translates to:
  /// **'{count, plural, =0{Não apagar hoje} =1{Apagar só 1 hoje} other{Apagar só {count} hoje}}'**
  String limitDeleteOnly(int count);

  /// No description provided for @paywallClose.
  ///
  /// In pt, this message translates to:
  /// **'Fechar'**
  String get paywallClose;

  /// No description provided for @paywallFreeable.
  ///
  /// In pt, this message translates to:
  /// **'para liberar'**
  String get paywallFreeable;

  /// No description provided for @paywallCloud.
  ///
  /// In pt, this message translates to:
  /// **'no iCloud'**
  String get paywallCloud;

  /// No description provided for @paywallCloudExtra.
  ///
  /// In pt, this message translates to:
  /// **'+ {size} no iCloud'**
  String paywallCloudExtra(String size);

  /// No description provided for @paywallCopiesAndPrints.
  ///
  /// In pt, this message translates to:
  /// **'cópias e prints'**
  String get paywallCopiesAndPrints;

  /// No description provided for @paywallBenefitUnlimited.
  ///
  /// In pt, this message translates to:
  /// **'Apagar sem limite'**
  String get paywallBenefitUnlimited;

  /// No description provided for @paywallBenefitBatch.
  ///
  /// In pt, this message translates to:
  /// **'Apagar cópias e prints de uma vez'**
  String get paywallBenefitBatch;

  /// No description provided for @paywallBenefitVideos.
  ///
  /// In pt, this message translates to:
  /// **'Vídeos grandes em lote'**
  String get paywallBenefitVideos;

  /// No description provided for @paywallBestValue.
  ///
  /// In pt, this message translates to:
  /// **'MELHOR VALOR'**
  String get paywallBestValue;

  /// No description provided for @paywallAnnual.
  ///
  /// In pt, this message translates to:
  /// **'Anual'**
  String get paywallAnnual;

  /// No description provided for @paywallAnnualPrice.
  ///
  /// In pt, this message translates to:
  /// **'{price} por ano'**
  String paywallAnnualPrice(String price);

  /// No description provided for @paywallWeekly.
  ///
  /// In pt, this message translates to:
  /// **'Semanal'**
  String get paywallWeekly;

  /// No description provided for @paywallWeeklyTrial.
  ///
  /// In pt, this message translates to:
  /// **'3 dias grátis, depois {price} por semana'**
  String paywallWeeklyTrial(String price);

  /// No description provided for @paywallPerWeek.
  ///
  /// In pt, this message translates to:
  /// **'por semana'**
  String get paywallPerWeek;

  /// No description provided for @paywallContinue.
  ///
  /// In pt, this message translates to:
  /// **'Continuar'**
  String get paywallContinue;

  /// No description provided for @paywallFooter.
  ///
  /// In pt, this message translates to:
  /// **'Pagamento seguro pela {store} · Cancele quando quiser'**
  String paywallFooter(String store);

  /// No description provided for @paywallRestore.
  ///
  /// In pt, this message translates to:
  /// **'Restaurar compras'**
  String get paywallRestore;

  /// No description provided for @paywallTerms.
  ///
  /// In pt, this message translates to:
  /// **'Termos'**
  String get paywallTerms;

  /// No description provided for @paywallPrivacy.
  ///
  /// In pt, this message translates to:
  /// **'Privacidade'**
  String get paywallPrivacy;

  /// No description provided for @paywallUnavailable.
  ///
  /// In pt, this message translates to:
  /// **'A assinatura ainda não está disponível. Tente mais tarde.'**
  String get paywallUnavailable;

  /// No description provided for @paywallPurchaseFailed.
  ///
  /// In pt, this message translates to:
  /// **'Não foi possível concluir a compra.'**
  String get paywallPurchaseFailed;

  /// No description provided for @paywallRestoreNone.
  ///
  /// In pt, this message translates to:
  /// **'Nenhuma assinatura encontrada.'**
  String get paywallRestoreNone;

  /// No description provided for @paywallTitle.
  ///
  /// In pt, this message translates to:
  /// **'Pickfew PRO'**
  String get paywallTitle;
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
