// GENERATED from build/spec.py. DO NOT EDIT. Owner: Manager.
// JSON keys are the Postgres column names (snake_case); Dart fields are camelCase.
import 'package:uuid/uuid.dart';
import '../enums.dart';
import '../entity.dart';

class UserSettings implements Entity {
  static const table = 'user_settings';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? displayName;
  final String locale;
  final String timezone;
  final String? city;
  final double? latitude;
  final double? longitude;
  final int prayerMethod;
  final ThemePref theme;
  final int weekStartDay;
  final int bedtimeAfterIshaMin;
  final int safetyMarginPct;
  final String? targetBedtime;
  final int bedtimeToleranceMin;
  final String? targetWakeTime;
  final int wakeToleranceMin;
  final PrayerName? bedtimePrayer;
  final int bedtimeOffsetMin;
  final PrayerName? wakePrayer;
  final int wakeOffsetMin;
  final int tripMarginMin;
  final Map<String, dynamic>? prayerSettings;
  final bool fieldMode;
  final Map<String, dynamic> fieldState;
  final Map<String, dynamic>? quran;
  const UserSettings({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    this.displayName,
    this.locale = 'ar',
    this.timezone = 'UTC',
    this.city,
    this.latitude,
    this.longitude,
    this.prayerMethod = 3,
    this.theme = ThemePref.system,
    this.weekStartDay = 6,
    this.bedtimeAfterIshaMin = 90,
    this.safetyMarginPct = 10,
    this.targetBedtime,
    this.bedtimeToleranceMin = 30,
    this.targetWakeTime,
    this.wakeToleranceMin = 30,
    this.bedtimePrayer,
    this.bedtimeOffsetMin = 0,
    this.wakePrayer,
    this.wakeOffsetMin = 0,
    this.tripMarginMin = 15,
    this.prayerSettings,
    this.fieldMode = false,
    this.fieldState = const {},
    this.quran,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory UserSettings.create({
    String? displayName,
    String locale = 'ar',
    String timezone = 'UTC',
    String? city,
    double? latitude,
    double? longitude,
    int prayerMethod = 3,
    ThemePref theme = ThemePref.system,
    int weekStartDay = 6,
    int bedtimeAfterIshaMin = 90,
    int safetyMarginPct = 10,
    String? targetBedtime,
    int bedtimeToleranceMin = 30,
    String? targetWakeTime,
    int wakeToleranceMin = 30,
    PrayerName? bedtimePrayer,
    int bedtimeOffsetMin = 0,
    PrayerName? wakePrayer,
    int wakeOffsetMin = 0,
    int tripMarginMin = 15,
    Map<String, dynamic>? prayerSettings,
    bool fieldMode = false,
    Map<String, dynamic> fieldState = const {},
    Map<String, dynamic>? quran,
  }) {
    final now = DateTime.now().toUtc();
    return UserSettings(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      displayName: displayName, locale: locale, timezone: timezone, city: city, latitude: latitude, longitude: longitude, prayerMethod: prayerMethod, theme: theme, weekStartDay: weekStartDay, bedtimeAfterIshaMin: bedtimeAfterIshaMin, safetyMarginPct: safetyMarginPct, targetBedtime: targetBedtime, bedtimeToleranceMin: bedtimeToleranceMin, targetWakeTime: targetWakeTime, wakeToleranceMin: wakeToleranceMin, bedtimePrayer: bedtimePrayer, bedtimeOffsetMin: bedtimeOffsetMin, wakePrayer: wakePrayer, wakeOffsetMin: wakeOffsetMin, tripMarginMin: tripMarginMin, prayerSettings: prayerSettings, fieldMode: fieldMode, fieldState: fieldState, quran: quran);
  }
  factory UserSettings.fromJson(Map<String, dynamic> j) => UserSettings(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    displayName: j['display_name'] as String?,
    locale: j['locale'] == null ? 'ar' : j['locale'] as String,
    timezone: j['timezone'] == null ? 'UTC' : j['timezone'] as String,
    city: j['city'] as String?,
    latitude: (j['latitude'] as num?)?.toDouble(),
    longitude: (j['longitude'] as num?)?.toDouble(),
    prayerMethod: j['prayer_method'] == null ? 3 : (j['prayer_method'] as num).toInt(),
    theme: j['theme'] == null ? ThemePref.system : ThemePref.fromWire(j['theme'] as String),
    weekStartDay: j['week_start_day'] == null ? 6 : (j['week_start_day'] as num).toInt(),
    bedtimeAfterIshaMin: j['bedtime_after_isha_min'] == null ? 90 : (j['bedtime_after_isha_min'] as num).toInt(),
    safetyMarginPct: j['safety_margin_pct'] == null ? 10 : (j['safety_margin_pct'] as num).toInt(),
    targetBedtime: j['target_bedtime'] as String?,
    bedtimeToleranceMin: j['bedtime_tolerance_min'] == null ? 30 : (j['bedtime_tolerance_min'] as num).toInt(),
    targetWakeTime: j['target_wake_time'] as String?,
    wakeToleranceMin: j['wake_tolerance_min'] == null ? 30 : (j['wake_tolerance_min'] as num).toInt(),
    bedtimePrayer: j['bedtime_prayer'] == null ? null : PrayerName.fromWire(j['bedtime_prayer'] as String),
    bedtimeOffsetMin: j['bedtime_offset_min'] == null ? 0 : (j['bedtime_offset_min'] as num).toInt(),
    wakePrayer: j['wake_prayer'] == null ? null : PrayerName.fromWire(j['wake_prayer'] as String),
    wakeOffsetMin: j['wake_offset_min'] == null ? 0 : (j['wake_offset_min'] as num).toInt(),
    tripMarginMin: j['trip_margin_min'] == null ? 15 : (j['trip_margin_min'] as num).toInt(),
    prayerSettings: j['prayer_settings'] == null ? null : Map<String, dynamic>.from(j['prayer_settings'] as Map),
    fieldMode: j['field_mode'] == null ? false : j['field_mode'] as bool,
    fieldState: j['field_state'] == null ? const {} : Map<String, dynamic>.from((j['field_state'] as Map?) ?? const {}),
    quran: j['quran'] == null ? null : Map<String, dynamic>.from(j['quran'] as Map),
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'display_name': displayName,
    'locale': locale,
    'timezone': timezone,
    'city': city,
    'latitude': latitude,
    'longitude': longitude,
    'prayer_method': prayerMethod,
    'theme': theme.wire,
    'week_start_day': weekStartDay,
    'bedtime_after_isha_min': bedtimeAfterIshaMin,
    'safety_margin_pct': safetyMarginPct,
    'target_bedtime': targetBedtime,
    'bedtime_tolerance_min': bedtimeToleranceMin,
    'target_wake_time': targetWakeTime,
    'wake_tolerance_min': wakeToleranceMin,
    'bedtime_prayer': bedtimePrayer?.wire,
    'bedtime_offset_min': bedtimeOffsetMin,
    'wake_prayer': wakePrayer?.wire,
    'wake_offset_min': wakeOffsetMin,
    'trip_margin_min': tripMarginMin,
    'prayer_settings': prayerSettings,
    'field_mode': fieldMode,
    'field_state': fieldState,
    'quran': quran,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  UserSettings copyWithJson(Map<String, dynamic> patch) => UserSettings.fromJson({...toJson(), ...patch});
}

class Place implements Entity {
  static const table = 'places';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String name;
  final PlaceKind kind;
  final double latitude;
  final double longitude;
  final int radiusM;
  final String? note;
  final String? prayerVenue;
  const Place({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.name,
    this.kind = PlaceKind.other,
    required this.latitude,
    required this.longitude,
    this.radiusM = 150,
    this.note,
    this.prayerVenue,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Place.create({
    required String name,
    PlaceKind kind = PlaceKind.other,
    required double latitude,
    required double longitude,
    int radiusM = 150,
    String? note,
    String? prayerVenue,
  }) {
    final now = DateTime.now().toUtc();
    return Place(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      name: name, kind: kind, latitude: latitude, longitude: longitude, radiusM: radiusM, note: note, prayerVenue: prayerVenue);
  }
  factory Place.fromJson(Map<String, dynamic> j) => Place(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    name: j['name'] as String,
    kind: j['kind'] == null ? PlaceKind.other : PlaceKind.fromWire(j['kind'] as String),
    latitude: (j['latitude'] as num).toDouble(),
    longitude: (j['longitude'] as num).toDouble(),
    radiusM: j['radius_m'] == null ? 150 : (j['radius_m'] as num).toInt(),
    note: j['note'] as String?,
    prayerVenue: j['prayer_venue'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'name': name,
    'kind': kind.wire,
    'latitude': latitude,
    'longitude': longitude,
    'radius_m': radiusM,
    'note': note,
    'prayer_venue': prayerVenue,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Place copyWithJson(Map<String, dynamic> patch) => Place.fromJson({...toJson(), ...patch});
}

class Goal implements Entity {
  static const table = 'goals';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String title;
  final GoalDomain domain;
  final int weeklyTargetMin;
  final String? color;
  final bool active;
  final String unit;
  final int weeklyTargetPages;
  const Goal({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.title,
    this.domain = GoalDomain.other,
    this.weeklyTargetMin = 0,
    this.color,
    this.active = true,
    this.unit = 'minutes',
    this.weeklyTargetPages = 0,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Goal.create({
    required String title,
    GoalDomain domain = GoalDomain.other,
    int weeklyTargetMin = 0,
    String? color,
    bool active = true,
    String unit = 'minutes',
    int weeklyTargetPages = 0,
  }) {
    final now = DateTime.now().toUtc();
    return Goal(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      title: title, domain: domain, weeklyTargetMin: weeklyTargetMin, color: color, active: active, unit: unit, weeklyTargetPages: weeklyTargetPages);
  }
  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    title: j['title'] as String,
    domain: j['domain'] == null ? GoalDomain.other : GoalDomain.fromWire(j['domain'] as String),
    weeklyTargetMin: j['weekly_target_min'] == null ? 0 : (j['weekly_target_min'] as num).toInt(),
    color: j['color'] as String?,
    active: j['active'] == null ? true : j['active'] as bool,
    unit: j['unit'] == null ? 'minutes' : j['unit'] as String,
    weeklyTargetPages: j['weekly_target_pages'] == null ? 0 : (j['weekly_target_pages'] as num).toInt(),
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'title': title,
    'domain': domain.wire,
    'weekly_target_min': weeklyTargetMin,
    'color': color,
    'active': active,
    'unit': unit,
    'weekly_target_pages': weeklyTargetPages,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Goal copyWithJson(Map<String, dynamic> patch) => Goal.fromJson({...toJson(), ...patch});
}

class Routine implements Entity {
  static const table = 'routines';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String title;
  final BlockKind kind;
  final int dayOfWeek;
  final int sortOrder;
  final StartMode startMode;
  final String? startTime;
  final PrayerName? startPrayer;
  final int startOffsetMin;
  final EndMode endMode;
  final String? endTime;
  final PrayerName? endPrayer;
  final int endOffsetMin;
  final int? durationMin;
  final String? placeId;
  final String? companionGoalId;
  final String? color;
  final bool active;
  final int? daysMask;
  final Map<String, dynamic> dayOverrides;
  final String? fromPlaceId;
  final String? toPlaceId;
  final int? marginMin;
  final bool learn;
  final String? anchorRoutineId;
  final String? anchorSide;
  const Routine({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.title,
    this.kind = BlockKind.other,
    required this.dayOfWeek,
    this.sortOrder = 0,
    this.startMode = StartMode.fixed,
    this.startTime,
    this.startPrayer,
    this.startOffsetMin = 0,
    this.endMode = EndMode.fixed,
    this.endTime,
    this.endPrayer,
    this.endOffsetMin = 0,
    this.durationMin,
    this.placeId,
    this.companionGoalId,
    this.color,
    this.active = true,
    this.daysMask,
    this.dayOverrides = const {},
    this.fromPlaceId,
    this.toPlaceId,
    this.marginMin,
    this.learn = true,
    this.anchorRoutineId,
    this.anchorSide,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Routine.create({
    required String title,
    BlockKind kind = BlockKind.other,
    required int dayOfWeek,
    int sortOrder = 0,
    StartMode startMode = StartMode.fixed,
    String? startTime,
    PrayerName? startPrayer,
    int startOffsetMin = 0,
    EndMode endMode = EndMode.fixed,
    String? endTime,
    PrayerName? endPrayer,
    int endOffsetMin = 0,
    int? durationMin,
    String? placeId,
    String? companionGoalId,
    String? color,
    bool active = true,
    int? daysMask,
    Map<String, dynamic> dayOverrides = const {},
    String? fromPlaceId,
    String? toPlaceId,
    int? marginMin,
    bool learn = true,
    String? anchorRoutineId,
    String? anchorSide,
  }) {
    final now = DateTime.now().toUtc();
    return Routine(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      title: title, kind: kind, dayOfWeek: dayOfWeek, sortOrder: sortOrder, startMode: startMode, startTime: startTime, startPrayer: startPrayer, startOffsetMin: startOffsetMin, endMode: endMode, endTime: endTime, endPrayer: endPrayer, endOffsetMin: endOffsetMin, durationMin: durationMin, placeId: placeId, companionGoalId: companionGoalId, color: color, active: active, daysMask: daysMask, dayOverrides: dayOverrides, fromPlaceId: fromPlaceId, toPlaceId: toPlaceId, marginMin: marginMin, learn: learn, anchorRoutineId: anchorRoutineId, anchorSide: anchorSide);
  }
  factory Routine.fromJson(Map<String, dynamic> j) => Routine(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    title: j['title'] as String,
    kind: j['kind'] == null ? BlockKind.other : BlockKind.fromWire(j['kind'] as String),
    dayOfWeek: (j['day_of_week'] as num).toInt(),
    sortOrder: j['sort_order'] == null ? 0 : (j['sort_order'] as num).toInt(),
    startMode: j['start_mode'] == null ? StartMode.fixed : StartMode.fromWire(j['start_mode'] as String),
    startTime: j['start_time'] as String?,
    startPrayer: j['start_prayer'] == null ? null : PrayerName.fromWire(j['start_prayer'] as String),
    startOffsetMin: j['start_offset_min'] == null ? 0 : (j['start_offset_min'] as num).toInt(),
    endMode: j['end_mode'] == null ? EndMode.fixed : EndMode.fromWire(j['end_mode'] as String),
    endTime: j['end_time'] as String?,
    endPrayer: j['end_prayer'] == null ? null : PrayerName.fromWire(j['end_prayer'] as String),
    endOffsetMin: j['end_offset_min'] == null ? 0 : (j['end_offset_min'] as num).toInt(),
    durationMin: (j['duration_min'] as num?)?.toInt(),
    placeId: j['place_id'] as String?,
    companionGoalId: j['companion_goal_id'] as String?,
    color: j['color'] as String?,
    active: j['active'] == null ? true : j['active'] as bool,
    daysMask: (j['days_mask'] as num?)?.toInt(),
    dayOverrides: j['day_overrides'] == null ? const {} : Map<String, dynamic>.from((j['day_overrides'] as Map?) ?? const {}),
    fromPlaceId: j['from_place_id'] as String?,
    toPlaceId: j['to_place_id'] as String?,
    marginMin: (j['margin_min'] as num?)?.toInt(),
    learn: j['learn'] == null ? true : j['learn'] as bool,
    anchorRoutineId: j['anchor_routine_id'] as String?,
    anchorSide: j['anchor_side'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'title': title,
    'kind': kind.wire,
    'day_of_week': dayOfWeek,
    'sort_order': sortOrder,
    'start_mode': startMode.wire,
    'start_time': startTime,
    'start_prayer': startPrayer?.wire,
    'start_offset_min': startOffsetMin,
    'end_mode': endMode.wire,
    'end_time': endTime,
    'end_prayer': endPrayer?.wire,
    'end_offset_min': endOffsetMin,
    'duration_min': durationMin,
    'place_id': placeId,
    'companion_goal_id': companionGoalId,
    'color': color,
    'active': active,
    'days_mask': daysMask,
    'day_overrides': dayOverrides,
    'from_place_id': fromPlaceId,
    'to_place_id': toPlaceId,
    'margin_min': marginMin,
    'learn': learn,
    'anchor_routine_id': anchorRoutineId,
    'anchor_side': anchorSide,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Routine copyWithJson(Map<String, dynamic> patch) => Routine.fromJson({...toJson(), ...patch});
}

class CalEvent implements Entity {
  static const table = 'events';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String title;
  final BlockKind kind;
  final DateTime startsAt;
  final DateTime endsAt;
  final EventStatus status;
  final String? placeId;
  final String? routineId;
  final String? notes;
  final bool isException;
  final PrayerName? anchorPrayer;
  final int anchorOffsetMin;
  final DateTime? actualStartAt;
  final DateTime? actualEndAt;
  final String? fromPlaceId;
  final String? toPlaceId;
  const CalEvent({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.title,
    this.kind = BlockKind.other,
    required this.startsAt,
    required this.endsAt,
    this.status = EventStatus.planned,
    this.placeId,
    this.routineId,
    this.notes,
    this.isException = false,
    this.anchorPrayer,
    this.anchorOffsetMin = 0,
    this.actualStartAt,
    this.actualEndAt,
    this.fromPlaceId,
    this.toPlaceId,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory CalEvent.create({
    required String title,
    BlockKind kind = BlockKind.other,
    required DateTime startsAt,
    required DateTime endsAt,
    EventStatus status = EventStatus.planned,
    String? placeId,
    String? routineId,
    String? notes,
    bool isException = false,
    PrayerName? anchorPrayer,
    int anchorOffsetMin = 0,
    DateTime? actualStartAt,
    DateTime? actualEndAt,
    String? fromPlaceId,
    String? toPlaceId,
  }) {
    final now = DateTime.now().toUtc();
    return CalEvent(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      title: title, kind: kind, startsAt: startsAt, endsAt: endsAt, status: status, placeId: placeId, routineId: routineId, notes: notes, isException: isException, anchorPrayer: anchorPrayer, anchorOffsetMin: anchorOffsetMin, actualStartAt: actualStartAt, actualEndAt: actualEndAt, fromPlaceId: fromPlaceId, toPlaceId: toPlaceId);
  }
  factory CalEvent.fromJson(Map<String, dynamic> j) => CalEvent(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    title: j['title'] as String,
    kind: j['kind'] == null ? BlockKind.other : BlockKind.fromWire(j['kind'] as String),
    startsAt: DateTime.parse(j['starts_at'] as String).toUtc(),
    endsAt: DateTime.parse(j['ends_at'] as String).toUtc(),
    status: j['status'] == null ? EventStatus.planned : EventStatus.fromWire(j['status'] as String),
    placeId: j['place_id'] as String?,
    routineId: j['routine_id'] as String?,
    notes: j['notes'] as String?,
    isException: j['is_exception'] == null ? false : j['is_exception'] as bool,
    anchorPrayer: j['anchor_prayer'] == null ? null : PrayerName.fromWire(j['anchor_prayer'] as String),
    anchorOffsetMin: j['anchor_offset_min'] == null ? 0 : (j['anchor_offset_min'] as num).toInt(),
    actualStartAt: j['actual_start_at'] == null ? null : DateTime.parse(j['actual_start_at'] as String).toUtc(),
    actualEndAt: j['actual_end_at'] == null ? null : DateTime.parse(j['actual_end_at'] as String).toUtc(),
    fromPlaceId: j['from_place_id'] as String?,
    toPlaceId: j['to_place_id'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'title': title,
    'kind': kind.wire,
    'starts_at': startsAt.toUtc().toIso8601String(),
    'ends_at': endsAt.toUtc().toIso8601String(),
    'status': status.wire,
    'place_id': placeId,
    'routine_id': routineId,
    'notes': notes,
    'is_exception': isException,
    'anchor_prayer': anchorPrayer?.wire,
    'anchor_offset_min': anchorOffsetMin,
    'actual_start_at': actualStartAt?.toUtc().toIso8601String(),
    'actual_end_at': actualEndAt?.toUtc().toIso8601String(),
    'from_place_id': fromPlaceId,
    'to_place_id': toPlaceId,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  CalEvent copyWithJson(Map<String, dynamic> patch) => CalEvent.fromJson({...toJson(), ...patch});
}

class Trip implements Entity {
  static const table = 'trips';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? fromPlaceId;
  final String? toPlaceId;
  final DateTime startedAt;
  final DateTime? endedAt;
  final int? durationMin;
  final int? distanceM;
  final TripSource source;
  final String? notes;
  const Trip({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    this.fromPlaceId,
    this.toPlaceId,
    required this.startedAt,
    this.endedAt,
    this.durationMin,
    this.distanceM,
    this.source = TripSource.manual,
    this.notes,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Trip.create({
    String? fromPlaceId,
    String? toPlaceId,
    required DateTime startedAt,
    DateTime? endedAt,
    int? durationMin,
    int? distanceM,
    TripSource source = TripSource.manual,
    String? notes,
  }) {
    final now = DateTime.now().toUtc();
    return Trip(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      fromPlaceId: fromPlaceId, toPlaceId: toPlaceId, startedAt: startedAt, endedAt: endedAt, durationMin: durationMin, distanceM: distanceM, source: source, notes: notes);
  }
  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    fromPlaceId: j['from_place_id'] as String?,
    toPlaceId: j['to_place_id'] as String?,
    startedAt: DateTime.parse(j['started_at'] as String).toUtc(),
    endedAt: j['ended_at'] == null ? null : DateTime.parse(j['ended_at'] as String).toUtc(),
    durationMin: (j['duration_min'] as num?)?.toInt(),
    distanceM: (j['distance_m'] as num?)?.toInt(),
    source: j['source'] == null ? TripSource.manual : TripSource.fromWire(j['source'] as String),
    notes: j['notes'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'from_place_id': fromPlaceId,
    'to_place_id': toPlaceId,
    'started_at': startedAt.toUtc().toIso8601String(),
    'ended_at': endedAt?.toUtc().toIso8601String(),
    'duration_min': durationMin,
    'distance_m': distanceM,
    'source': source.wire,
    'notes': notes,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Trip copyWithJson(Map<String, dynamic> patch) => Trip.fromJson({...toJson(), ...patch});
}

class SleepLog implements Entity {
  static const table = 'sleep_logs';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final DateTime sleepStart;
  final DateTime sleepEnd;
  final SleepSource source;
  final int? quality;
  final String? notes;
  const SleepLog({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.sleepStart,
    required this.sleepEnd,
    this.source = SleepSource.manual,
    this.quality,
    this.notes,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory SleepLog.create({
    required DateTime sleepStart,
    required DateTime sleepEnd,
    SleepSource source = SleepSource.manual,
    int? quality,
    String? notes,
  }) {
    final now = DateTime.now().toUtc();
    return SleepLog(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      sleepStart: sleepStart, sleepEnd: sleepEnd, source: source, quality: quality, notes: notes);
  }
  factory SleepLog.fromJson(Map<String, dynamic> j) => SleepLog(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    sleepStart: DateTime.parse(j['sleep_start'] as String).toUtc(),
    sleepEnd: DateTime.parse(j['sleep_end'] as String).toUtc(),
    source: j['source'] == null ? SleepSource.manual : SleepSource.fromWire(j['source'] as String),
    quality: (j['quality'] as num?)?.toInt(),
    notes: j['notes'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'sleep_start': sleepStart.toUtc().toIso8601String(),
    'sleep_end': sleepEnd.toUtc().toIso8601String(),
    'source': source.wire,
    'quality': quality,
    'notes': notes,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  SleepLog copyWithJson(Map<String, dynamic> patch) => SleepLog.fromJson({...toJson(), ...patch});
}

class Activity implements Entity {
  static const table = 'activities';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? goalId;
  final String title;
  final GoalDomain domain;
  final DateTime startedAt;
  final int durationMin;
  final ActivityStatus status;
  final String? eventId;
  final String? notes;
  final int? pages;
  const Activity({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    this.goalId,
    required this.title,
    this.domain = GoalDomain.other,
    required this.startedAt,
    this.durationMin = 0,
    this.status = ActivityStatus.done,
    this.eventId,
    this.notes,
    this.pages,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Activity.create({
    String? goalId,
    required String title,
    GoalDomain domain = GoalDomain.other,
    required DateTime startedAt,
    int durationMin = 0,
    ActivityStatus status = ActivityStatus.done,
    String? eventId,
    String? notes,
    int? pages,
  }) {
    final now = DateTime.now().toUtc();
    return Activity(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      goalId: goalId, title: title, domain: domain, startedAt: startedAt, durationMin: durationMin, status: status, eventId: eventId, notes: notes, pages: pages);
  }
  factory Activity.fromJson(Map<String, dynamic> j) => Activity(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    goalId: j['goal_id'] as String?,
    title: j['title'] as String,
    domain: j['domain'] == null ? GoalDomain.other : GoalDomain.fromWire(j['domain'] as String),
    startedAt: DateTime.parse(j['started_at'] as String).toUtc(),
    durationMin: j['duration_min'] == null ? 0 : (j['duration_min'] as num).toInt(),
    status: j['status'] == null ? ActivityStatus.done : ActivityStatus.fromWire(j['status'] as String),
    eventId: j['event_id'] as String?,
    notes: j['notes'] as String?,
    pages: (j['pages'] as num?)?.toInt(),
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'goal_id': goalId,
    'title': title,
    'domain': domain.wire,
    'started_at': startedAt.toUtc().toIso8601String(),
    'duration_min': durationMin,
    'status': status.wire,
    'event_id': eventId,
    'notes': notes,
    'pages': pages,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Activity copyWithJson(Map<String, dynamic> patch) => Activity.fromJson({...toJson(), ...patch});
}

class JournalEntry implements Entity {
  static const table = 'journal_entries';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String entryDate;
  final String body;
  final int? mood;
  final int? energy;
  final String? audioPath;
  const JournalEntry({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.entryDate,
    this.body = '',
    this.mood,
    this.energy,
    this.audioPath,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory JournalEntry.create({
    required String entryDate,
    String body = '',
    int? mood,
    int? energy,
    String? audioPath,
  }) {
    final now = DateTime.now().toUtc();
    return JournalEntry(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      entryDate: entryDate, body: body, mood: mood, energy: energy, audioPath: audioPath);
  }
  factory JournalEntry.fromJson(Map<String, dynamic> j) => JournalEntry(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    entryDate: j['entry_date'] as String,
    body: j['body'] == null ? '' : j['body'] as String,
    mood: (j['mood'] as num?)?.toInt(),
    energy: (j['energy'] as num?)?.toInt(),
    audioPath: j['audio_path'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'entry_date': entryDate,
    'body': body,
    'mood': mood,
    'energy': energy,
    'audio_path': audioPath,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  JournalEntry copyWithJson(Map<String, dynamic> patch) => JournalEntry.fromJson({...toJson(), ...patch});
}

class Idea implements Entity {
  static const table = 'ideas';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String title;
  final String? body;
  final IdeaKind kind;
  final IdeaStatus status;
  final int priority;
  final List<String> tags;
  final IdeaSource source;
  final DateTime? remindAt;
  final String? linkUrl;
  final Map<String, dynamic> meta;
  final bool pinned;
  final PrayerName? remindPrayer;
  final int remindOffsetMin;
  final String? remindDate;
  final List<int> remindBeforeMin;
  final String? groupName;
  const Idea({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.title,
    this.body,
    this.kind = IdeaKind.other,
    this.status = IdeaStatus.inbox,
    this.priority = 0,
    this.tags = const [],
    this.source = IdeaSource.typed,
    this.remindAt,
    this.linkUrl,
    this.meta = const {},
    this.pinned = false,
    this.remindPrayer,
    this.remindOffsetMin = 0,
    this.remindDate,
    this.remindBeforeMin = const [],
    this.groupName,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Idea.create({
    required String title,
    String? body,
    IdeaKind kind = IdeaKind.other,
    IdeaStatus status = IdeaStatus.inbox,
    int priority = 0,
    List<String> tags = const [],
    IdeaSource source = IdeaSource.typed,
    DateTime? remindAt,
    String? linkUrl,
    Map<String, dynamic> meta = const {},
    bool pinned = false,
    PrayerName? remindPrayer,
    int remindOffsetMin = 0,
    String? remindDate,
    List<int> remindBeforeMin = const [],
    String? groupName,
  }) {
    final now = DateTime.now().toUtc();
    return Idea(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      title: title, body: body, kind: kind, status: status, priority: priority, tags: tags, source: source, remindAt: remindAt, linkUrl: linkUrl, meta: meta, pinned: pinned, remindPrayer: remindPrayer, remindOffsetMin: remindOffsetMin, remindDate: remindDate, remindBeforeMin: remindBeforeMin, groupName: groupName);
  }
  factory Idea.fromJson(Map<String, dynamic> j) => Idea(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    title: j['title'] as String,
    body: j['body'] as String?,
    kind: j['kind'] == null ? IdeaKind.other : IdeaKind.fromWire(j['kind'] as String),
    status: j['status'] == null ? IdeaStatus.inbox : IdeaStatus.fromWire(j['status'] as String),
    priority: j['priority'] == null ? 0 : (j['priority'] as num).toInt(),
    tags: j['tags'] == null ? const [] : ((j['tags'] as List?) ?? const []).map((e) => e as String).toList(),
    source: j['source'] == null ? IdeaSource.typed : IdeaSource.fromWire(j['source'] as String),
    remindAt: j['remind_at'] == null ? null : DateTime.parse(j['remind_at'] as String).toUtc(),
    linkUrl: j['link_url'] as String?,
    meta: j['meta'] == null ? const {} : Map<String, dynamic>.from((j['meta'] as Map?) ?? const {}),
    pinned: j['pinned'] == null ? false : j['pinned'] as bool,
    remindPrayer: j['remind_prayer'] == null ? null : PrayerName.fromWire(j['remind_prayer'] as String),
    remindOffsetMin: j['remind_offset_min'] == null ? 0 : (j['remind_offset_min'] as num).toInt(),
    remindDate: j['remind_date'] as String?,
    remindBeforeMin: j['remind_before_min'] == null ? const [] : ((j['remind_before_min'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
    groupName: j['group_name'] as String?,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'title': title,
    'body': body,
    'kind': kind.wire,
    'status': status.wire,
    'priority': priority,
    'tags': tags,
    'source': source.wire,
    'remind_at': remindAt?.toUtc().toIso8601String(),
    'link_url': linkUrl,
    'meta': meta,
    'pinned': pinned,
    'remind_prayer': remindPrayer?.wire,
    'remind_offset_min': remindOffsetMin,
    'remind_date': remindDate,
    'remind_before_min': remindBeforeMin,
    'group_name': groupName,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Idea copyWithJson(Map<String, dynamic> patch) => Idea.fromJson({...toJson(), ...patch});
}

class PrayerDay implements Entity {
  static const table = 'prayer_cache';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String date;
  final double latitude;
  final double longitude;
  final int method;
  final String fajr;
  final String sunrise;
  final String dhuhr;
  final String asr;
  final String maghrib;
  final String isha;
  const PrayerDay({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.date,
    required this.latitude,
    required this.longitude,
    required this.method,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory PrayerDay.create({
    required String date,
    required double latitude,
    required double longitude,
    required int method,
    required String fajr,
    required String sunrise,
    required String dhuhr,
    required String asr,
    required String maghrib,
    required String isha,
  }) {
    final now = DateTime.now().toUtc();
    return PrayerDay(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      date: date, latitude: latitude, longitude: longitude, method: method, fajr: fajr, sunrise: sunrise, dhuhr: dhuhr, asr: asr, maghrib: maghrib, isha: isha);
  }
  factory PrayerDay.fromJson(Map<String, dynamic> j) => PrayerDay(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    date: j['date'] as String,
    latitude: (j['latitude'] as num).toDouble(),
    longitude: (j['longitude'] as num).toDouble(),
    method: (j['method'] as num).toInt(),
    fajr: j['fajr'] as String,
    sunrise: j['sunrise'] as String,
    dhuhr: j['dhuhr'] as String,
    asr: j['asr'] as String,
    maghrib: j['maghrib'] as String,
    isha: j['isha'] as String,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'date': date,
    'latitude': latitude,
    'longitude': longitude,
    'method': method,
    'fajr': fajr,
    'sunrise': sunrise,
    'dhuhr': dhuhr,
    'asr': asr,
    'maghrib': maghrib,
    'isha': isha,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  PrayerDay copyWithJson(Map<String, dynamic> patch) => PrayerDay.fromJson({...toJson(), ...patch});
}

class QuranSegmentRow implements Entity {
  static const table = 'quran_segments';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final int surah;
  final int ayahFrom;
  final int ayahTo;
  final int page;
  final int halves;
  final int rating10;
  final String memorizedOn;
  final bool isNew;
  const QuranSegmentRow({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.surah,
    required this.ayahFrom,
    required this.ayahTo,
    required this.page,
    this.halves = 2,
    required this.rating10,
    required this.memorizedOn,
    this.isNew = false,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory QuranSegmentRow.create({
    required int surah,
    required int ayahFrom,
    required int ayahTo,
    required int page,
    int halves = 2,
    required int rating10,
    required String memorizedOn,
    bool isNew = false,
  }) {
    final now = DateTime.now().toUtc();
    return QuranSegmentRow(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      surah: surah, ayahFrom: ayahFrom, ayahTo: ayahTo, page: page, halves: halves, rating10: rating10, memorizedOn: memorizedOn, isNew: isNew);
  }
  factory QuranSegmentRow.fromJson(Map<String, dynamic> j) => QuranSegmentRow(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    surah: (j['surah'] as num).toInt(),
    ayahFrom: (j['ayah_from'] as num).toInt(),
    ayahTo: (j['ayah_to'] as num).toInt(),
    page: (j['page'] as num).toInt(),
    halves: j['halves'] == null ? 2 : (j['halves'] as num).toInt(),
    rating10: (j['rating10'] as num).toInt(),
    memorizedOn: j['memorized_on'] as String,
    isNew: j['is_new'] == null ? false : j['is_new'] as bool,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'surah': surah,
    'ayah_from': ayahFrom,
    'ayah_to': ayahTo,
    'page': page,
    'halves': halves,
    'rating10': rating10,
    'memorized_on': memorizedOn,
    'is_new': isNew,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  QuranSegmentRow copyWithJson(Map<String, dynamic> patch) => QuranSegmentRow.fromJson({...toJson(), ...patch});
}

class QuranTestRow implements Entity {
  static const table = 'quran_tests';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? segmentId;
  final String testedOn;
  final DateTime at;
  final int? errors;
  final String? start;
  final bool other;
  final List<int> errorAyat;
  const QuranTestRow({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    this.segmentId,
    required this.testedOn,
    required this.at,
    this.errors,
    this.start,
    this.other = false,
    this.errorAyat = const [],
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory QuranTestRow.create({
    String? segmentId,
    required String testedOn,
    required DateTime at,
    int? errors,
    String? start,
    bool other = false,
    List<int> errorAyat = const [],
  }) {
    final now = DateTime.now().toUtc();
    return QuranTestRow(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      segmentId: segmentId, testedOn: testedOn, at: at, errors: errors, start: start, other: other, errorAyat: errorAyat);
  }
  factory QuranTestRow.fromJson(Map<String, dynamic> j) => QuranTestRow(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    segmentId: j['segment_id'] as String?,
    testedOn: j['tested_on'] as String,
    at: DateTime.parse(j['at'] as String).toUtc(),
    errors: (j['errors'] as num?)?.toInt(),
    start: j['start'] as String?,
    other: j['other'] == null ? false : j['other'] as bool,
    errorAyat: j['error_ayat'] == null ? const [] : ((j['error_ayat'] as List?) ?? const []).map((e) => (e as num).toInt()).toList(),
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'segment_id': segmentId,
    'tested_on': testedOn,
    'at': at.toUtc().toIso8601String(),
    'errors': errors,
    'start': start,
    'other': other,
    'error_ayat': errorAyat,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  QuranTestRow copyWithJson(Map<String, dynamic> patch) => QuranTestRow.fromJson({...toJson(), ...patch});
}

class Habit implements Entity {
  static const table = 'habits';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String title;
  final String? color;
  final String freq;
  final int daysMask;
  final int weeklyCount;
  final String timeMode;
  final PrayerName? prayer;
  final String? timeOfDay;
  final String measure;
  final int target;
  final String? unit;
  final String? goalId;
  final String startDate;
  final int sortOrder;
  final bool active;
  const Habit({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.title,
    this.color,
    this.freq = 'daily',
    this.daysMask = 0,
    this.weeklyCount = 0,
    this.timeMode = 'any',
    this.prayer,
    this.timeOfDay,
    this.measure = 'check',
    this.target = 1,
    this.unit,
    this.goalId,
    required this.startDate,
    this.sortOrder = 0,
    this.active = true,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory Habit.create({
    required String title,
    String? color,
    String freq = 'daily',
    int daysMask = 0,
    int weeklyCount = 0,
    String timeMode = 'any',
    PrayerName? prayer,
    String? timeOfDay,
    String measure = 'check',
    int target = 1,
    String? unit,
    String? goalId,
    required String startDate,
    int sortOrder = 0,
    bool active = true,
  }) {
    final now = DateTime.now().toUtc();
    return Habit(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      title: title, color: color, freq: freq, daysMask: daysMask, weeklyCount: weeklyCount, timeMode: timeMode, prayer: prayer, timeOfDay: timeOfDay, measure: measure, target: target, unit: unit, goalId: goalId, startDate: startDate, sortOrder: sortOrder, active: active);
  }
  factory Habit.fromJson(Map<String, dynamic> j) => Habit(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    title: j['title'] as String,
    color: j['color'] as String?,
    freq: j['freq'] == null ? 'daily' : j['freq'] as String,
    daysMask: j['days_mask'] == null ? 0 : (j['days_mask'] as num).toInt(),
    weeklyCount: j['weekly_count'] == null ? 0 : (j['weekly_count'] as num).toInt(),
    timeMode: j['time_mode'] == null ? 'any' : j['time_mode'] as String,
    prayer: j['prayer'] == null ? null : PrayerName.fromWire(j['prayer'] as String),
    timeOfDay: j['time_of_day'] as String?,
    measure: j['measure'] == null ? 'check' : j['measure'] as String,
    target: j['target'] == null ? 1 : (j['target'] as num).toInt(),
    unit: j['unit'] as String?,
    goalId: j['goal_id'] as String?,
    startDate: j['start_date'] as String,
    sortOrder: j['sort_order'] == null ? 0 : (j['sort_order'] as num).toInt(),
    active: j['active'] == null ? true : j['active'] as bool,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'title': title,
    'color': color,
    'freq': freq,
    'days_mask': daysMask,
    'weekly_count': weeklyCount,
    'time_mode': timeMode,
    'prayer': prayer?.wire,
    'time_of_day': timeOfDay,
    'measure': measure,
    'target': target,
    'unit': unit,
    'goal_id': goalId,
    'start_date': startDate,
    'sort_order': sortOrder,
    'active': active,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  Habit copyWithJson(Map<String, dynamic> patch) => Habit.fromJson({...toJson(), ...patch});
}

class HabitLog implements Entity {
  static const table = 'habit_logs';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? habitId;
  final String date;
  final int value;
  const HabitLog({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    this.habitId,
    required this.date,
    this.value = 0,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory HabitLog.create({
    String? habitId,
    required String date,
    int value = 0,
  }) {
    final now = DateTime.now().toUtc();
    return HabitLog(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      habitId: habitId, date: date, value: value);
  }
  factory HabitLog.fromJson(Map<String, dynamic> j) => HabitLog(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    habitId: j['habit_id'] as String?,
    date: j['date'] as String,
    value: j['value'] == null ? 0 : (j['value'] as num).toInt(),
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'habit_id': habitId,
    'date': date,
    'value': value,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  HabitLog copyWithJson(Map<String, dynamic> patch) => HabitLog.fromJson({...toJson(), ...patch});
}

class StepList implements Entity {
  static const table = 'step_lists';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String title;
  final String startTime;
  final int daysMask;
  final Map<String, dynamic> steps;
  final String startDate;
  final int sortOrder;
  final bool active;
  const StepList({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    required this.title,
    required this.startTime,
    this.daysMask = 127,
    this.steps = const {},
    required this.startDate,
    this.sortOrder = 0,
    this.active = true,
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory StepList.create({
    required String title,
    required String startTime,
    int daysMask = 127,
    Map<String, dynamic> steps = const {},
    required String startDate,
    int sortOrder = 0,
    bool active = true,
  }) {
    final now = DateTime.now().toUtc();
    return StepList(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      title: title, startTime: startTime, daysMask: daysMask, steps: steps, startDate: startDate, sortOrder: sortOrder, active: active);
  }
  factory StepList.fromJson(Map<String, dynamic> j) => StepList(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    title: j['title'] as String,
    startTime: j['start_time'] as String,
    daysMask: j['days_mask'] == null ? 127 : (j['days_mask'] as num).toInt(),
    steps: j['steps'] == null ? const {} : Map<String, dynamic>.from((j['steps'] as Map?) ?? const {}),
    startDate: j['start_date'] as String,
    sortOrder: j['sort_order'] == null ? 0 : (j['sort_order'] as num).toInt(),
    active: j['active'] == null ? true : j['active'] as bool,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'title': title,
    'start_time': startTime,
    'days_mask': daysMask,
    'steps': steps,
    'start_date': startDate,
    'sort_order': sortOrder,
    'active': active,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  StepList copyWithJson(Map<String, dynamic> patch) => StepList.fromJson({...toJson(), ...patch});
}

class StepLog implements Entity {
  static const table = 'step_logs';
  final String id;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final String? listId;
  final String stepId;
  final String date;
  final String state;
  const StepLog({required this.id, required this.userId, required this.createdAt, required this.updatedAt, this.deletedAt,
    this.listId,
    required this.stepId,
    required this.date,
    this.state = 'none',
  });
  /// New local row: id generated here, userId empty (server fills it from auth.uid()).
  factory StepLog.create({
    String? listId,
    required String stepId,
    required String date,
    String state = 'none',
  }) {
    final now = DateTime.now().toUtc();
    return StepLog(id: const Uuid().v4(), userId: '', createdAt: now, updatedAt: now,
      listId: listId, stepId: stepId, date: date, state: state);
  }
  factory StepLog.fromJson(Map<String, dynamic> j) => StepLog(
    id: j['id'] as String, userId: (j['user_id'] as String?) ?? '',
    createdAt: DateTime.parse(j['created_at'] as String).toUtc(), updatedAt: DateTime.parse(j['updated_at'] as String).toUtc(),
    deletedAt: j['deleted_at'] == null ? null : DateTime.parse(j['deleted_at'] as String).toUtc(),
    listId: j['list_id'] as String?,
    stepId: j['step_id'] as String,
    date: j['date'] as String,
    state: j['state'] == null ? 'none' : j['state'] as String,
  );
  @override
  Map<String, dynamic> toJson() => {
    'id': id, if (userId.isNotEmpty) 'user_id': userId,
    'created_at': createdAt.toUtc().toIso8601String(), 'updated_at': updatedAt.toUtc().toIso8601String(),
    'deleted_at': deletedAt?.toUtc().toIso8601String(),
    'list_id': listId,
    'step_id': stepId,
    'date': date,
    'state': state,
  };
  /// Patch with JSON keys (snake_case), e.g. item.copyWithJson({'status': 'done'}).
  StepLog copyWithJson(Map<String, dynamic> patch) => StepLog.fromJson({...toJson(), ...patch});
}
