// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Mamiro';

  @override
  String get navToday => 'Hoy';

  @override
  String get navMeds => 'Medicinas';

  @override
  String get navHistory => 'Historial';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get storageUnavailable =>
      'El almacenamiento no está disponible por ahora.';

  @override
  String get storageCorrupt => 'No se pudieron leer los datos guardados.';

  @override
  String get storageConstraint => 'No se pudo guardar ese cambio.';

  @override
  String get storageNotFound => 'Ese elemento ya no está disponible.';

  @override
  String get todayUnavailable => 'Hoy no está disponible por ahora.';

  @override
  String get cabinetUnavailable => 'El botiquín no está disponible por ahora.';

  @override
  String get historyUnavailable => 'El historial no está disponible por ahora.';

  @override
  String get settingsUnavailable =>
      'Los ajustes no están disponibles por ahora.';

  @override
  String get greetingMorning => 'Buenos días';

  @override
  String get greetingAfternoon => 'Buenas tardes';

  @override
  String get greetingEvening => 'Buenas noches';

  @override
  String todayInMinutes(int minutes) {
    return 'En $minutes min';
  }

  @override
  String todayInHours(int hours) {
    return 'En $hours h';
  }

  @override
  String todayInHoursMinutes(int hours, int minutes) {
    return 'En $hours h $minutes min';
  }

  @override
  String todayTakeGroup(int count) {
    return 'Tomar las $count';
  }

  @override
  String get todayTaken => 'Tomadas';

  @override
  String get todayPending => 'Pendientes';

  @override
  String get todayAllDone => 'Todo hecho por hoy';

  @override
  String todayWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tomas pendientes',
      one: '1 toma pendiente',
    );
    return '$_temp0';
  }

  @override
  String get sectionDueNow => 'Ahora';

  @override
  String get sectionNext => 'Próxima toma';

  @override
  String get sectionLater => 'Más tarde';

  @override
  String get sectionDone => 'Registradas';

  @override
  String get sectionRefill => 'Reponer pronto';

  @override
  String get takeAction => 'Tomar';

  @override
  String takeAll(int count) {
    return 'Tomar todas ($count)';
  }

  @override
  String get skipAction => 'Omitir';

  @override
  String get takeEarly => 'Tomar ahora';

  @override
  String get moreActions => 'Más acciones';

  @override
  String get statusMissed => 'Sin tomar';

  @override
  String statusSnoozedUntil(String time) {
    return 'Pospuesta hasta las $time';
  }

  @override
  String get statusTaken => 'Tomada';

  @override
  String get statusSkipped => 'Omitida';

  @override
  String get statusLater => 'Pendiente';

  @override
  String get statusDue => 'Ahora';

  @override
  String get statusSnoozed => 'Pospuesta';

  @override
  String doneTakenAt(String time) {
    return 'Tomada a las $time';
  }

  @override
  String get undo => 'Deshacer';

  @override
  String pillsLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Quedan $count',
      one: 'Queda 1',
    );
    return '$_temp0';
  }

  @override
  String get restock => 'Reponer';

  @override
  String get restockField => 'Pastillas que añades';

  @override
  String get restockConfirm => 'Añadir';

  @override
  String get cancel => 'Cancelar';

  @override
  String get emptyCabinetTitle => 'Tu primera medicina';

  @override
  String get emptyCabinetBody =>
      'Añádela al botiquín y Mimo te avisará cuando sea la hora.';

  @override
  String get addMedication => 'Añadir medicamento';

  @override
  String get addShort => 'Añadir';

  @override
  String get nothingToday => 'Nada programado para hoy.';

  @override
  String get alarmDoseDue => 'Hora de tu toma';

  @override
  String alarmTaken(String name) {
    return 'Ya tomé $name';
  }

  @override
  String alarmTime(String time) {
    return 'Tomas de las $time';
  }

  @override
  String alarmPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pendientes',
      one: '1 pendiente ahora',
    );
    return '$_temp0';
  }

  @override
  String alarmShow(int count) {
    return 'Ver las $count';
  }

  @override
  String alarmRecordGroup(int count) {
    return 'Registrar las $count juntas';
  }

  @override
  String alarmReview(int count) {
    return '¿Ya tomaste las $count?';
  }

  @override
  String get alarmReviewBody =>
      'Se marcarán como tomadas solo estas medicinas.';

  @override
  String alarmConfirm(int count) {
    return 'Confirmar las $count tomas';
  }

  @override
  String get alarmBack => 'Volver';

  @override
  String get alarmChoose => 'Elige una medicina';

  @override
  String get alarmChooseHelp => 'Toca una ficha para verla en la alarma.';

  @override
  String get alarmCurrent => 'Actual';

  @override
  String get alarmReminder => 'Toma pospuesta';

  @override
  String alarmOriginal(String time) {
    return 'Programada a las $time';
  }

  @override
  String alarmDeferred(String name, String time) {
    return '$name pospuesta hasta las $time';
  }

  @override
  String alarmGroupTitle(int count, String time) {
    return '$count tomas de las $time';
  }

  @override
  String get alarmTestStop => 'Finalizar prueba';

  @override
  String get alarmTestLabel => 'Alarma de prueba';

  @override
  String get alarmSampleDose => 'Dosis de ejemplo';

  @override
  String get alarmOnTime => 'Justo a tiempo';

  @override
  String alarmLateMinutes(int minutes) {
    return 'Programada hace $minutes min';
  }

  @override
  String alarmLateHours(int hours, int minutes) {
    return 'Programada hace $hours h $minutes min';
  }

  @override
  String alarmSnooze(int minutes) {
    return 'Posponer $minutes min';
  }

  @override
  String get snoozeShort => 'Posponer';

  @override
  String alarmNotificationTitle(String name) {
    return 'Hora de $name';
  }

  @override
  String get channelRingVibrate => 'Alarmas de tomas';

  @override
  String get channelRing => 'Alarmas de tomas (sin vibración)';

  @override
  String get channelVibrate => 'Alarmas de tomas (en silencio)';

  @override
  String get channelQuiet => 'Alarmas de tomas (en silencio, sin vibración)';

  @override
  String get channelDescription =>
      'Suena a la hora de cada toma hasta que la tomas, pospones u omites';

  @override
  String get alarmRenewalChannel => 'Renovación de recordatorios';

  @override
  String get alarmRenewalBody =>
      'Abre Mamiro para renovar tus próximos recordatorios.';

  @override
  String get testNotificationBody =>
      'Así sonará Mamiro a la hora de cada toma.';

  @override
  String get cabinetTitle => 'Botiquín';

  @override
  String cabinetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count medicamentos',
      one: '1 medicamento',
    );
    return '$_temp0';
  }

  @override
  String get cabinetSearch => 'Buscar medicamento';

  @override
  String get cabinetNoMatches => 'No se encontraron medicamentos';

  @override
  String get cabinetAll => 'Todos los medicamentos';

  @override
  String get cabinetOthers => 'Otros medicamentos';

  @override
  String get cabinetStockOk => 'No hay nada que reponer';

  @override
  String get cabinetSortAscending => 'Ordenar de A a Z';

  @override
  String get cabinetSortDescending => 'Ordenar de Z a A';

  @override
  String get cabinetEdit => 'Editar';

  @override
  String get cabinetFrequency => 'Frecuencia';

  @override
  String get cabinetQuantity => 'Cantidad';

  @override
  String get restockPositive => 'Introduce un número mayor que cero';

  @override
  String get everyDay => 'Todos los días';

  @override
  String get medicationPreview => 'Vista previa';

  @override
  String get editorSchedule => 'Horario';

  @override
  String get editorAppearance => 'Forma y color';

  @override
  String get editorColor => 'Color';

  @override
  String get editorExtras => 'Existencias y notas';

  @override
  String get editorOptional => 'Opcional';

  @override
  String get editorApply => 'Aplicar';

  @override
  String get editorSelectDays => 'Elige los días';

  @override
  String get editorAvailable => 'Disponibles';

  @override
  String get editorThreshold => 'Avisar al llegar a';

  @override
  String editorQuantity(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pastillas',
      one: '1 pastilla',
    );
    return '$_temp0';
  }

  @override
  String editorRefillAt(int count) {
    return 'Avisar al llegar a $count';
  }

  @override
  String get editorSave => 'Guardar medicamento';

  @override
  String get editorAddTitle => 'Nuevo medicamento';

  @override
  String get editorEditTitle => 'Editar medicamento';

  @override
  String get fieldName => 'Nombre';

  @override
  String get nameRequired => 'Ponle un nombre';

  @override
  String get fieldDosage => 'Dosis';

  @override
  String get dosageHint => '10 mg';

  @override
  String get dosageRequired => 'Añade la dosis';

  @override
  String get fieldNotes => 'Notas';

  @override
  String get notesHint => 'con el desayuno';

  @override
  String get sectionTimes => 'Horas';

  @override
  String get addTime => 'Añadir hora';

  @override
  String get timeHelp => 'Toca una hora para cambiarla.';

  @override
  String get timesRequired => 'Añade al menos una hora';

  @override
  String get sectionDays => 'Días';

  @override
  String get daysSpecific => 'Días concretos';

  @override
  String get daysRequired => 'Elige al menos un día';

  @override
  String get sectionInventory => 'Existencias';

  @override
  String get trackPills => 'Contar pastillas restantes';

  @override
  String get trackPillsHelp =>
      'Se descuenta una pastilla cada vez que registras una toma.';

  @override
  String get pillCount => 'Pastillas disponibles';

  @override
  String get countRequired => 'Indica cuántas tienes';

  @override
  String get thresholdField => 'Avisarme para reponer al llegar a';

  @override
  String get thresholdRequired => 'Indica el nivel de aviso';

  @override
  String get wholeNumber => 'Introduce un número entero';

  @override
  String get thresholdWarning =>
      'Ya estás en el nivel de reposición o por debajo.';

  @override
  String get sectionAppearance => 'Aspecto';

  @override
  String get shapeCapsule => 'Cápsula';

  @override
  String get shapeTablet => 'Comprimido';

  @override
  String get shapeSoftgel => 'Perla';

  @override
  String get colorSage => 'Salvia';

  @override
  String get colorMoss => 'Musgo';

  @override
  String get colorTerracotta => 'Terracota';

  @override
  String get colorClay => 'Arcilla';

  @override
  String get colorSand => 'Arena';

  @override
  String get colorSlate => 'Pizarra';

  @override
  String get colorInk => 'Tinta';

  @override
  String get colorBlush => 'Rosa';

  @override
  String get save => 'Guardar';

  @override
  String get deleteMedication => 'Eliminar medicamento';

  @override
  String get delete => 'Eliminar';

  @override
  String historyRange(String month, int first, int last) {
    return '$first – $last de $month';
  }

  @override
  String historyToday(String date) {
    return 'Hoy, $date';
  }

  @override
  String historyTakenCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tomadas',
      one: '1 tomada',
    );
    return '$_temp0';
  }

  @override
  String historySkippedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count omitidas',
      one: '1 omitida',
    );
    return '$_temp0';
  }

  @override
  String historyMissedCount(int count) {
    return '$count sin tomar';
  }

  @override
  String get historyTitle => 'Últimos 7 días';

  @override
  String historyTaken(int taken, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'tomadas',
      one: 'tomada',
    );
    return '$taken de $total $_temp0';
  }

  @override
  String get historyNoData => 'Aún no hay tomas que contar.';

  @override
  String get streakNone => 'Aún sin racha';

  @override
  String streakDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count días de racha',
      one: '1 día de racha',
    );
    return '$_temp0';
  }

  @override
  String get legendComplete => 'Todo tomado';

  @override
  String get legendMixed => 'Sin tomar u omitidas';

  @override
  String get legendPending => 'En curso';

  @override
  String get legendEmpty => 'Sin tomas';

  @override
  String get historyDayEmpty => 'No había tomas programadas.';

  @override
  String get sectionLog => 'Registro reciente';

  @override
  String get logEmpty =>
      'Aquí aparecerán las tomas, omisiones y aplazamientos.';

  @override
  String get today => 'Hoy';

  @override
  String get yesterday => 'Ayer';

  @override
  String logSkippedAt(String time) {
    return 'Omitida a las $time';
  }

  @override
  String logSnoozedAt(String time) {
    return 'Pospuesta a las $time';
  }

  @override
  String logScheduled(String time) {
    return 'programada a las $time';
  }

  @override
  String get settingsDevice => 'En este dispositivo';

  @override
  String get notificationsActive => 'Notificaciones activas';

  @override
  String get notificationsActiveShort => 'Avisos activos';

  @override
  String get enableNotifications => 'Activa los avisos';

  @override
  String get reviewAccess => 'Revisar';

  @override
  String get themePickerTitle => 'Tema de Mamiro';

  @override
  String get settingsTitle => 'Ajustes';

  @override
  String get settingsIntro => 'Mamiro puede avisarte con la app cerrada.';

  @override
  String get sectionAccess => 'Permisos de alarma';

  @override
  String get accessNotifications => 'Notificaciones';

  @override
  String get iosNotificationHelp =>
      'En Ajustes, busca Mamiro y activa las notificaciones.';

  @override
  String get accessNotificationsHelp =>
      'Para recibir alarmas con la app cerrada.';

  @override
  String get accessExact => 'Hora exacta';

  @override
  String get accessExactHelp => 'Sonar en el minuto exacto';

  @override
  String get accessFullScreen => 'Alarmas a pantalla completa';

  @override
  String get accessFullScreenHelp =>
      'Mostrar las alarmas sobre la pantalla de bloqueo';

  @override
  String get accessBannerFullScreen =>
      'Las alarmas no se abrirán a pantalla completa';

  @override
  String get allow => 'Permitir';

  @override
  String get open => 'Abrir';

  @override
  String get allowed => 'Permitido';

  @override
  String get sound => 'Sonido';

  @override
  String get vibration => 'Vibración';

  @override
  String get banners => 'Aviso de pendientes';

  @override
  String get bannersHelp => 'En la pantalla Hoy';

  @override
  String get sectionSnooze => 'Posponer alarma';

  @override
  String minutesShort(int minutes) {
    return '$minutes min';
  }

  @override
  String get sectionTest => 'Probar';

  @override
  String get testNow => 'Probar alarma ahora';

  @override
  String get testClosed => 'Probar con la app cerrada';

  @override
  String get testClosedHelp =>
      'Para probar con la app cerrada, cierra Mamiro antes de que pasen 10 segundos.';

  @override
  String testScheduled(String time) {
    return 'Alarma de prueba a las $time';
  }

  @override
  String get sectionAdvanced => 'Avanzado';

  @override
  String get restoreDemo => 'Restaurar botiquín de ejemplo';

  @override
  String get clearAll => 'Borrar todos los datos';

  @override
  String get demoRestored => 'Botiquín de ejemplo restaurado';

  @override
  String get cleared => 'Datos borrados';

  @override
  String get restoreTitle => '¿Reemplazar tus medicinas y tu historial?';

  @override
  String get restoreBody =>
      'El botiquín de ejemplo sustituirá tus medicinas y borrará tu historial de tomas. No se puede deshacer.';

  @override
  String get restoreConfirm => 'Reemplazar';

  @override
  String get clearTitle => '¿Borrar los datos de Mamiro?';

  @override
  String get clearBody =>
      'Se eliminarán todas las medicinas y su historial en Mamiro. Esta acción no se puede deshacer.';

  @override
  String get clearConfirm => 'Borrar todo';

  @override
  String get notFoundTitle => 'No encontramos esa pantalla.';

  @override
  String get notFoundBody => 'Puede que haya cambiado de sitio. Vuelve a Hoy.';

  @override
  String get goToday => 'Ir a Hoy';

  @override
  String get demoVitaminD3 => 'Vitamina D3';

  @override
  String get demoMagnesium => 'Magnesio';

  @override
  String get demoWithBreakfast => 'con el desayuno';

  @override
  String get demoSameTimes => 'siempre a la misma hora';

  @override
  String get demoBeforeBed => 'antes de dormir';

  @override
  String get sectionTheme => 'Tema';

  @override
  String get themeNightApricot => 'Azul noche y albaricoque';

  @override
  String get themeCobaltPeach => 'Cobalto y melocotón';

  @override
  String get themeTealCoral => 'Petróleo y coral';

  @override
  String get themePlumPeach => 'Ciruela y melocotón';

  @override
  String get themeDefault => 'Predeterminado';

  @override
  String undoTaken(String name) {
    return 'Tomada: $name';
  }

  @override
  String undoSkipped(String name) {
    return 'Omitida: $name';
  }

  @override
  String undoRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tomas registradas',
      one: '1 toma registrada',
    );
    return '$_temp0';
  }

  @override
  String lateTakeTitleOne(String name) {
    return '¿Cuándo tomaste $name?';
  }

  @override
  String lateTakeTitleMany(int count) {
    return '¿Cuándo tomaste estas $count tomas?';
  }

  @override
  String get lateTakeOther => 'Otra hora…';

  @override
  String lateTakeAdjusted(String time) {
    return 'Ajustada a las $time: debe estar entre la hora programada y ahora.';
  }

  @override
  String get accessBannerNotifications =>
      'Las alarmas no sonarán con la app cerrada';

  @override
  String get accessBannerExact => 'Las alarmas pueden sonar con retraso';

  @override
  String get accessBannerEnable => 'Activar';

  @override
  String get primerTitle => 'Para que Mamiro suene a tiempo';

  @override
  String get primerClosedApp =>
      'Las alarmas suenan a la hora de cada toma, aunque la app esté cerrada.';

  @override
  String get primerActions =>
      'Gestiona las tomas individuales desde la notificación. Para revisar un grupo, abre Mamiro.';

  @override
  String get primerLater => 'Puedes cambiarlo cuando quieras en Ajustes.';

  @override
  String get primerAllow => 'Permitir alarmas';

  @override
  String get primerNotNow => 'Ahora no';

  @override
  String earlyTakeTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Tomar $count tomas ahora?',
      one: '¿Tomar $name ahora?',
    );
    return '$_temp0';
  }

  @override
  String earlyTakeBody(String time) {
    return 'Está programada a las $time.';
  }

  @override
  String get welcomeTitle => 'Tus medicinas,\na su hora';

  @override
  String get welcomeBody =>
      'Organiza tus tomas y recibe un aviso cuando te toque la siguiente.';

  @override
  String get welcomePrivacy => 'Tus datos se quedan en tu teléfono';

  @override
  String get welcomeAdd => 'Añadir mi primera medicina';

  @override
  String get welcomeExplore => 'Explorar Mamiro';

  @override
  String get stepsWelcome => 'Te damos la bienvenida a Mamiro.';

  @override
  String get stepsCabinet => 'Tu botiquín';

  @override
  String get stepsStart => 'Empieza con tu primera medicina';

  @override
  String get stepsAddAction => 'Añadir medicina';

  @override
  String get stepsAdd => 'Añadir una medicina';

  @override
  String get stepsTitle => 'Primeros pasos';

  @override
  String stepsProgress(int count) {
    return '$count de 3';
  }

  @override
  String get stepsEnable => 'Activar notificaciones';

  @override
  String get stepsTest => 'Probar la alarma';

  @override
  String get stepsHide => 'Ocultar primeros pasos';

  @override
  String get stepsAction => 'Activar avisos';

  @override
  String get stepsDescription => 'Recibe avisos incluso con Mamiro cerrado.';

  @override
  String stepsReminder(String time) {
    return '¿Te avisamos a las $time?';
  }

  @override
  String get stepsReminders => '¿Te avisamos en cada toma?';

  @override
  String get stepsPermission =>
      'Permite las notificaciones para recibir tus recordatorios incluso con la app cerrada.';

  @override
  String get stepsAllow => 'Permitir notificaciones';

  @override
  String get stepsDone => 'Completado';

  @override
  String get restockTotal => 'Total al reponer';

  @override
  String addPills(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Añadir $count pastillas',
      one: 'Añadir 1 pastilla',
    );
    return '$_temp0';
  }

  @override
  String get increaseCount => 'Añadir una pastilla';

  @override
  String get decreaseCount => 'Restar una pastilla';

  @override
  String get doseTime => 'Hora de toma';

  @override
  String get recordDose => 'Registrar toma';

  @override
  String get lateTakeNow => 'Ahora';

  @override
  String get lateTakeOnTime => 'A su hora';

  @override
  String deleteTitle(String name) {
    return '¿Quitar $name?';
  }

  @override
  String get deleteBody =>
      'Dejará de aparecer en Hoy y sus alarmas se cancelarán. El historial se conserva.';

  @override
  String get retry => 'Reintentar';

  @override
  String get doseNotSaved => 'No se guardó';

  @override
  String get dosePending => 'Sigue pendiente.';

  @override
  String retryGroup(int count) {
    return 'Reintentar las $count';
  }

  @override
  String undoGroup(int count) {
    return 'Deshacer las $count';
  }
}
