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
    return 'Borrar ($count)';
  }

  @override
  String get scanError => 'Error al analizar las fotos';

  @override
  String get retry => 'Intentar de nuevo';

  @override
  String get emptyTitle => 'No se encontraron fotos duplicadas';

  @override
  String get emptySubtitle => 'Tus fotos están organizadas.';

  @override
  String get deleting => 'Borrando archivos';

  @override
  String deletedSnack(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos borrados',
      one: '1 archivo borrado',
    );
    return '$_temp0';
  }

  @override
  String get selectedFilesLabel => 'archivos seleccionados';

  @override
  String get summaryGroups => 'grupos';

  @override
  String get summaryDuplicates => 'duplicadas';

  @override
  String get summaryPhotos => 'fotos';

  @override
  String get phaseLoading => 'Cargando fotos';

  @override
  String get phaseGrouping => 'Comparando fotos';

  @override
  String get phaseHashing => 'Comparando imágenes';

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
      other: '$count seleccionadas',
      one: '1 seleccionada',
    );
    return '$_temp0';
  }

  @override
  String get keep => 'Conservar';

  @override
  String get deleteCopies => 'Borrar copias';

  @override
  String get copyLabel => 'Copia';

  @override
  String get largeVideosTitle => 'Videos grandes';

  @override
  String get allClean => 'Todo limpio por aquí';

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
  String get homeSectionReview => 'Revisar';

  @override
  String get homeMostSpace => 'Más espacio';

  @override
  String get homeAllClean => 'Todo limpio';

  @override
  String get homeReviewTitle => 'Revisar fotos una a una';

  @override
  String get homeReviewSubtitle => 'Conservar o archivar';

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
}
