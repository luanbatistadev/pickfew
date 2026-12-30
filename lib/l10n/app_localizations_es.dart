// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Pickfew';

  @override
  String get duplicatesTitle => 'Fotos duplicadas';

  @override
  String deleteSelected(int count) {
    return 'Eliminar ($count)';
  }

  @override
  String get retry => 'Intentar de nuevo';

  @override
  String get emptyTitle => 'No se encontraron fotos duplicadas';

  @override
  String get emptySubtitle => 'Tus fotos están organizadas.';

  @override
  String get deleting => 'Eliminando archivos';

  @override
  String deletedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos eliminados',
      one: '1 archivo eliminado',
      zero: 'Ningún archivo eliminado',
    );
    return '$_temp0';
  }

  @override
  String get summaryGroups => 'grupos';

  @override
  String get summaryDuplicates => 'duplicadas';

  @override
  String get summaryPhotos => 'fotos';

  @override
  String groupPhotoCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'Ninguna foto',
    );
    return '$_temp0';
  }

  @override
  String groupSelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionadas',
      one: '1 seleccionada',
      zero: 'Ninguna seleccionada',
    );
    return '$_temp0';
  }

  @override
  String get keep => 'Conservar';

  @override
  String get deleteCopies => 'Eliminar copias';

  @override
  String get copyLabel => 'Copia';

  @override
  String get largeVideosTitle => 'Videos grandes';

  @override
  String get allClean => 'Todo limpio por aquí';

  @override
  String get loadingFromICloud => 'Cargando desde iCloud';

  @override
  String get videoLoadFailed => 'No se pudo cargar el video';

  @override
  String get selectVideos => 'Selecciona videos';

  @override
  String videosSelectionLabel(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count videos',
      one: '1 video',
      zero: 'Ningún video',
    );
    return '$_temp0, $size';
  }

  @override
  String get homePro => 'PRO';

  @override
  String get homeDevicePhone => 'Teléfono';

  @override
  String homeStorageOf(String total) {
    return 'de $total';
  }

  @override
  String get homeLegendPhotos => 'Fotos';

  @override
  String get homeLegendVideos => 'Videos';

  @override
  String get homeLegendOther => 'Otros';

  @override
  String get homeFreeable => 'Puedes liberar';

  @override
  String homeFreeableCloudOnly(String cloud) {
    return '$cloud en iCloud';
  }

  @override
  String homeFreeableSplit(String iphone, String cloud) {
    return '$iphone en el iPhone · $cloud en iCloud';
  }

  @override
  String get homeScanGallery => 'Analizando tu galería';

  @override
  String homeScanGalleryCount(int done, int total) {
    final intl.NumberFormat doneNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String doneString = doneNumberFormat.format(done);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'Analizando tu galería · $doneString de $totalString';
  }

  @override
  String get homeScanPaused => 'En pausa para no calentar el iPhone';

  @override
  String get homeTip => 'Toca una categoría para liberar espacio';

  @override
  String get homeTipOk => 'OK';

  @override
  String get homeSectionClean => 'Limpiar';

  @override
  String get homeSectionOthers => 'Otras';

  @override
  String get homeSectionOnThisDay => 'Tal día como hoy';

  @override
  String onThisDayItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
      zero: 'Ningún elemento',
    );
    return '$_temp0';
  }

  @override
  String get homeSectionReview => 'Revisar';

  @override
  String get homeMostSpace => 'Más espacio';

  @override
  String get homeAllClean => 'Todo limpio';

  @override
  String get homeReviewTitle => 'Revisar fotos una a una';

  @override
  String get homeReviewSubtitle => 'Conservar o eliminar';

  @override
  String get categoryDuplicates => 'Duplicadas';

  @override
  String get categoryBlurry => 'Borrosas';

  @override
  String get categoryScreenshots => 'Capturas';

  @override
  String homePhotosSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'Ninguna foto',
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
      zero: 'Ningún video',
    );
    return '$_temp0 · $size';
  }

  @override
  String get permissionTitle => 'Acceso a las fotos';

  @override
  String get permissionBody =>
      'Pickfew mira tus fotos en el propio teléfono para encontrar lo que puedes liberar.';

  @override
  String get permissionAllow => 'Permitir acceso';

  @override
  String get permissionDeniedBody =>
      'El acceso a las fotos está desactivado. Actívalo en Ajustes para que Pickfew encuentre qué liberar.';

  @override
  String get permissionOpenSettings => 'Abrir Ajustes';

  @override
  String get homeStorageUnavailable => 'Almacenamiento no disponible';

  @override
  String get delete => 'Eliminar';

  @override
  String get cancel => 'Cancelar';

  @override
  String get continueLabel => 'Continuar';

  @override
  String get undo => 'Deshacer';

  @override
  String get select => 'Seleccionar';

  @override
  String get deselect => 'Deseleccionar';

  @override
  String estimatedSavings(String size) {
    return 'Libera ~$size';
  }

  @override
  String selectedFilesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos seleccionados',
      one: '1 archivo seleccionado',
      zero: 'Nada seleccionado',
    );
    return '$_temp0';
  }

  @override
  String selectedPhotosTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos seleccionadas',
      one: '1 foto seleccionada',
      zero: 'Ninguna foto seleccionada',
    );
    return '$_temp0';
  }

  @override
  String selectedPrintsTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capturas seleccionadas',
      one: '1 captura seleccionada',
      zero: 'Ninguna captura seleccionada',
    );
    return '$_temp0';
  }

  @override
  String deletedPhotosSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos eliminadas',
      one: '1 foto eliminada',
      zero: 'Ninguna foto eliminada',
    );
    return '$_temp0';
  }

  @override
  String deletedPrintsSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capturas eliminadas',
      one: '1 captura eliminada',
      zero: 'Ninguna captura eliminada',
    );
    return '$_temp0';
  }

  @override
  String keptFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos conservados',
      one: '1 archivo conservado',
      zero: 'Ningún archivo conservado',
    );
    return '$_temp0';
  }

  @override
  String filesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos',
      one: '1 archivo',
      zero: 'Ningún archivo',
    );
    return '$_temp0';
  }

  @override
  String filesToDelete(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos para eliminar',
      one: '1 archivo para eliminar',
      zero: 'Ningún archivo para eliminar',
    );
    return '$_temp0';
  }

  @override
  String deletingFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminando $count archivos...',
      one: 'Eliminando 1 archivo...',
      zero: 'Eliminando...',
    );
    return '$_temp0';
  }

  @override
  String positionOfTotal(int current, int total) {
    return '$current de $total';
  }

  @override
  String get gallery => 'Galería';

  @override
  String get allMedia => 'Todo el contenido';

  @override
  String yearsAgo(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Hace $years años',
      one: 'Hace 1 año',
      zero: 'Este año',
    );
    return '$_temp0';
  }

  @override
  String get loadingFiles => 'Cargando archivos...';

  @override
  String get reviewAgain => 'Revisar de nuevo';

  @override
  String get chooseAnotherPeriod => 'Elegir otro período';

  @override
  String get nothingLeft => 'Ya no tienes fotos ni videos.';

  @override
  String get reviewDone => '¡Revisión completada!';

  @override
  String get deleteNowOrContinue => '¿Eliminar ahora o seguir?';

  @override
  String get printsEmptyTitle => 'No se encontraron capturas';

  @override
  String groupPrintCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count capturas',
      one: '1 captura',
      zero: 'Ninguna captura',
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
  String get printsMarkAll => 'Marcar todas';

  @override
  String get printsUnmarkAll => 'Desmarcar';

  @override
  String printsDeleteButton(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Eliminar $count capturas · $size',
      one: 'Eliminar 1 captura · $size',
      zero: 'Ninguna captura seleccionada',
    );
    return '$_temp0';
  }

  @override
  String get ageLastWeek => 'Última semana';

  @override
  String get ageLastMonth => 'Último mes';

  @override
  String get ageLast3Months => 'Últimos 3 meses';

  @override
  String get ageLast6Months => 'Últimos 6 meses';

  @override
  String get ageOlderThan6Months => 'Más de 6 meses';

  @override
  String get blurryTitle => 'Fotos borrosas';

  @override
  String get blurryEmptyTitle => 'No se encontraron fotos borrosas';

  @override
  String get blurLevelHeavy => 'Muy borrosa';

  @override
  String get blurLevelMedium => 'Borrosa';

  @override
  String get blurLevelLight => 'Ligeramente borrosa';

  @override
  String get blurryEmptySubtitle => '¡Tus fotos se ven nítidas!';

  @override
  String blurryCount(int count, String plus) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count$plus fotos borrosas',
      one: '1$plus foto borrosa',
      zero: 'Ninguna foto borrosa',
    );
    return '$_temp0';
  }

  @override
  String get blurryHint => 'Fotos con poca nitidez';

  @override
  String get infoName => 'Nombre';

  @override
  String get infoDate => 'Fecha';

  @override
  String get infoSize => 'Tamaño';

  @override
  String get infoCalculating => 'Calculando...';

  @override
  String get infoDimensions => 'Dimensiones';

  @override
  String get infoDuration => 'Duración';

  @override
  String get infoType => 'Tipo';

  @override
  String get unknownTitle => 'Sin título';

  @override
  String get unknownDate => 'Fecha desconocida';

  @override
  String shareError(String error) {
    return 'No se pudo compartir: $error';
  }

  @override
  String get markToDelete => 'Marcar para eliminar';

  @override
  String get markedToDelete => 'Seleccionada';

  @override
  String get notifChannelCleanup => 'Notificaciones de limpieza';

  @override
  String get notifChannelCleanupDescription =>
      'Avisos sobre la limpieza y organización de fotos';

  @override
  String get notifChannelWeekly => 'Limpieza semanal';

  @override
  String get notifChannelWeeklyDescription =>
      'Recordatorios semanales para limpiar la galería';

  @override
  String get notifChannelOnThisDayDescription =>
      'Recordatorios diarios de recuerdos';

  @override
  String get notifCleanupTitle => '¡Hora de limpiar!';

  @override
  String notifCleanupBody(String items, String size) {
    return '$items. ¡Libera $size GB!';
  }

  @override
  String notifBlurryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos borrosas',
      one: '1 foto borrosa',
      zero: 'Ninguna foto borrosa',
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
      zero: 'Ninguna duplicada',
    );
    return '$_temp0';
  }

  @override
  String get notifStorageTitle => '¡Galería llena!';

  @override
  String notifStorageBody(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'ninguna foto',
    );
    return 'Tienes $_temp0. Libera $size GB.';
  }

  @override
  String notifMemoriesTitle(int years) {
    String _temp0 = intl.Intl.pluralLogic(
      years,
      locale: localeName,
      other: 'Recuerdos de hace $years años',
      one: 'Recuerdos de hace 1 año',
      zero: 'Recuerdos de este día',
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
      zero: 'ninguna foto',
    );
    return 'Tienes $_temp0 para revisar';
  }

  @override
  String get notifOldPhotosTitle => 'Fotos antiguas';

  @override
  String notifOldPhotosBody(int count, int year) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fotos',
      one: '1 foto',
      zero: 'ninguna foto',
    );
    return 'Tienes $_temp0 de $year que nunca se organizaron';
  }

  @override
  String get notifWeeklyTitle => '¿Organizamos la galería?';

  @override
  String get notifWeeklyBody =>
      'Hay fotos esperando una limpieza. ¡Échales un vistazo!';

  @override
  String get notifOnThisDayBody => 'Hay recuerdos de hace años esperándote';

  @override
  String get limitTitle => 'Ya elegiste';

  @override
  String limitItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count elementos',
      one: '1 elemento',
      zero: 'ningún elemento',
    );
    return '$_temp0';
  }

  @override
  String limitBody(int limit) {
    return 'Gratis puedes borrar $limit elementos por día. Con PRO borras todo ahora.';
  }

  @override
  String get limitUnlock => 'Desbloquear con PRO';

  @override
  String limitDeleteOnly(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Borrar solo $count hoy',
      one: 'Borrar solo 1 hoy',
      zero: 'No borrar hoy',
    );
    return '$_temp0';
  }

  @override
  String get paywallClose => 'Cerrar';

  @override
  String get paywallFreeable => 'para liberar';

  @override
  String get paywallCloud => 'en iCloud';

  @override
  String paywallCloudExtra(String size) {
    return '+ $size en iCloud';
  }

  @override
  String get paywallCopiesAndPrints => 'copias y capturas';

  @override
  String get paywallBenefitUnlimited => 'Borrar sin límite';

  @override
  String get paywallBenefitBatch => 'Borrar copias y capturas de una vez';

  @override
  String get paywallBenefitVideos => 'Videos grandes en lote';

  @override
  String get paywallBestValue => 'MEJOR VALOR';

  @override
  String get paywallAnnual => 'Anual';

  @override
  String paywallAnnualPrice(String price) {
    return '$price por año';
  }

  @override
  String get paywallWeekly => 'Semanal';

  @override
  String paywallWeeklyTrial(String price) {
    return '3 días gratis, luego $price por semana';
  }

  @override
  String get paywallPerWeek => 'por semana';

  @override
  String get paywallContinue => 'Continuar';

  @override
  String paywallFooter(String store) {
    return 'Pago seguro con $store · Cancela cuando quieras';
  }

  @override
  String get paywallRestore => 'Restaurar compras';

  @override
  String get paywallTerms => 'Términos';

  @override
  String get paywallPrivacy => 'Privacidad';

  @override
  String get paywallUnavailable =>
      'La suscripción aún no está disponible. Inténtalo más tarde.';

  @override
  String get paywallPurchaseFailed => 'No se pudo completar la compra.';

  @override
  String get paywallRestoreNone => 'No se encontró ninguna suscripción.';

  @override
  String get paywallTitle => 'Pickfew PRO';
}
