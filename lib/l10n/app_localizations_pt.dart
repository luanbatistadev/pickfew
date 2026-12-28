// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Pickfew';

  @override
  String get duplicatesTitle => 'Fotos duplicadas';

  @override
  String deleteSelected(int count) {
    return 'Apagar ($count)';
  }

  @override
  String get scanError => 'Erro ao analisar as fotos';

  @override
  String get retry => 'Tentar novamente';

  @override
  String get emptyTitle => 'Nenhuma duplicata encontrada';

  @override
  String get emptySubtitle => 'Suas fotos estão organizadas.';

  @override
  String get deleting => 'Apagando arquivos';

  @override
  String deletedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos apagados',
      one: '1 arquivo apagado',
    );
    return '$_temp0';
  }

  @override
  String get selectedFilesLabel => 'arquivos selecionados';

  @override
  String get summaryGroups => 'grupos';

  @override
  String get summaryDuplicates => 'duplicatas';

  @override
  String get summaryPhotos => 'fotos';

  @override
  String get phaseLoading => 'Carregando fotos';

  @override
  String get phaseGrouping => 'Comparando fotos';

  @override
  String get phaseHashing => 'Comparando imagens';

  @override
  String groupPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
    );
    return '$_temp0';
  }

  @override
  String groupSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count selecionadas',
      one: '1 selecionada',
    );
    return '$_temp0';
  }

  @override
  String get keep => 'Manter';

  @override
  String get deleteCopies => 'Apagar cópias';

  @override
  String get copyLabel => 'Cópia';

  @override
  String get largeVideosTitle => 'Vídeos grandes';

  @override
  String get allClean => 'Tudo limpo por aqui';

  @override
  String videosSelectionLabel(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vídeos',
      one: '1 vídeo',
    );
    return '$_temp0, $size';
  }

  @override
  String get homePro => 'PRO';

  @override
  String get homeDevicePhone => 'Celular';

  @override
  String homeStorageOf(String total) {
    return 'de $total';
  }

  @override
  String get homeLegendPhotos => 'Fotos';

  @override
  String get homeLegendVideos => 'Vídeos';

  @override
  String get homeLegendOther => 'Outros';

  @override
  String get homeFreeable => 'Dá para liberar';

  @override
  String get homeTip => 'Toque numa categoria para liberar espaço';

  @override
  String get homeTipOk => 'OK';

  @override
  String get homeSectionClean => 'Limpar';

  @override
  String get homeSectionOthers => 'Outras';

  @override
  String get homeSectionOnThisDay => 'Neste dia';

  @override
  String get homeSectionReview => 'Revisar';

  @override
  String get homeMostSpace => 'Mais espaço';

  @override
  String get homeAllClean => 'Tudo limpo';

  @override
  String get homeReviewTitle => 'Revisar fotos uma a uma';

  @override
  String get homeReviewSubtitle => 'Manter ou arquivar';

  @override
  String get categoryDuplicates => 'Duplicadas';

  @override
  String get categoryBlurry => 'Borradas';

  @override
  String get categoryScreenshots => 'Prints';

  @override
  String homePhotosSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
    );
    return '$_temp0 · $size';
  }

  @override
  String homeVideosSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vídeos',
      one: '1 vídeo',
    );
    return '$_temp0 · $size';
  }

  @override
  String get permissionTitle => 'Acesso às fotos';

  @override
  String get permissionBody =>
      'O Pickfew olha suas fotos no próprio celular para achar o que dá para liberar.';

  @override
  String get permissionAllow => 'Permitir acesso';

  @override
  String get permissionDeniedBody =>
      'O acesso às fotos está desligado. Ative nos Ajustes para o Pickfew achar o que dá para liberar.';

  @override
  String get permissionOpenSettings => 'Abrir Ajustes';

  @override
  String get homeStorageUnavailable => 'Armazenamento indisponível';
}
