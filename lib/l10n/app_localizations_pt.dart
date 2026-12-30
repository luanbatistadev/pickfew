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
      zero: 'Nenhum arquivo apagado',
    );
    return '$_temp0';
  }

  @override
  String get summaryGroups => 'grupos';

  @override
  String get summaryDuplicates => 'duplicatas';

  @override
  String get summaryPhotos => 'fotos';

  @override
  String groupPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'Nenhuma foto',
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
      zero: 'Nenhuma selecionada',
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
  String get loadingFromICloud => 'Carregando do iCloud';

  @override
  String get videoLoadFailed => 'Não deu para carregar o vídeo';

  @override
  String get selectVideos => 'Selecione vídeos';

  @override
  String videosSelectionLabel(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count vídeos',
      one: '1 vídeo',
      zero: 'Nenhum vídeo',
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
  String homeFreeableCloudOnly(String cloud) {
    return '$cloud no iCloud';
  }

  @override
  String homeFreeableSplit(String iphone, String cloud) {
    return '$iphone no iPhone · $cloud no iCloud';
  }

  @override
  String get homeScanGallery => 'Analisando sua galeria';

  @override
  String homeScanGalleryCount(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Analisando sua galeria · $doneString de $totalString';
  }

  @override
  String get homeScanPaused => 'Pausado para não esquentar o iPhone';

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
  String onThisDayItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
      zero: 'Nenhum item',
    );
    return '$_temp0';
  }

  @override
  String get homeSectionReview => 'Revisar';

  @override
  String get homeMostSpace => 'Mais espaço';

  @override
  String get homeAllClean => 'Tudo limpo';

  @override
  String get homeReviewTitle => 'Revisar fotos uma a uma';

  @override
  String get homeReviewSubtitle => 'Manter ou apagar';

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
      zero: 'Nenhuma foto',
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
      zero: 'Nenhum vídeo',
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

  @override
  String get delete => 'Apagar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get continueLabel => 'Continuar';

  @override
  String get undo => 'Desfazer';

  @override
  String get select => 'Selecionar';

  @override
  String get deselect => 'Desmarcar';

  @override
  String estimatedSavings(String size) {
    return 'Libera ~$size';
  }

  @override
  String selectedFilesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos selecionados',
      one: '1 arquivo selecionado',
      zero: 'Nada selecionado',
    );
    return '$_temp0';
  }

  @override
  String selectedPhotosTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos selecionadas',
      one: '1 foto selecionada',
      zero: 'Nenhuma foto selecionada',
    );
    return '$_temp0';
  }

  @override
  String selectedPrintsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prints selecionados',
      one: '1 print selecionado',
      zero: 'Nenhum print selecionado',
    );
    return '$_temp0';
  }

  @override
  String deletedPhotosSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos apagadas',
      one: '1 foto apagada',
      zero: 'Nenhuma foto apagada',
    );
    return '$_temp0';
  }

  @override
  String deletedPrintsSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count prints apagados',
      one: '1 print apagado',
      zero: 'Nenhum print apagado',
    );
    return '$_temp0';
  }

  @override
  String keptFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos mantidos',
      one: '1 arquivo mantido',
      zero: 'Nenhum arquivo mantido',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos',
      one: '1 arquivo',
      zero: 'Nenhum arquivo',
    );
    return '$_temp0';
  }

  @override
  String filesToDelete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos para apagar',
      one: '1 arquivo para apagar',
      zero: 'Nenhum arquivo para apagar',
    );
    return '$_temp0';
  }

  @override
  String deletingFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Apagando $count arquivos...',
      one: 'Apagando 1 arquivo...',
      zero: 'Apagando...',
    );
    return '$_temp0';
  }

  @override
  String positionOfTotal(int current, int total) {
    return '$current de $total';
  }

  @override
  String get gallery => 'Galeria';

  @override
  String get allMedia => 'Todas as mídias';

  @override
  String yearsAgo(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: '$years anos atrás',
      one: '1 ano atrás',
      zero: 'Este ano',
    );
    return '$_temp0';
  }

  @override
  String get loadingFiles => 'Carregando arquivos...';

  @override
  String get reviewAgain => 'Revisar de novo';

  @override
  String get chooseAnotherPeriod => 'Escolher outro período';

  @override
  String get nothingLeft => 'Você não tem mais fotos nem vídeos.';

  @override
  String get reviewDone => 'Revisão concluída!';

  @override
  String get deleteNowOrContinue => 'Apagar agora ou continuar?';

  @override
  String get printsEmptyTitle => 'Nenhum print encontrado';

  @override
  String groupPrintCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString prints',
      one: '1 print',
      zero: 'Nenhum print',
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
  String get printsMarkAll => 'Marcar todos';

  @override
  String get printsUnmarkAll => 'Desmarcar';

  @override
  String printsDeleteButton(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Apagar $count prints · $size',
      one: 'Apagar 1 print · $size',
      zero: 'Nenhum print selecionado',
    );
    return '$_temp0';
  }

  @override
  String get ageLastWeek => 'Última semana';

  @override
  String get ageLastMonth => 'Último mês';

  @override
  String get ageLast3Months => 'Últimos 3 meses';

  @override
  String get ageLast6Months => 'Últimos 6 meses';

  @override
  String get ageOlderThan6Months => 'Mais de 6 meses';

  @override
  String get blurryTitle => 'Fotos borradas';

  @override
  String get blurryEmptyTitle => 'Nenhuma foto borrada encontrada';

  @override
  String get blurLevelHeavy => 'Muito borrada';

  @override
  String get blurLevelMedium => 'Borrada';

  @override
  String get blurLevelLight => 'Levemente borrada';

  @override
  String get blurryEmptySubtitle => 'Suas fotos estão nítidas!';

  @override
  String blurryCount(int count, String plus) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count$plus fotos borradas',
      one: '1$plus foto borrada',
      zero: 'Nenhuma foto borrada',
    );
    return '$_temp0';
  }

  @override
  String get blurryHint => 'Fotos com pouca nitidez';

  @override
  String get infoName => 'Nome';

  @override
  String get infoDate => 'Data';

  @override
  String get infoSize => 'Tamanho';

  @override
  String get infoCalculating => 'Calculando...';

  @override
  String get infoDimensions => 'Dimensões';

  @override
  String get infoDuration => 'Duração';

  @override
  String get infoType => 'Tipo';

  @override
  String get unknownTitle => 'Sem título';

  @override
  String get unknownDate => 'Data desconhecida';

  @override
  String shareError(String error) {
    return 'Erro ao compartilhar: $error';
  }

  @override
  String get markToDelete => 'Marcar para apagar';

  @override
  String get markedToDelete => 'Selecionada';

  @override
  String get notifChannelCleanup => 'Notificações de limpeza';

  @override
  String get notifChannelCleanupDescription =>
      'Avisos sobre limpeza e organização de fotos';

  @override
  String get notifChannelWeekly => 'Limpeza semanal';

  @override
  String get notifChannelWeeklyDescription =>
      'Lembretes semanais para limpar a galeria';

  @override
  String get notifChannelOnThisDayDescription =>
      'Lembretes diários de memórias';

  @override
  String get notifCleanupTitle => 'Hora de limpar!';

  @override
  String notifCleanupBody(String items, String size) {
    return '$items. Libere $size GB!';
  }

  @override
  String notifBlurryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos borradas',
      one: '1 foto borrada',
      zero: 'Nenhuma foto borrada',
    );
    return '$_temp0';
  }

  @override
  String notifDuplicatesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count duplicadas',
      one: '1 duplicada',
      zero: 'Nenhuma duplicada',
    );
    return '$_temp0';
  }

  @override
  String get notifStorageTitle => 'Galeria cheia!';

  @override
  String notifStorageBody(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'nenhuma foto',
    );
    return 'Você tem $_temp0. Libere $size GB.';
  }

  @override
  String notifMemoriesTitle(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Memórias de $years anos atrás',
      one: 'Memórias de 1 ano atrás',
      zero: 'Memórias deste dia',
    );
    return '$_temp0';
  }

  @override
  String notifMemoriesBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'nenhuma foto',
    );
    return 'Você tem $_temp0 para revisar';
  }

  @override
  String get notifOldPhotosTitle => 'Fotos antigas';

  @override
  String notifOldPhotosBody(int count, int year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'nenhuma foto',
    );
    return 'Você tem $_temp0 de $year que nunca foram organizadas';
  }

  @override
  String get notifWeeklyTitle => 'Que tal organizar a galeria?';

  @override
  String get notifWeeklyBody =>
      'Tem fotos esperando por uma limpeza. Dá uma olhada!';

  @override
  String get notifOnThisDayBody =>
      'Tem memórias de anos atrás esperando por você';

  @override
  String get limitTitle => 'Você já escolheu';

  @override
  String limitItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '1 item',
      zero: 'nenhum item',
    );
    return '$_temp0';
  }

  @override
  String limitBody(int limit) {
    return 'No grátis dá para apagar $limit itens por dia. Com o PRO você apaga tudo agora.';
  }

  @override
  String get limitUnlock => 'Liberar com o PRO';

  @override
  String limitDeleteOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Apagar só $count hoje',
      one: 'Apagar só 1 hoje',
      zero: 'Não apagar hoje',
    );
    return '$_temp0';
  }

  @override
  String get paywallClose => 'Fechar';

  @override
  String get paywallFreeable => 'para liberar';

  @override
  String get paywallCloud => 'no iCloud';

  @override
  String paywallCloudExtra(String size) {
    return '+ $size no iCloud';
  }

  @override
  String get paywallCopiesAndPrints => 'cópias e prints';

  @override
  String get paywallBenefitUnlimited => 'Apagar sem limite';

  @override
  String get paywallBenefitBatch => 'Apagar cópias e prints de uma vez';

  @override
  String get paywallBenefitVideos => 'Vídeos grandes em lote';

  @override
  String get paywallBestValue => 'MELHOR VALOR';

  @override
  String get paywallAnnual => 'Anual';

  @override
  String paywallAnnualPrice(String price) {
    return '$price por ano';
  }

  @override
  String get paywallWeekly => 'Semanal';

  @override
  String paywallWeeklyTrial(String price) {
    return '3 dias grátis, depois $price por semana';
  }

  @override
  String get paywallPerWeek => 'por semana';

  @override
  String get paywallContinue => 'Continuar';

  @override
  String paywallFooter(String store) {
    return 'Pagamento seguro pela $store · Cancele quando quiser';
  }

  @override
  String get paywallRestore => 'Restaurar compras';

  @override
  String get paywallTerms => 'Termos';

  @override
  String get paywallPrivacy => 'Privacidade';

  @override
  String get paywallUnavailable =>
      'A assinatura ainda não está disponível. Tente mais tarde.';

  @override
  String get paywallPurchaseFailed => 'Não foi possível concluir a compra.';

  @override
  String get paywallRestoreNone => 'Nenhuma assinatura encontrada.';

  @override
  String get paywallTitle => 'Pickfew PRO';
}
