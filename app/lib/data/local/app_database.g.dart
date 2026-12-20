// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $SyncStatesTable extends SyncStates
    with TableInfo<$SyncStatesTable, SyncState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _deviceIdMeta = const VerificationMeta(
    'deviceId',
  );
  @override
  late final GeneratedColumn<String> deviceId = GeneratedColumn<String>(
    'device_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncEpochMeta = const VerificationMeta(
    'syncEpoch',
  );
  @override
  late final GeneratedColumn<int> syncEpoch = GeneratedColumn<int>(
    'sync_epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _lastSyncSeqMeta = const VerificationMeta(
    'lastSyncSeq',
  );
  @override
  late final GeneratedColumn<int> lastSyncSeq = GeneratedColumn<int>(
    'last_sync_seq',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastSyncAtMsMeta = const VerificationMeta(
    'lastSyncAtMs',
  );
  @override
  late final GeneratedColumn<int> lastSyncAtMs = GeneratedColumn<int>(
    'last_sync_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _syncPausedMeta = const VerificationMeta(
    'syncPaused',
  );
  @override
  late final GeneratedColumn<bool> syncPaused = GeneratedColumn<bool>(
    'sync_paused',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("sync_paused" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pauseReasonMeta = const VerificationMeta(
    'pauseReason',
  );
  @override
  late final GeneratedColumn<String> pauseReason = GeneratedColumn<String>(
    'pause_reason',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _applyFailureCountMeta = const VerificationMeta(
    'applyFailureCount',
  );
  @override
  late final GeneratedColumn<int> applyFailureCount = GeneratedColumn<int>(
    'apply_failure_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _leaseOwnerMeta = const VerificationMeta(
    'leaseOwner',
  );
  @override
  late final GeneratedColumn<String> leaseOwner = GeneratedColumn<String>(
    'lease_owner',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _leaseExpiresAtMsMeta = const VerificationMeta(
    'leaseExpiresAtMs',
  );
  @override
  late final GeneratedColumn<int> leaseExpiresAtMs = GeneratedColumn<int>(
    'lease_expires_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('OWNER'),
  );
  static const VerificationMeta _membershipStatusMeta = const VerificationMeta(
    'membershipStatus',
  );
  @override
  late final GeneratedColumn<String> membershipStatus = GeneratedColumn<String>(
    'membership_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('ACTIVE'),
  );
  static const VerificationMeta _lastEventIdMeta = const VerificationMeta(
    'lastEventId',
  );
  @override
  late final GeneratedColumn<int> lastEventId = GeneratedColumn<int>(
    'last_event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _conflictsSyncedAtMsMeta =
      const VerificationMeta('conflictsSyncedAtMs');
  @override
  late final GeneratedColumn<int> conflictsSyncedAtMs = GeneratedColumn<int>(
    'conflicts_synced_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _registeredAtMsMeta = const VerificationMeta(
    'registeredAtMs',
  );
  @override
  late final GeneratedColumn<int> registeredAtMs = GeneratedColumn<int>(
    'registered_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookId,
    userId,
    deviceId,
    syncEpoch,
    lastSyncSeq,
    lastSyncAtMs,
    syncPaused,
    pauseReason,
    applyFailureCount,
    leaseOwner,
    leaseExpiresAtMs,
    role,
    membershipStatus,
    lastEventId,
    conflictsSyncedAtMs,
    registeredAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('device_id')) {
      context.handle(
        _deviceIdMeta,
        deviceId.isAcceptableOrUnknown(data['device_id']!, _deviceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_deviceIdMeta);
    }
    if (data.containsKey('sync_epoch')) {
      context.handle(
        _syncEpochMeta,
        syncEpoch.isAcceptableOrUnknown(data['sync_epoch']!, _syncEpochMeta),
      );
    }
    if (data.containsKey('last_sync_seq')) {
      context.handle(
        _lastSyncSeqMeta,
        lastSyncSeq.isAcceptableOrUnknown(
          data['last_sync_seq']!,
          _lastSyncSeqMeta,
        ),
      );
    }
    if (data.containsKey('last_sync_at_ms')) {
      context.handle(
        _lastSyncAtMsMeta,
        lastSyncAtMs.isAcceptableOrUnknown(
          data['last_sync_at_ms']!,
          _lastSyncAtMsMeta,
        ),
      );
    }
    if (data.containsKey('sync_paused')) {
      context.handle(
        _syncPausedMeta,
        syncPaused.isAcceptableOrUnknown(data['sync_paused']!, _syncPausedMeta),
      );
    }
    if (data.containsKey('pause_reason')) {
      context.handle(
        _pauseReasonMeta,
        pauseReason.isAcceptableOrUnknown(
          data['pause_reason']!,
          _pauseReasonMeta,
        ),
      );
    }
    if (data.containsKey('apply_failure_count')) {
      context.handle(
        _applyFailureCountMeta,
        applyFailureCount.isAcceptableOrUnknown(
          data['apply_failure_count']!,
          _applyFailureCountMeta,
        ),
      );
    }
    if (data.containsKey('lease_owner')) {
      context.handle(
        _leaseOwnerMeta,
        leaseOwner.isAcceptableOrUnknown(data['lease_owner']!, _leaseOwnerMeta),
      );
    }
    if (data.containsKey('lease_expires_at_ms')) {
      context.handle(
        _leaseExpiresAtMsMeta,
        leaseExpiresAtMs.isAcceptableOrUnknown(
          data['lease_expires_at_ms']!,
          _leaseExpiresAtMsMeta,
        ),
      );
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    }
    if (data.containsKey('membership_status')) {
      context.handle(
        _membershipStatusMeta,
        membershipStatus.isAcceptableOrUnknown(
          data['membership_status']!,
          _membershipStatusMeta,
        ),
      );
    }
    if (data.containsKey('last_event_id')) {
      context.handle(
        _lastEventIdMeta,
        lastEventId.isAcceptableOrUnknown(
          data['last_event_id']!,
          _lastEventIdMeta,
        ),
      );
    }
    if (data.containsKey('conflicts_synced_at_ms')) {
      context.handle(
        _conflictsSyncedAtMsMeta,
        conflictsSyncedAtMs.isAcceptableOrUnknown(
          data['conflicts_synced_at_ms']!,
          _conflictsSyncedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('registered_at_ms')) {
      context.handle(
        _registeredAtMsMeta,
        registeredAtMs.isAcceptableOrUnknown(
          data['registered_at_ms']!,
          _registeredAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookId};
  @override
  SyncState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncState(
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      deviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}device_id'],
      )!,
      syncEpoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_epoch'],
      )!,
      lastSyncSeq: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_sync_seq'],
      )!,
      lastSyncAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_sync_at_ms'],
      ),
      syncPaused: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}sync_paused'],
      )!,
      pauseReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pause_reason'],
      ),
      applyFailureCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}apply_failure_count'],
      )!,
      leaseOwner: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lease_owner'],
      ),
      leaseExpiresAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}lease_expires_at_ms'],
      ),
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      membershipStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}membership_status'],
      )!,
      lastEventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_event_id'],
      )!,
      conflictsSyncedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}conflicts_synced_at_ms'],
      ),
      registeredAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}registered_at_ms'],
      ),
    );
  }

  @override
  $SyncStatesTable createAlias(String alias) {
    return $SyncStatesTable(attachedDatabase, alias);
  }
}

class SyncState extends DataClass implements Insertable<SyncState> {
  /// 主键：账本 = 同步租户。
  final String bookId;

  /// 冗余，仅诊断 / 导出。
  final String userId;

  /// 安装级设备 ID（安全存储中生成一次后写入）。
  final String deviceId;
  final int syncEpoch;
  final int lastSyncSeq;
  final int? lastSyncAtMs;

  /// 熔断开关：为 true 时阻断该账本一切自动 Push / Pull。
  final bool syncPaused;

  /// RESTORE_PREVIEW / EPOCH_MISMATCH / CLIENT_TOO_OLD / STORAGE_FULL /
  /// APPLY_FAILED / RESETTING_SOFT / RESETTING_HARD
  /// / MEMBER_REMOVED / NOT_A_MEMBER / INVITE_NOT_ACCEPTED / FORBIDDEN_ROLE
  /// （后四个是终态，不退避重试）。
  ///
  /// `AUTH_REQUIRED` 是**账号级**，落目录库而不是本表。
  final String? pauseReason;

  /// 连续 Apply 失败次数，达到 2 次触发 Soft Reset。
  final int applyFailureCount;

  /// 跨 isolate 同步租约（前台 App 与后台任务互斥），按账本。
  final String? leaseOwner;
  final int? leaseExpiresAtMs;

  /// 角色与成员状态缓存：DAO 事务内断言角色必须读**本库**列
  /// （目录库是另一个文件，跨库事务不可靠）。服务端仍是权威。
  final String role;

  /// ACTIVE / LEFT / REMOVED / INVITED。
  final String membershipStatus;

  /// 冲突与事件的增量游标（冲突不进 seq 流）。
  final int lastEventId;

  /// `changed_since` 锚点。
  final int? conflictsSyncedAtMs;

  /// 账本已在服务端注册（`POST /api/v1/books` 成功）的时刻。
  ///
  /// **不允许 Push 隐式建账**：首次 Push 之前必须先注册。`null` 表示尚未注册，
  /// SyncEngine 会在冻结批次之前先走注册接口。加入已有账本的成员在建立本地文件时
  /// 直接写入该值（服务端已存在这本账）。
  final int? registeredAtMs;
  const SyncState({
    required this.bookId,
    required this.userId,
    required this.deviceId,
    required this.syncEpoch,
    required this.lastSyncSeq,
    this.lastSyncAtMs,
    required this.syncPaused,
    this.pauseReason,
    required this.applyFailureCount,
    this.leaseOwner,
    this.leaseExpiresAtMs,
    required this.role,
    required this.membershipStatus,
    required this.lastEventId,
    this.conflictsSyncedAtMs,
    this.registeredAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_id'] = Variable<String>(bookId);
    map['user_id'] = Variable<String>(userId);
    map['device_id'] = Variable<String>(deviceId);
    map['sync_epoch'] = Variable<int>(syncEpoch);
    map['last_sync_seq'] = Variable<int>(lastSyncSeq);
    if (!nullToAbsent || lastSyncAtMs != null) {
      map['last_sync_at_ms'] = Variable<int>(lastSyncAtMs);
    }
    map['sync_paused'] = Variable<bool>(syncPaused);
    if (!nullToAbsent || pauseReason != null) {
      map['pause_reason'] = Variable<String>(pauseReason);
    }
    map['apply_failure_count'] = Variable<int>(applyFailureCount);
    if (!nullToAbsent || leaseOwner != null) {
      map['lease_owner'] = Variable<String>(leaseOwner);
    }
    if (!nullToAbsent || leaseExpiresAtMs != null) {
      map['lease_expires_at_ms'] = Variable<int>(leaseExpiresAtMs);
    }
    map['role'] = Variable<String>(role);
    map['membership_status'] = Variable<String>(membershipStatus);
    map['last_event_id'] = Variable<int>(lastEventId);
    if (!nullToAbsent || conflictsSyncedAtMs != null) {
      map['conflicts_synced_at_ms'] = Variable<int>(conflictsSyncedAtMs);
    }
    if (!nullToAbsent || registeredAtMs != null) {
      map['registered_at_ms'] = Variable<int>(registeredAtMs);
    }
    return map;
  }

  SyncStatesCompanion toCompanion(bool nullToAbsent) {
    return SyncStatesCompanion(
      bookId: Value(bookId),
      userId: Value(userId),
      deviceId: Value(deviceId),
      syncEpoch: Value(syncEpoch),
      lastSyncSeq: Value(lastSyncSeq),
      lastSyncAtMs: lastSyncAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncAtMs),
      syncPaused: Value(syncPaused),
      pauseReason: pauseReason == null && nullToAbsent
          ? const Value.absent()
          : Value(pauseReason),
      applyFailureCount: Value(applyFailureCount),
      leaseOwner: leaseOwner == null && nullToAbsent
          ? const Value.absent()
          : Value(leaseOwner),
      leaseExpiresAtMs: leaseExpiresAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(leaseExpiresAtMs),
      role: Value(role),
      membershipStatus: Value(membershipStatus),
      lastEventId: Value(lastEventId),
      conflictsSyncedAtMs: conflictsSyncedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(conflictsSyncedAtMs),
      registeredAtMs: registeredAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(registeredAtMs),
    );
  }

  factory SyncState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncState(
      bookId: serializer.fromJson<String>(json['bookId']),
      userId: serializer.fromJson<String>(json['userId']),
      deviceId: serializer.fromJson<String>(json['deviceId']),
      syncEpoch: serializer.fromJson<int>(json['syncEpoch']),
      lastSyncSeq: serializer.fromJson<int>(json['lastSyncSeq']),
      lastSyncAtMs: serializer.fromJson<int?>(json['lastSyncAtMs']),
      syncPaused: serializer.fromJson<bool>(json['syncPaused']),
      pauseReason: serializer.fromJson<String?>(json['pauseReason']),
      applyFailureCount: serializer.fromJson<int>(json['applyFailureCount']),
      leaseOwner: serializer.fromJson<String?>(json['leaseOwner']),
      leaseExpiresAtMs: serializer.fromJson<int?>(json['leaseExpiresAtMs']),
      role: serializer.fromJson<String>(json['role']),
      membershipStatus: serializer.fromJson<String>(json['membershipStatus']),
      lastEventId: serializer.fromJson<int>(json['lastEventId']),
      conflictsSyncedAtMs: serializer.fromJson<int?>(
        json['conflictsSyncedAtMs'],
      ),
      registeredAtMs: serializer.fromJson<int?>(json['registeredAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookId': serializer.toJson<String>(bookId),
      'userId': serializer.toJson<String>(userId),
      'deviceId': serializer.toJson<String>(deviceId),
      'syncEpoch': serializer.toJson<int>(syncEpoch),
      'lastSyncSeq': serializer.toJson<int>(lastSyncSeq),
      'lastSyncAtMs': serializer.toJson<int?>(lastSyncAtMs),
      'syncPaused': serializer.toJson<bool>(syncPaused),
      'pauseReason': serializer.toJson<String?>(pauseReason),
      'applyFailureCount': serializer.toJson<int>(applyFailureCount),
      'leaseOwner': serializer.toJson<String?>(leaseOwner),
      'leaseExpiresAtMs': serializer.toJson<int?>(leaseExpiresAtMs),
      'role': serializer.toJson<String>(role),
      'membershipStatus': serializer.toJson<String>(membershipStatus),
      'lastEventId': serializer.toJson<int>(lastEventId),
      'conflictsSyncedAtMs': serializer.toJson<int?>(conflictsSyncedAtMs),
      'registeredAtMs': serializer.toJson<int?>(registeredAtMs),
    };
  }

  SyncState copyWith({
    String? bookId,
    String? userId,
    String? deviceId,
    int? syncEpoch,
    int? lastSyncSeq,
    Value<int?> lastSyncAtMs = const Value.absent(),
    bool? syncPaused,
    Value<String?> pauseReason = const Value.absent(),
    int? applyFailureCount,
    Value<String?> leaseOwner = const Value.absent(),
    Value<int?> leaseExpiresAtMs = const Value.absent(),
    String? role,
    String? membershipStatus,
    int? lastEventId,
    Value<int?> conflictsSyncedAtMs = const Value.absent(),
    Value<int?> registeredAtMs = const Value.absent(),
  }) => SyncState(
    bookId: bookId ?? this.bookId,
    userId: userId ?? this.userId,
    deviceId: deviceId ?? this.deviceId,
    syncEpoch: syncEpoch ?? this.syncEpoch,
    lastSyncSeq: lastSyncSeq ?? this.lastSyncSeq,
    lastSyncAtMs: lastSyncAtMs.present ? lastSyncAtMs.value : this.lastSyncAtMs,
    syncPaused: syncPaused ?? this.syncPaused,
    pauseReason: pauseReason.present ? pauseReason.value : this.pauseReason,
    applyFailureCount: applyFailureCount ?? this.applyFailureCount,
    leaseOwner: leaseOwner.present ? leaseOwner.value : this.leaseOwner,
    leaseExpiresAtMs: leaseExpiresAtMs.present
        ? leaseExpiresAtMs.value
        : this.leaseExpiresAtMs,
    role: role ?? this.role,
    membershipStatus: membershipStatus ?? this.membershipStatus,
    lastEventId: lastEventId ?? this.lastEventId,
    conflictsSyncedAtMs: conflictsSyncedAtMs.present
        ? conflictsSyncedAtMs.value
        : this.conflictsSyncedAtMs,
    registeredAtMs: registeredAtMs.present
        ? registeredAtMs.value
        : this.registeredAtMs,
  );
  SyncState copyWithCompanion(SyncStatesCompanion data) {
    return SyncState(
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      userId: data.userId.present ? data.userId.value : this.userId,
      deviceId: data.deviceId.present ? data.deviceId.value : this.deviceId,
      syncEpoch: data.syncEpoch.present ? data.syncEpoch.value : this.syncEpoch,
      lastSyncSeq: data.lastSyncSeq.present
          ? data.lastSyncSeq.value
          : this.lastSyncSeq,
      lastSyncAtMs: data.lastSyncAtMs.present
          ? data.lastSyncAtMs.value
          : this.lastSyncAtMs,
      syncPaused: data.syncPaused.present
          ? data.syncPaused.value
          : this.syncPaused,
      pauseReason: data.pauseReason.present
          ? data.pauseReason.value
          : this.pauseReason,
      applyFailureCount: data.applyFailureCount.present
          ? data.applyFailureCount.value
          : this.applyFailureCount,
      leaseOwner: data.leaseOwner.present
          ? data.leaseOwner.value
          : this.leaseOwner,
      leaseExpiresAtMs: data.leaseExpiresAtMs.present
          ? data.leaseExpiresAtMs.value
          : this.leaseExpiresAtMs,
      role: data.role.present ? data.role.value : this.role,
      membershipStatus: data.membershipStatus.present
          ? data.membershipStatus.value
          : this.membershipStatus,
      lastEventId: data.lastEventId.present
          ? data.lastEventId.value
          : this.lastEventId,
      conflictsSyncedAtMs: data.conflictsSyncedAtMs.present
          ? data.conflictsSyncedAtMs.value
          : this.conflictsSyncedAtMs,
      registeredAtMs: data.registeredAtMs.present
          ? data.registeredAtMs.value
          : this.registeredAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncState(')
          ..write('bookId: $bookId, ')
          ..write('userId: $userId, ')
          ..write('deviceId: $deviceId, ')
          ..write('syncEpoch: $syncEpoch, ')
          ..write('lastSyncSeq: $lastSyncSeq, ')
          ..write('lastSyncAtMs: $lastSyncAtMs, ')
          ..write('syncPaused: $syncPaused, ')
          ..write('pauseReason: $pauseReason, ')
          ..write('applyFailureCount: $applyFailureCount, ')
          ..write('leaseOwner: $leaseOwner, ')
          ..write('leaseExpiresAtMs: $leaseExpiresAtMs, ')
          ..write('role: $role, ')
          ..write('membershipStatus: $membershipStatus, ')
          ..write('lastEventId: $lastEventId, ')
          ..write('conflictsSyncedAtMs: $conflictsSyncedAtMs, ')
          ..write('registeredAtMs: $registeredAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    bookId,
    userId,
    deviceId,
    syncEpoch,
    lastSyncSeq,
    lastSyncAtMs,
    syncPaused,
    pauseReason,
    applyFailureCount,
    leaseOwner,
    leaseExpiresAtMs,
    role,
    membershipStatus,
    lastEventId,
    conflictsSyncedAtMs,
    registeredAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncState &&
          other.bookId == this.bookId &&
          other.userId == this.userId &&
          other.deviceId == this.deviceId &&
          other.syncEpoch == this.syncEpoch &&
          other.lastSyncSeq == this.lastSyncSeq &&
          other.lastSyncAtMs == this.lastSyncAtMs &&
          other.syncPaused == this.syncPaused &&
          other.pauseReason == this.pauseReason &&
          other.applyFailureCount == this.applyFailureCount &&
          other.leaseOwner == this.leaseOwner &&
          other.leaseExpiresAtMs == this.leaseExpiresAtMs &&
          other.role == this.role &&
          other.membershipStatus == this.membershipStatus &&
          other.lastEventId == this.lastEventId &&
          other.conflictsSyncedAtMs == this.conflictsSyncedAtMs &&
          other.registeredAtMs == this.registeredAtMs);
}

class SyncStatesCompanion extends UpdateCompanion<SyncState> {
  final Value<String> bookId;
  final Value<String> userId;
  final Value<String> deviceId;
  final Value<int> syncEpoch;
  final Value<int> lastSyncSeq;
  final Value<int?> lastSyncAtMs;
  final Value<bool> syncPaused;
  final Value<String?> pauseReason;
  final Value<int> applyFailureCount;
  final Value<String?> leaseOwner;
  final Value<int?> leaseExpiresAtMs;
  final Value<String> role;
  final Value<String> membershipStatus;
  final Value<int> lastEventId;
  final Value<int?> conflictsSyncedAtMs;
  final Value<int?> registeredAtMs;
  final Value<int> rowid;
  const SyncStatesCompanion({
    this.bookId = const Value.absent(),
    this.userId = const Value.absent(),
    this.deviceId = const Value.absent(),
    this.syncEpoch = const Value.absent(),
    this.lastSyncSeq = const Value.absent(),
    this.lastSyncAtMs = const Value.absent(),
    this.syncPaused = const Value.absent(),
    this.pauseReason = const Value.absent(),
    this.applyFailureCount = const Value.absent(),
    this.leaseOwner = const Value.absent(),
    this.leaseExpiresAtMs = const Value.absent(),
    this.role = const Value.absent(),
    this.membershipStatus = const Value.absent(),
    this.lastEventId = const Value.absent(),
    this.conflictsSyncedAtMs = const Value.absent(),
    this.registeredAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncStatesCompanion.insert({
    required String bookId,
    required String userId,
    required String deviceId,
    this.syncEpoch = const Value.absent(),
    this.lastSyncSeq = const Value.absent(),
    this.lastSyncAtMs = const Value.absent(),
    this.syncPaused = const Value.absent(),
    this.pauseReason = const Value.absent(),
    this.applyFailureCount = const Value.absent(),
    this.leaseOwner = const Value.absent(),
    this.leaseExpiresAtMs = const Value.absent(),
    this.role = const Value.absent(),
    this.membershipStatus = const Value.absent(),
    this.lastEventId = const Value.absent(),
    this.conflictsSyncedAtMs = const Value.absent(),
    this.registeredAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookId = Value(bookId),
       userId = Value(userId),
       deviceId = Value(deviceId);
  static Insertable<SyncState> custom({
    Expression<String>? bookId,
    Expression<String>? userId,
    Expression<String>? deviceId,
    Expression<int>? syncEpoch,
    Expression<int>? lastSyncSeq,
    Expression<int>? lastSyncAtMs,
    Expression<bool>? syncPaused,
    Expression<String>? pauseReason,
    Expression<int>? applyFailureCount,
    Expression<String>? leaseOwner,
    Expression<int>? leaseExpiresAtMs,
    Expression<String>? role,
    Expression<String>? membershipStatus,
    Expression<int>? lastEventId,
    Expression<int>? conflictsSyncedAtMs,
    Expression<int>? registeredAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookId != null) 'book_id': bookId,
      if (userId != null) 'user_id': userId,
      if (deviceId != null) 'device_id': deviceId,
      if (syncEpoch != null) 'sync_epoch': syncEpoch,
      if (lastSyncSeq != null) 'last_sync_seq': lastSyncSeq,
      if (lastSyncAtMs != null) 'last_sync_at_ms': lastSyncAtMs,
      if (syncPaused != null) 'sync_paused': syncPaused,
      if (pauseReason != null) 'pause_reason': pauseReason,
      if (applyFailureCount != null) 'apply_failure_count': applyFailureCount,
      if (leaseOwner != null) 'lease_owner': leaseOwner,
      if (leaseExpiresAtMs != null) 'lease_expires_at_ms': leaseExpiresAtMs,
      if (role != null) 'role': role,
      if (membershipStatus != null) 'membership_status': membershipStatus,
      if (lastEventId != null) 'last_event_id': lastEventId,
      if (conflictsSyncedAtMs != null)
        'conflicts_synced_at_ms': conflictsSyncedAtMs,
      if (registeredAtMs != null) 'registered_at_ms': registeredAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncStatesCompanion copyWith({
    Value<String>? bookId,
    Value<String>? userId,
    Value<String>? deviceId,
    Value<int>? syncEpoch,
    Value<int>? lastSyncSeq,
    Value<int?>? lastSyncAtMs,
    Value<bool>? syncPaused,
    Value<String?>? pauseReason,
    Value<int>? applyFailureCount,
    Value<String?>? leaseOwner,
    Value<int?>? leaseExpiresAtMs,
    Value<String>? role,
    Value<String>? membershipStatus,
    Value<int>? lastEventId,
    Value<int?>? conflictsSyncedAtMs,
    Value<int?>? registeredAtMs,
    Value<int>? rowid,
  }) {
    return SyncStatesCompanion(
      bookId: bookId ?? this.bookId,
      userId: userId ?? this.userId,
      deviceId: deviceId ?? this.deviceId,
      syncEpoch: syncEpoch ?? this.syncEpoch,
      lastSyncSeq: lastSyncSeq ?? this.lastSyncSeq,
      lastSyncAtMs: lastSyncAtMs ?? this.lastSyncAtMs,
      syncPaused: syncPaused ?? this.syncPaused,
      pauseReason: pauseReason ?? this.pauseReason,
      applyFailureCount: applyFailureCount ?? this.applyFailureCount,
      leaseOwner: leaseOwner ?? this.leaseOwner,
      leaseExpiresAtMs: leaseExpiresAtMs ?? this.leaseExpiresAtMs,
      role: role ?? this.role,
      membershipStatus: membershipStatus ?? this.membershipStatus,
      lastEventId: lastEventId ?? this.lastEventId,
      conflictsSyncedAtMs: conflictsSyncedAtMs ?? this.conflictsSyncedAtMs,
      registeredAtMs: registeredAtMs ?? this.registeredAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (deviceId.present) {
      map['device_id'] = Variable<String>(deviceId.value);
    }
    if (syncEpoch.present) {
      map['sync_epoch'] = Variable<int>(syncEpoch.value);
    }
    if (lastSyncSeq.present) {
      map['last_sync_seq'] = Variable<int>(lastSyncSeq.value);
    }
    if (lastSyncAtMs.present) {
      map['last_sync_at_ms'] = Variable<int>(lastSyncAtMs.value);
    }
    if (syncPaused.present) {
      map['sync_paused'] = Variable<bool>(syncPaused.value);
    }
    if (pauseReason.present) {
      map['pause_reason'] = Variable<String>(pauseReason.value);
    }
    if (applyFailureCount.present) {
      map['apply_failure_count'] = Variable<int>(applyFailureCount.value);
    }
    if (leaseOwner.present) {
      map['lease_owner'] = Variable<String>(leaseOwner.value);
    }
    if (leaseExpiresAtMs.present) {
      map['lease_expires_at_ms'] = Variable<int>(leaseExpiresAtMs.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (membershipStatus.present) {
      map['membership_status'] = Variable<String>(membershipStatus.value);
    }
    if (lastEventId.present) {
      map['last_event_id'] = Variable<int>(lastEventId.value);
    }
    if (conflictsSyncedAtMs.present) {
      map['conflicts_synced_at_ms'] = Variable<int>(conflictsSyncedAtMs.value);
    }
    if (registeredAtMs.present) {
      map['registered_at_ms'] = Variable<int>(registeredAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncStatesCompanion(')
          ..write('bookId: $bookId, ')
          ..write('userId: $userId, ')
          ..write('deviceId: $deviceId, ')
          ..write('syncEpoch: $syncEpoch, ')
          ..write('lastSyncSeq: $lastSyncSeq, ')
          ..write('lastSyncAtMs: $lastSyncAtMs, ')
          ..write('syncPaused: $syncPaused, ')
          ..write('pauseReason: $pauseReason, ')
          ..write('applyFailureCount: $applyFailureCount, ')
          ..write('leaseOwner: $leaseOwner, ')
          ..write('leaseExpiresAtMs: $leaseExpiresAtMs, ')
          ..write('role: $role, ')
          ..write('membershipStatus: $membershipStatus, ')
          ..write('lastEventId: $lastEventId, ')
          ..write('conflictsSyncedAtMs: $conflictsSyncedAtMs, ')
          ..write('registeredAtMs: $registeredAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncOutboxTable extends SyncOutbox
    with TableInfo<$SyncOutboxTable, SyncOutboxBatch> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncEpochMeta = const VerificationMeta(
    'syncEpoch',
  );
  @override
  late final GeneratedColumn<int> syncEpoch = GeneratedColumn<int>(
    'sync_epoch',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _revMapJsonMeta = const VerificationMeta(
    'revMapJson',
  );
  @override
  late final GeneratedColumn<String> revMapJson = GeneratedColumn<String>(
    'rev_map_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptCountMeta = const VerificationMeta(
    'attemptCount',
  );
  @override
  late final GeneratedColumn<int> attemptCount = GeneratedColumn<int>(
    'attempt_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nextAttemptAtMsMeta = const VerificationMeta(
    'nextAttemptAtMs',
  );
  @override
  late final GeneratedColumn<int> nextAttemptAtMs = GeneratedColumn<int>(
    'next_attempt_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    batchId,
    syncEpoch,
    payloadJson,
    revMapJson,
    attemptCount,
    nextAttemptAtMs,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_outbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncOutboxBatch> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('sync_epoch')) {
      context.handle(
        _syncEpochMeta,
        syncEpoch.isAcceptableOrUnknown(data['sync_epoch']!, _syncEpochMeta),
      );
    } else if (isInserting) {
      context.missing(_syncEpochMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('rev_map_json')) {
      context.handle(
        _revMapJsonMeta,
        revMapJson.isAcceptableOrUnknown(
          data['rev_map_json']!,
          _revMapJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_revMapJsonMeta);
    }
    if (data.containsKey('attempt_count')) {
      context.handle(
        _attemptCountMeta,
        attemptCount.isAcceptableOrUnknown(
          data['attempt_count']!,
          _attemptCountMeta,
        ),
      );
    }
    if (data.containsKey('next_attempt_at_ms')) {
      context.handle(
        _nextAttemptAtMsMeta,
        nextAttemptAtMs.isAcceptableOrUnknown(
          data['next_attempt_at_ms']!,
          _nextAttemptAtMsMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {batchId};
  @override
  SyncOutboxBatch map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncOutboxBatch(
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      syncEpoch: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_epoch'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      revMapJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}rev_map_json'],
      )!,
      attemptCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempt_count'],
      )!,
      nextAttemptAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}next_attempt_at_ms'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $SyncOutboxTable createAlias(String alias) {
    return $SyncOutboxTable(attachedDatabase, alias);
  }
}

class SyncOutboxBatch extends DataClass implements Insertable<SyncOutboxBatch> {
  /// UUIDv7。
  final String batchId;
  final int syncEpoch;

  /// 冻结的请求体，重试时逐字节相同。
  final String payloadJson;

  /// `{"transactions:<id>": localRev, ...}`，用于条件回写。
  final String revMapJson;
  final int attemptCount;
  final int? nextAttemptAtMs;
  final int createdAtMs;
  const SyncOutboxBatch({
    required this.batchId,
    required this.syncEpoch,
    required this.payloadJson,
    required this.revMapJson,
    required this.attemptCount,
    this.nextAttemptAtMs,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['batch_id'] = Variable<String>(batchId);
    map['sync_epoch'] = Variable<int>(syncEpoch);
    map['payload_json'] = Variable<String>(payloadJson);
    map['rev_map_json'] = Variable<String>(revMapJson);
    map['attempt_count'] = Variable<int>(attemptCount);
    if (!nullToAbsent || nextAttemptAtMs != null) {
      map['next_attempt_at_ms'] = Variable<int>(nextAttemptAtMs);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  SyncOutboxCompanion toCompanion(bool nullToAbsent) {
    return SyncOutboxCompanion(
      batchId: Value(batchId),
      syncEpoch: Value(syncEpoch),
      payloadJson: Value(payloadJson),
      revMapJson: Value(revMapJson),
      attemptCount: Value(attemptCount),
      nextAttemptAtMs: nextAttemptAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(nextAttemptAtMs),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory SyncOutboxBatch.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncOutboxBatch(
      batchId: serializer.fromJson<String>(json['batchId']),
      syncEpoch: serializer.fromJson<int>(json['syncEpoch']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      revMapJson: serializer.fromJson<String>(json['revMapJson']),
      attemptCount: serializer.fromJson<int>(json['attemptCount']),
      nextAttemptAtMs: serializer.fromJson<int?>(json['nextAttemptAtMs']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'batchId': serializer.toJson<String>(batchId),
      'syncEpoch': serializer.toJson<int>(syncEpoch),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'revMapJson': serializer.toJson<String>(revMapJson),
      'attemptCount': serializer.toJson<int>(attemptCount),
      'nextAttemptAtMs': serializer.toJson<int?>(nextAttemptAtMs),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  SyncOutboxBatch copyWith({
    String? batchId,
    int? syncEpoch,
    String? payloadJson,
    String? revMapJson,
    int? attemptCount,
    Value<int?> nextAttemptAtMs = const Value.absent(),
    int? createdAtMs,
  }) => SyncOutboxBatch(
    batchId: batchId ?? this.batchId,
    syncEpoch: syncEpoch ?? this.syncEpoch,
    payloadJson: payloadJson ?? this.payloadJson,
    revMapJson: revMapJson ?? this.revMapJson,
    attemptCount: attemptCount ?? this.attemptCount,
    nextAttemptAtMs: nextAttemptAtMs.present
        ? nextAttemptAtMs.value
        : this.nextAttemptAtMs,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  SyncOutboxBatch copyWithCompanion(SyncOutboxCompanion data) {
    return SyncOutboxBatch(
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      syncEpoch: data.syncEpoch.present ? data.syncEpoch.value : this.syncEpoch,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      revMapJson: data.revMapJson.present
          ? data.revMapJson.value
          : this.revMapJson,
      attemptCount: data.attemptCount.present
          ? data.attemptCount.value
          : this.attemptCount,
      nextAttemptAtMs: data.nextAttemptAtMs.present
          ? data.nextAttemptAtMs.value
          : this.nextAttemptAtMs,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxBatch(')
          ..write('batchId: $batchId, ')
          ..write('syncEpoch: $syncEpoch, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('revMapJson: $revMapJson, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('nextAttemptAtMs: $nextAttemptAtMs, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    batchId,
    syncEpoch,
    payloadJson,
    revMapJson,
    attemptCount,
    nextAttemptAtMs,
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncOutboxBatch &&
          other.batchId == this.batchId &&
          other.syncEpoch == this.syncEpoch &&
          other.payloadJson == this.payloadJson &&
          other.revMapJson == this.revMapJson &&
          other.attemptCount == this.attemptCount &&
          other.nextAttemptAtMs == this.nextAttemptAtMs &&
          other.createdAtMs == this.createdAtMs);
}

class SyncOutboxCompanion extends UpdateCompanion<SyncOutboxBatch> {
  final Value<String> batchId;
  final Value<int> syncEpoch;
  final Value<String> payloadJson;
  final Value<String> revMapJson;
  final Value<int> attemptCount;
  final Value<int?> nextAttemptAtMs;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const SyncOutboxCompanion({
    this.batchId = const Value.absent(),
    this.syncEpoch = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.revMapJson = const Value.absent(),
    this.attemptCount = const Value.absent(),
    this.nextAttemptAtMs = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncOutboxCompanion.insert({
    required String batchId,
    required int syncEpoch,
    required String payloadJson,
    required String revMapJson,
    this.attemptCount = const Value.absent(),
    this.nextAttemptAtMs = const Value.absent(),
    required int createdAtMs,
    this.rowid = const Value.absent(),
  }) : batchId = Value(batchId),
       syncEpoch = Value(syncEpoch),
       payloadJson = Value(payloadJson),
       revMapJson = Value(revMapJson),
       createdAtMs = Value(createdAtMs);
  static Insertable<SyncOutboxBatch> custom({
    Expression<String>? batchId,
    Expression<int>? syncEpoch,
    Expression<String>? payloadJson,
    Expression<String>? revMapJson,
    Expression<int>? attemptCount,
    Expression<int>? nextAttemptAtMs,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (batchId != null) 'batch_id': batchId,
      if (syncEpoch != null) 'sync_epoch': syncEpoch,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (revMapJson != null) 'rev_map_json': revMapJson,
      if (attemptCount != null) 'attempt_count': attemptCount,
      if (nextAttemptAtMs != null) 'next_attempt_at_ms': nextAttemptAtMs,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncOutboxCompanion copyWith({
    Value<String>? batchId,
    Value<int>? syncEpoch,
    Value<String>? payloadJson,
    Value<String>? revMapJson,
    Value<int>? attemptCount,
    Value<int?>? nextAttemptAtMs,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return SyncOutboxCompanion(
      batchId: batchId ?? this.batchId,
      syncEpoch: syncEpoch ?? this.syncEpoch,
      payloadJson: payloadJson ?? this.payloadJson,
      revMapJson: revMapJson ?? this.revMapJson,
      attemptCount: attemptCount ?? this.attemptCount,
      nextAttemptAtMs: nextAttemptAtMs ?? this.nextAttemptAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (syncEpoch.present) {
      map['sync_epoch'] = Variable<int>(syncEpoch.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (revMapJson.present) {
      map['rev_map_json'] = Variable<String>(revMapJson.value);
    }
    if (attemptCount.present) {
      map['attempt_count'] = Variable<int>(attemptCount.value);
    }
    if (nextAttemptAtMs.present) {
      map['next_attempt_at_ms'] = Variable<int>(nextAttemptAtMs.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncOutboxCompanion(')
          ..write('batchId: $batchId, ')
          ..write('syncEpoch: $syncEpoch, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('revMapJson: $revMapJson, ')
          ..write('attemptCount: $attemptCount, ')
          ..write('nextAttemptAtMs: $nextAttemptAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncInboxTable extends SyncInbox
    with TableInfo<$SyncInboxTable, SyncInboxEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncInboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _seqNoMeta = const VerificationMeta('seqNo');
  @override
  late final GeneratedColumn<int> seqNo = GeneratedColumn<int>(
    'seq_no',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityMeta = const VerificationMeta('entity');
  @override
  late final GeneratedColumn<String> entity = GeneratedColumn<String>(
    'entity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowIdMeta = const VerificationMeta('rowId');
  @override
  late final GeneratedColumn<String> rowId = GeneratedColumn<String>(
    'row_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _watermarkMeta = const VerificationMeta(
    'watermark',
  );
  @override
  late final GeneratedColumn<int> watermark = GeneratedColumn<int>(
    'watermark',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    seqNo,
    sessionId,
    kind,
    entity,
    rowId,
    payloadJson,
    watermark,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_inbox';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncInboxEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('seq_no')) {
      context.handle(
        _seqNoMeta,
        seqNo.isAcceptableOrUnknown(data['seq_no']!, _seqNoMeta),
      );
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('entity')) {
      context.handle(
        _entityMeta,
        entity.isAcceptableOrUnknown(data['entity']!, _entityMeta),
      );
    } else if (isInserting) {
      context.missing(_entityMeta);
    }
    if (data.containsKey('row_id')) {
      context.handle(
        _rowIdMeta,
        rowId.isAcceptableOrUnknown(data['row_id']!, _rowIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rowIdMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('watermark')) {
      context.handle(
        _watermarkMeta,
        watermark.isAcceptableOrUnknown(data['watermark']!, _watermarkMeta),
      );
    } else if (isInserting) {
      context.missing(_watermarkMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {seqNo};
  @override
  SyncInboxEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncInboxEntry(
      seqNo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq_no'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      entity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity'],
      )!,
      rowId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      watermark: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}watermark'],
      )!,
    );
  }

  @override
  $SyncInboxTable createAlias(String alias) {
    return $SyncInboxTable(attachedDatabase, alias);
  }
}

class SyncInboxEntry extends DataClass implements Insertable<SyncInboxEntry> {
  final int seqNo;
  final String sessionId;
  final String kind;
  final String entity;
  final String rowId;
  final String payloadJson;

  /// PULL: `next_cursor`；SNAPSHOT: `snapshot_watermark`。
  final int watermark;
  const SyncInboxEntry({
    required this.seqNo,
    required this.sessionId,
    required this.kind,
    required this.entity,
    required this.rowId,
    required this.payloadJson,
    required this.watermark,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['seq_no'] = Variable<int>(seqNo);
    map['session_id'] = Variable<String>(sessionId);
    map['kind'] = Variable<String>(kind);
    map['entity'] = Variable<String>(entity);
    map['row_id'] = Variable<String>(rowId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['watermark'] = Variable<int>(watermark);
    return map;
  }

  SyncInboxCompanion toCompanion(bool nullToAbsent) {
    return SyncInboxCompanion(
      seqNo: Value(seqNo),
      sessionId: Value(sessionId),
      kind: Value(kind),
      entity: Value(entity),
      rowId: Value(rowId),
      payloadJson: Value(payloadJson),
      watermark: Value(watermark),
    );
  }

  factory SyncInboxEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncInboxEntry(
      seqNo: serializer.fromJson<int>(json['seqNo']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      kind: serializer.fromJson<String>(json['kind']),
      entity: serializer.fromJson<String>(json['entity']),
      rowId: serializer.fromJson<String>(json['rowId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      watermark: serializer.fromJson<int>(json['watermark']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'seqNo': serializer.toJson<int>(seqNo),
      'sessionId': serializer.toJson<String>(sessionId),
      'kind': serializer.toJson<String>(kind),
      'entity': serializer.toJson<String>(entity),
      'rowId': serializer.toJson<String>(rowId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'watermark': serializer.toJson<int>(watermark),
    };
  }

  SyncInboxEntry copyWith({
    int? seqNo,
    String? sessionId,
    String? kind,
    String? entity,
    String? rowId,
    String? payloadJson,
    int? watermark,
  }) => SyncInboxEntry(
    seqNo: seqNo ?? this.seqNo,
    sessionId: sessionId ?? this.sessionId,
    kind: kind ?? this.kind,
    entity: entity ?? this.entity,
    rowId: rowId ?? this.rowId,
    payloadJson: payloadJson ?? this.payloadJson,
    watermark: watermark ?? this.watermark,
  );
  SyncInboxEntry copyWithCompanion(SyncInboxCompanion data) {
    return SyncInboxEntry(
      seqNo: data.seqNo.present ? data.seqNo.value : this.seqNo,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      kind: data.kind.present ? data.kind.value : this.kind,
      entity: data.entity.present ? data.entity.value : this.entity,
      rowId: data.rowId.present ? data.rowId.value : this.rowId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      watermark: data.watermark.present ? data.watermark.value : this.watermark,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncInboxEntry(')
          ..write('seqNo: $seqNo, ')
          ..write('sessionId: $sessionId, ')
          ..write('kind: $kind, ')
          ..write('entity: $entity, ')
          ..write('rowId: $rowId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('watermark: $watermark')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    seqNo,
    sessionId,
    kind,
    entity,
    rowId,
    payloadJson,
    watermark,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncInboxEntry &&
          other.seqNo == this.seqNo &&
          other.sessionId == this.sessionId &&
          other.kind == this.kind &&
          other.entity == this.entity &&
          other.rowId == this.rowId &&
          other.payloadJson == this.payloadJson &&
          other.watermark == this.watermark);
}

class SyncInboxCompanion extends UpdateCompanion<SyncInboxEntry> {
  final Value<int> seqNo;
  final Value<String> sessionId;
  final Value<String> kind;
  final Value<String> entity;
  final Value<String> rowId;
  final Value<String> payloadJson;
  final Value<int> watermark;
  const SyncInboxCompanion({
    this.seqNo = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.kind = const Value.absent(),
    this.entity = const Value.absent(),
    this.rowId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.watermark = const Value.absent(),
  });
  SyncInboxCompanion.insert({
    this.seqNo = const Value.absent(),
    required String sessionId,
    required String kind,
    required String entity,
    required String rowId,
    required String payloadJson,
    required int watermark,
  }) : sessionId = Value(sessionId),
       kind = Value(kind),
       entity = Value(entity),
       rowId = Value(rowId),
       payloadJson = Value(payloadJson),
       watermark = Value(watermark);
  static Insertable<SyncInboxEntry> custom({
    Expression<int>? seqNo,
    Expression<String>? sessionId,
    Expression<String>? kind,
    Expression<String>? entity,
    Expression<String>? rowId,
    Expression<String>? payloadJson,
    Expression<int>? watermark,
  }) {
    return RawValuesInsertable({
      if (seqNo != null) 'seq_no': seqNo,
      if (sessionId != null) 'session_id': sessionId,
      if (kind != null) 'kind': kind,
      if (entity != null) 'entity': entity,
      if (rowId != null) 'row_id': rowId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (watermark != null) 'watermark': watermark,
    });
  }

  SyncInboxCompanion copyWith({
    Value<int>? seqNo,
    Value<String>? sessionId,
    Value<String>? kind,
    Value<String>? entity,
    Value<String>? rowId,
    Value<String>? payloadJson,
    Value<int>? watermark,
  }) {
    return SyncInboxCompanion(
      seqNo: seqNo ?? this.seqNo,
      sessionId: sessionId ?? this.sessionId,
      kind: kind ?? this.kind,
      entity: entity ?? this.entity,
      rowId: rowId ?? this.rowId,
      payloadJson: payloadJson ?? this.payloadJson,
      watermark: watermark ?? this.watermark,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (seqNo.present) {
      map['seq_no'] = Variable<int>(seqNo.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (entity.present) {
      map['entity'] = Variable<String>(entity.value);
    }
    if (rowId.present) {
      map['row_id'] = Variable<String>(rowId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (watermark.present) {
      map['watermark'] = Variable<int>(watermark.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncInboxCompanion(')
          ..write('seqNo: $seqNo, ')
          ..write('sessionId: $sessionId, ')
          ..write('kind: $kind, ')
          ..write('entity: $entity, ')
          ..write('rowId: $rowId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('watermark: $watermark')
          ..write(')'))
        .toString();
  }
}

class $SyncConflictsTable extends SyncConflicts
    with TableInfo<$SyncConflictsTable, SyncConflict> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncConflictsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverConflictIdMeta = const VerificationMeta(
    'serverConflictId',
  );
  @override
  late final GeneratedColumn<String> serverConflictId = GeneratedColumn<String>(
    'server_conflict_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _entityMeta = const VerificationMeta('entity');
  @override
  late final GeneratedColumn<String> entity = GeneratedColumn<String>(
    'entity',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rowIdMeta = const VerificationMeta('rowId');
  @override
  late final GeneratedColumn<String> rowId = GeneratedColumn<String>(
    'row_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
    'state',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolutionMeta = const VerificationMeta(
    'resolution',
  );
  @override
  late final GeneratedColumn<String> resolution = GeneratedColumn<String>(
    'resolution',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _invalidatedReasonMeta = const VerificationMeta(
    'invalidatedReason',
  );
  @override
  late final GeneratedColumn<String> invalidatedReason =
      GeneratedColumn<String>(
        'invalidated_reason',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _baseVersionMeta = const VerificationMeta(
    'baseVersion',
  );
  @override
  late final GeneratedColumn<int> baseVersion = GeneratedColumn<int>(
    'base_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<int> serverVersion = GeneratedColumn<int>(
    'server_version',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _localRowJsonMeta = const VerificationMeta(
    'localRowJson',
  );
  @override
  late final GeneratedColumn<String> localRowJson = GeneratedColumn<String>(
    'local_row_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverRowJsonMeta = const VerificationMeta(
    'serverRowJson',
  );
  @override
  late final GeneratedColumn<String> serverRowJson = GeneratedColumn<String>(
    'server_row_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _diffFieldsJsonMeta = const VerificationMeta(
    'diffFieldsJson',
  );
  @override
  late final GeneratedColumn<String> diffFieldsJson = GeneratedColumn<String>(
    'diff_fields_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _remoteActorUserIdMeta = const VerificationMeta(
    'remoteActorUserId',
  );
  @override
  late final GeneratedColumn<String> remoteActorUserId =
      GeneratedColumn<String>(
        'remote_actor_user_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _remoteActorNameMeta = const VerificationMeta(
    'remoteActorName',
  );
  @override
  late final GeneratedColumn<String> remoteActorName = GeneratedColumn<String>(
    'remote_actor_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteDeviceIdMeta = const VerificationMeta(
    'remoteDeviceId',
  );
  @override
  late final GeneratedColumn<String> remoteDeviceId = GeneratedColumn<String>(
    'remote_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteUpdatedAtMsMeta = const VerificationMeta(
    'remoteUpdatedAtMs',
  );
  @override
  late final GeneratedColumn<int> remoteUpdatedAtMs = GeneratedColumn<int>(
    'remote_updated_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _openedAtMsMeta = const VerificationMeta(
    'openedAtMs',
  );
  @override
  late final GeneratedColumn<int> openedAtMs = GeneratedColumn<int>(
    'opened_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _resolvedAtMsMeta = const VerificationMeta(
    'resolvedAtMs',
  );
  @override
  late final GeneratedColumn<int> resolvedAtMs = GeneratedColumn<int>(
    'resolved_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resolvedByNameMeta = const VerificationMeta(
    'resolvedByName',
  );
  @override
  late final GeneratedColumn<String> resolvedByName = GeneratedColumn<String>(
    'resolved_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _serverUpdatedAtMsMeta = const VerificationMeta(
    'serverUpdatedAtMs',
  );
  @override
  late final GeneratedColumn<int> serverUpdatedAtMs = GeneratedColumn<int>(
    'server_updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverConflictId,
    entity,
    rowId,
    kind,
    state,
    resolution,
    invalidatedReason,
    baseVersion,
    serverVersion,
    localRowJson,
    serverRowJson,
    diffFieldsJson,
    remoteActorUserId,
    remoteActorName,
    remoteDeviceId,
    remoteUpdatedAtMs,
    openedAtMs,
    resolvedAtMs,
    resolvedByName,
    serverUpdatedAtMs,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_conflicts';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncConflict> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_conflict_id')) {
      context.handle(
        _serverConflictIdMeta,
        serverConflictId.isAcceptableOrUnknown(
          data['server_conflict_id']!,
          _serverConflictIdMeta,
        ),
      );
    }
    if (data.containsKey('entity')) {
      context.handle(
        _entityMeta,
        entity.isAcceptableOrUnknown(data['entity']!, _entityMeta),
      );
    } else if (isInserting) {
      context.missing(_entityMeta);
    }
    if (data.containsKey('row_id')) {
      context.handle(
        _rowIdMeta,
        rowId.isAcceptableOrUnknown(data['row_id']!, _rowIdMeta),
      );
    } else if (isInserting) {
      context.missing(_rowIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('resolution')) {
      context.handle(
        _resolutionMeta,
        resolution.isAcceptableOrUnknown(data['resolution']!, _resolutionMeta),
      );
    }
    if (data.containsKey('invalidated_reason')) {
      context.handle(
        _invalidatedReasonMeta,
        invalidatedReason.isAcceptableOrUnknown(
          data['invalidated_reason']!,
          _invalidatedReasonMeta,
        ),
      );
    }
    if (data.containsKey('base_version')) {
      context.handle(
        _baseVersionMeta,
        baseVersion.isAcceptableOrUnknown(
          data['base_version']!,
          _baseVersionMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_baseVersionMeta);
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('local_row_json')) {
      context.handle(
        _localRowJsonMeta,
        localRowJson.isAcceptableOrUnknown(
          data['local_row_json']!,
          _localRowJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_localRowJsonMeta);
    }
    if (data.containsKey('server_row_json')) {
      context.handle(
        _serverRowJsonMeta,
        serverRowJson.isAcceptableOrUnknown(
          data['server_row_json']!,
          _serverRowJsonMeta,
        ),
      );
    }
    if (data.containsKey('diff_fields_json')) {
      context.handle(
        _diffFieldsJsonMeta,
        diffFieldsJson.isAcceptableOrUnknown(
          data['diff_fields_json']!,
          _diffFieldsJsonMeta,
        ),
      );
    }
    if (data.containsKey('remote_actor_user_id')) {
      context.handle(
        _remoteActorUserIdMeta,
        remoteActorUserId.isAcceptableOrUnknown(
          data['remote_actor_user_id']!,
          _remoteActorUserIdMeta,
        ),
      );
    }
    if (data.containsKey('remote_actor_name')) {
      context.handle(
        _remoteActorNameMeta,
        remoteActorName.isAcceptableOrUnknown(
          data['remote_actor_name']!,
          _remoteActorNameMeta,
        ),
      );
    }
    if (data.containsKey('remote_device_id')) {
      context.handle(
        _remoteDeviceIdMeta,
        remoteDeviceId.isAcceptableOrUnknown(
          data['remote_device_id']!,
          _remoteDeviceIdMeta,
        ),
      );
    }
    if (data.containsKey('remote_updated_at_ms')) {
      context.handle(
        _remoteUpdatedAtMsMeta,
        remoteUpdatedAtMs.isAcceptableOrUnknown(
          data['remote_updated_at_ms']!,
          _remoteUpdatedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('opened_at_ms')) {
      context.handle(
        _openedAtMsMeta,
        openedAtMs.isAcceptableOrUnknown(
          data['opened_at_ms']!,
          _openedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_openedAtMsMeta);
    }
    if (data.containsKey('resolved_at_ms')) {
      context.handle(
        _resolvedAtMsMeta,
        resolvedAtMs.isAcceptableOrUnknown(
          data['resolved_at_ms']!,
          _resolvedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('resolved_by_name')) {
      context.handle(
        _resolvedByNameMeta,
        resolvedByName.isAcceptableOrUnknown(
          data['resolved_by_name']!,
          _resolvedByNameMeta,
        ),
      );
    }
    if (data.containsKey('server_updated_at_ms')) {
      context.handle(
        _serverUpdatedAtMsMeta,
        serverUpdatedAtMs.isAcceptableOrUnknown(
          data['server_updated_at_ms']!,
          _serverUpdatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_serverUpdatedAtMsMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncConflict map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncConflict(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverConflictId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_conflict_id'],
      ),
      entity: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity'],
      )!,
      rowId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}row_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      resolution: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolution'],
      ),
      invalidatedReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}invalidated_reason'],
      ),
      baseVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}base_version'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_version'],
      ),
      localRowJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_row_json'],
      )!,
      serverRowJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_row_json'],
      ),
      diffFieldsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}diff_fields_json'],
      )!,
      remoteActorUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_actor_user_id'],
      ),
      remoteActorName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_actor_name'],
      ),
      remoteDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_device_id'],
      ),
      remoteUpdatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}remote_updated_at_ms'],
      ),
      openedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}opened_at_ms'],
      )!,
      resolvedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}resolved_at_ms'],
      ),
      resolvedByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}resolved_by_name'],
      ),
      serverUpdatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}server_updated_at_ms'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $SyncConflictsTable createAlias(String alias) {
    return $SyncConflictsTable(attachedDatabase, alias);
  }
}

class SyncConflict extends DataClass implements Insertable<SyncConflict> {
  /// 本地 UUIDv7。
  final String id;

  /// 服务端 `conflict_id`；GONE 时为 null。
  final String? serverConflictId;
  final String entity;
  final String rowId;

  /// VERSION_MISMATCH / GONE / ORPHANED。
  final String kind;

  /// OPEN / RESOLVED / INVALIDATED（与服务端三态一致）。
  final String state;

  /// KEEP_SERVER / KEEP_INCOMING / MERGED / RECREATED / DISCARDED。
  final String? resolution;

  /// EPOCH_CHANGED。
  final String? invalidatedReason;

  /// 我方推送时的 `base_version`。
  final int baseVersion;

  /// `server_row.version`；GONE 时为空。
  final int? serverVersion;

  /// 我方完整行快照（本地字段原样）。
  final String localRowJson;

  /// 对端完整行快照；GONE 时为空。
  final String? serverRowJson;

  /// 冲突字段名数组，供 UI 只展示差异。
  final String diffFieldsJson;
  final String? remoteActorUserId;
  final String? remoteActorName;
  final String? remoteDeviceId;
  final int? remoteUpdatedAtMs;
  final int openedAtMs;
  final int? resolvedAtMs;
  final String? resolvedByName;

  /// 服务端 `updated_at`，`changed_since` 游标。
  final int serverUpdatedAtMs;

  /// 用户合并备注，可选。
  final String? note;
  const SyncConflict({
    required this.id,
    this.serverConflictId,
    required this.entity,
    required this.rowId,
    required this.kind,
    required this.state,
    this.resolution,
    this.invalidatedReason,
    required this.baseVersion,
    this.serverVersion,
    required this.localRowJson,
    this.serverRowJson,
    required this.diffFieldsJson,
    this.remoteActorUserId,
    this.remoteActorName,
    this.remoteDeviceId,
    this.remoteUpdatedAtMs,
    required this.openedAtMs,
    this.resolvedAtMs,
    this.resolvedByName,
    required this.serverUpdatedAtMs,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || serverConflictId != null) {
      map['server_conflict_id'] = Variable<String>(serverConflictId);
    }
    map['entity'] = Variable<String>(entity);
    map['row_id'] = Variable<String>(rowId);
    map['kind'] = Variable<String>(kind);
    map['state'] = Variable<String>(state);
    if (!nullToAbsent || resolution != null) {
      map['resolution'] = Variable<String>(resolution);
    }
    if (!nullToAbsent || invalidatedReason != null) {
      map['invalidated_reason'] = Variable<String>(invalidatedReason);
    }
    map['base_version'] = Variable<int>(baseVersion);
    if (!nullToAbsent || serverVersion != null) {
      map['server_version'] = Variable<int>(serverVersion);
    }
    map['local_row_json'] = Variable<String>(localRowJson);
    if (!nullToAbsent || serverRowJson != null) {
      map['server_row_json'] = Variable<String>(serverRowJson);
    }
    map['diff_fields_json'] = Variable<String>(diffFieldsJson);
    if (!nullToAbsent || remoteActorUserId != null) {
      map['remote_actor_user_id'] = Variable<String>(remoteActorUserId);
    }
    if (!nullToAbsent || remoteActorName != null) {
      map['remote_actor_name'] = Variable<String>(remoteActorName);
    }
    if (!nullToAbsent || remoteDeviceId != null) {
      map['remote_device_id'] = Variable<String>(remoteDeviceId);
    }
    if (!nullToAbsent || remoteUpdatedAtMs != null) {
      map['remote_updated_at_ms'] = Variable<int>(remoteUpdatedAtMs);
    }
    map['opened_at_ms'] = Variable<int>(openedAtMs);
    if (!nullToAbsent || resolvedAtMs != null) {
      map['resolved_at_ms'] = Variable<int>(resolvedAtMs);
    }
    if (!nullToAbsent || resolvedByName != null) {
      map['resolved_by_name'] = Variable<String>(resolvedByName);
    }
    map['server_updated_at_ms'] = Variable<int>(serverUpdatedAtMs);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  SyncConflictsCompanion toCompanion(bool nullToAbsent) {
    return SyncConflictsCompanion(
      id: Value(id),
      serverConflictId: serverConflictId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverConflictId),
      entity: Value(entity),
      rowId: Value(rowId),
      kind: Value(kind),
      state: Value(state),
      resolution: resolution == null && nullToAbsent
          ? const Value.absent()
          : Value(resolution),
      invalidatedReason: invalidatedReason == null && nullToAbsent
          ? const Value.absent()
          : Value(invalidatedReason),
      baseVersion: Value(baseVersion),
      serverVersion: serverVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(serverVersion),
      localRowJson: Value(localRowJson),
      serverRowJson: serverRowJson == null && nullToAbsent
          ? const Value.absent()
          : Value(serverRowJson),
      diffFieldsJson: Value(diffFieldsJson),
      remoteActorUserId: remoteActorUserId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteActorUserId),
      remoteActorName: remoteActorName == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteActorName),
      remoteDeviceId: remoteDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteDeviceId),
      remoteUpdatedAtMs: remoteUpdatedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteUpdatedAtMs),
      openedAtMs: Value(openedAtMs),
      resolvedAtMs: resolvedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedAtMs),
      resolvedByName: resolvedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedByName),
      serverUpdatedAtMs: Value(serverUpdatedAtMs),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory SyncConflict.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncConflict(
      id: serializer.fromJson<String>(json['id']),
      serverConflictId: serializer.fromJson<String?>(json['serverConflictId']),
      entity: serializer.fromJson<String>(json['entity']),
      rowId: serializer.fromJson<String>(json['rowId']),
      kind: serializer.fromJson<String>(json['kind']),
      state: serializer.fromJson<String>(json['state']),
      resolution: serializer.fromJson<String?>(json['resolution']),
      invalidatedReason: serializer.fromJson<String?>(
        json['invalidatedReason'],
      ),
      baseVersion: serializer.fromJson<int>(json['baseVersion']),
      serverVersion: serializer.fromJson<int?>(json['serverVersion']),
      localRowJson: serializer.fromJson<String>(json['localRowJson']),
      serverRowJson: serializer.fromJson<String?>(json['serverRowJson']),
      diffFieldsJson: serializer.fromJson<String>(json['diffFieldsJson']),
      remoteActorUserId: serializer.fromJson<String?>(
        json['remoteActorUserId'],
      ),
      remoteActorName: serializer.fromJson<String?>(json['remoteActorName']),
      remoteDeviceId: serializer.fromJson<String?>(json['remoteDeviceId']),
      remoteUpdatedAtMs: serializer.fromJson<int?>(json['remoteUpdatedAtMs']),
      openedAtMs: serializer.fromJson<int>(json['openedAtMs']),
      resolvedAtMs: serializer.fromJson<int?>(json['resolvedAtMs']),
      resolvedByName: serializer.fromJson<String?>(json['resolvedByName']),
      serverUpdatedAtMs: serializer.fromJson<int>(json['serverUpdatedAtMs']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverConflictId': serializer.toJson<String?>(serverConflictId),
      'entity': serializer.toJson<String>(entity),
      'rowId': serializer.toJson<String>(rowId),
      'kind': serializer.toJson<String>(kind),
      'state': serializer.toJson<String>(state),
      'resolution': serializer.toJson<String?>(resolution),
      'invalidatedReason': serializer.toJson<String?>(invalidatedReason),
      'baseVersion': serializer.toJson<int>(baseVersion),
      'serverVersion': serializer.toJson<int?>(serverVersion),
      'localRowJson': serializer.toJson<String>(localRowJson),
      'serverRowJson': serializer.toJson<String?>(serverRowJson),
      'diffFieldsJson': serializer.toJson<String>(diffFieldsJson),
      'remoteActorUserId': serializer.toJson<String?>(remoteActorUserId),
      'remoteActorName': serializer.toJson<String?>(remoteActorName),
      'remoteDeviceId': serializer.toJson<String?>(remoteDeviceId),
      'remoteUpdatedAtMs': serializer.toJson<int?>(remoteUpdatedAtMs),
      'openedAtMs': serializer.toJson<int>(openedAtMs),
      'resolvedAtMs': serializer.toJson<int?>(resolvedAtMs),
      'resolvedByName': serializer.toJson<String?>(resolvedByName),
      'serverUpdatedAtMs': serializer.toJson<int>(serverUpdatedAtMs),
      'note': serializer.toJson<String?>(note),
    };
  }

  SyncConflict copyWith({
    String? id,
    Value<String?> serverConflictId = const Value.absent(),
    String? entity,
    String? rowId,
    String? kind,
    String? state,
    Value<String?> resolution = const Value.absent(),
    Value<String?> invalidatedReason = const Value.absent(),
    int? baseVersion,
    Value<int?> serverVersion = const Value.absent(),
    String? localRowJson,
    Value<String?> serverRowJson = const Value.absent(),
    String? diffFieldsJson,
    Value<String?> remoteActorUserId = const Value.absent(),
    Value<String?> remoteActorName = const Value.absent(),
    Value<String?> remoteDeviceId = const Value.absent(),
    Value<int?> remoteUpdatedAtMs = const Value.absent(),
    int? openedAtMs,
    Value<int?> resolvedAtMs = const Value.absent(),
    Value<String?> resolvedByName = const Value.absent(),
    int? serverUpdatedAtMs,
    Value<String?> note = const Value.absent(),
  }) => SyncConflict(
    id: id ?? this.id,
    serverConflictId: serverConflictId.present
        ? serverConflictId.value
        : this.serverConflictId,
    entity: entity ?? this.entity,
    rowId: rowId ?? this.rowId,
    kind: kind ?? this.kind,
    state: state ?? this.state,
    resolution: resolution.present ? resolution.value : this.resolution,
    invalidatedReason: invalidatedReason.present
        ? invalidatedReason.value
        : this.invalidatedReason,
    baseVersion: baseVersion ?? this.baseVersion,
    serverVersion: serverVersion.present
        ? serverVersion.value
        : this.serverVersion,
    localRowJson: localRowJson ?? this.localRowJson,
    serverRowJson: serverRowJson.present
        ? serverRowJson.value
        : this.serverRowJson,
    diffFieldsJson: diffFieldsJson ?? this.diffFieldsJson,
    remoteActorUserId: remoteActorUserId.present
        ? remoteActorUserId.value
        : this.remoteActorUserId,
    remoteActorName: remoteActorName.present
        ? remoteActorName.value
        : this.remoteActorName,
    remoteDeviceId: remoteDeviceId.present
        ? remoteDeviceId.value
        : this.remoteDeviceId,
    remoteUpdatedAtMs: remoteUpdatedAtMs.present
        ? remoteUpdatedAtMs.value
        : this.remoteUpdatedAtMs,
    openedAtMs: openedAtMs ?? this.openedAtMs,
    resolvedAtMs: resolvedAtMs.present ? resolvedAtMs.value : this.resolvedAtMs,
    resolvedByName: resolvedByName.present
        ? resolvedByName.value
        : this.resolvedByName,
    serverUpdatedAtMs: serverUpdatedAtMs ?? this.serverUpdatedAtMs,
    note: note.present ? note.value : this.note,
  );
  SyncConflict copyWithCompanion(SyncConflictsCompanion data) {
    return SyncConflict(
      id: data.id.present ? data.id.value : this.id,
      serverConflictId: data.serverConflictId.present
          ? data.serverConflictId.value
          : this.serverConflictId,
      entity: data.entity.present ? data.entity.value : this.entity,
      rowId: data.rowId.present ? data.rowId.value : this.rowId,
      kind: data.kind.present ? data.kind.value : this.kind,
      state: data.state.present ? data.state.value : this.state,
      resolution: data.resolution.present
          ? data.resolution.value
          : this.resolution,
      invalidatedReason: data.invalidatedReason.present
          ? data.invalidatedReason.value
          : this.invalidatedReason,
      baseVersion: data.baseVersion.present
          ? data.baseVersion.value
          : this.baseVersion,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      localRowJson: data.localRowJson.present
          ? data.localRowJson.value
          : this.localRowJson,
      serverRowJson: data.serverRowJson.present
          ? data.serverRowJson.value
          : this.serverRowJson,
      diffFieldsJson: data.diffFieldsJson.present
          ? data.diffFieldsJson.value
          : this.diffFieldsJson,
      remoteActorUserId: data.remoteActorUserId.present
          ? data.remoteActorUserId.value
          : this.remoteActorUserId,
      remoteActorName: data.remoteActorName.present
          ? data.remoteActorName.value
          : this.remoteActorName,
      remoteDeviceId: data.remoteDeviceId.present
          ? data.remoteDeviceId.value
          : this.remoteDeviceId,
      remoteUpdatedAtMs: data.remoteUpdatedAtMs.present
          ? data.remoteUpdatedAtMs.value
          : this.remoteUpdatedAtMs,
      openedAtMs: data.openedAtMs.present
          ? data.openedAtMs.value
          : this.openedAtMs,
      resolvedAtMs: data.resolvedAtMs.present
          ? data.resolvedAtMs.value
          : this.resolvedAtMs,
      resolvedByName: data.resolvedByName.present
          ? data.resolvedByName.value
          : this.resolvedByName,
      serverUpdatedAtMs: data.serverUpdatedAtMs.present
          ? data.serverUpdatedAtMs.value
          : this.serverUpdatedAtMs,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflict(')
          ..write('id: $id, ')
          ..write('serverConflictId: $serverConflictId, ')
          ..write('entity: $entity, ')
          ..write('rowId: $rowId, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('resolution: $resolution, ')
          ..write('invalidatedReason: $invalidatedReason, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('localRowJson: $localRowJson, ')
          ..write('serverRowJson: $serverRowJson, ')
          ..write('diffFieldsJson: $diffFieldsJson, ')
          ..write('remoteActorUserId: $remoteActorUserId, ')
          ..write('remoteActorName: $remoteActorName, ')
          ..write('remoteDeviceId: $remoteDeviceId, ')
          ..write('remoteUpdatedAtMs: $remoteUpdatedAtMs, ')
          ..write('openedAtMs: $openedAtMs, ')
          ..write('resolvedAtMs: $resolvedAtMs, ')
          ..write('resolvedByName: $resolvedByName, ')
          ..write('serverUpdatedAtMs: $serverUpdatedAtMs, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    serverConflictId,
    entity,
    rowId,
    kind,
    state,
    resolution,
    invalidatedReason,
    baseVersion,
    serverVersion,
    localRowJson,
    serverRowJson,
    diffFieldsJson,
    remoteActorUserId,
    remoteActorName,
    remoteDeviceId,
    remoteUpdatedAtMs,
    openedAtMs,
    resolvedAtMs,
    resolvedByName,
    serverUpdatedAtMs,
    note,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncConflict &&
          other.id == this.id &&
          other.serverConflictId == this.serverConflictId &&
          other.entity == this.entity &&
          other.rowId == this.rowId &&
          other.kind == this.kind &&
          other.state == this.state &&
          other.resolution == this.resolution &&
          other.invalidatedReason == this.invalidatedReason &&
          other.baseVersion == this.baseVersion &&
          other.serverVersion == this.serverVersion &&
          other.localRowJson == this.localRowJson &&
          other.serverRowJson == this.serverRowJson &&
          other.diffFieldsJson == this.diffFieldsJson &&
          other.remoteActorUserId == this.remoteActorUserId &&
          other.remoteActorName == this.remoteActorName &&
          other.remoteDeviceId == this.remoteDeviceId &&
          other.remoteUpdatedAtMs == this.remoteUpdatedAtMs &&
          other.openedAtMs == this.openedAtMs &&
          other.resolvedAtMs == this.resolvedAtMs &&
          other.resolvedByName == this.resolvedByName &&
          other.serverUpdatedAtMs == this.serverUpdatedAtMs &&
          other.note == this.note);
}

class SyncConflictsCompanion extends UpdateCompanion<SyncConflict> {
  final Value<String> id;
  final Value<String?> serverConflictId;
  final Value<String> entity;
  final Value<String> rowId;
  final Value<String> kind;
  final Value<String> state;
  final Value<String?> resolution;
  final Value<String?> invalidatedReason;
  final Value<int> baseVersion;
  final Value<int?> serverVersion;
  final Value<String> localRowJson;
  final Value<String?> serverRowJson;
  final Value<String> diffFieldsJson;
  final Value<String?> remoteActorUserId;
  final Value<String?> remoteActorName;
  final Value<String?> remoteDeviceId;
  final Value<int?> remoteUpdatedAtMs;
  final Value<int> openedAtMs;
  final Value<int?> resolvedAtMs;
  final Value<String?> resolvedByName;
  final Value<int> serverUpdatedAtMs;
  final Value<String?> note;
  final Value<int> rowid;
  const SyncConflictsCompanion({
    this.id = const Value.absent(),
    this.serverConflictId = const Value.absent(),
    this.entity = const Value.absent(),
    this.rowId = const Value.absent(),
    this.kind = const Value.absent(),
    this.state = const Value.absent(),
    this.resolution = const Value.absent(),
    this.invalidatedReason = const Value.absent(),
    this.baseVersion = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.localRowJson = const Value.absent(),
    this.serverRowJson = const Value.absent(),
    this.diffFieldsJson = const Value.absent(),
    this.remoteActorUserId = const Value.absent(),
    this.remoteActorName = const Value.absent(),
    this.remoteDeviceId = const Value.absent(),
    this.remoteUpdatedAtMs = const Value.absent(),
    this.openedAtMs = const Value.absent(),
    this.resolvedAtMs = const Value.absent(),
    this.resolvedByName = const Value.absent(),
    this.serverUpdatedAtMs = const Value.absent(),
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncConflictsCompanion.insert({
    required String id,
    this.serverConflictId = const Value.absent(),
    required String entity,
    required String rowId,
    required String kind,
    required String state,
    this.resolution = const Value.absent(),
    this.invalidatedReason = const Value.absent(),
    required int baseVersion,
    this.serverVersion = const Value.absent(),
    required String localRowJson,
    this.serverRowJson = const Value.absent(),
    this.diffFieldsJson = const Value.absent(),
    this.remoteActorUserId = const Value.absent(),
    this.remoteActorName = const Value.absent(),
    this.remoteDeviceId = const Value.absent(),
    this.remoteUpdatedAtMs = const Value.absent(),
    required int openedAtMs,
    this.resolvedAtMs = const Value.absent(),
    this.resolvedByName = const Value.absent(),
    required int serverUpdatedAtMs,
    this.note = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       entity = Value(entity),
       rowId = Value(rowId),
       kind = Value(kind),
       state = Value(state),
       baseVersion = Value(baseVersion),
       localRowJson = Value(localRowJson),
       openedAtMs = Value(openedAtMs),
       serverUpdatedAtMs = Value(serverUpdatedAtMs);
  static Insertable<SyncConflict> custom({
    Expression<String>? id,
    Expression<String>? serverConflictId,
    Expression<String>? entity,
    Expression<String>? rowId,
    Expression<String>? kind,
    Expression<String>? state,
    Expression<String>? resolution,
    Expression<String>? invalidatedReason,
    Expression<int>? baseVersion,
    Expression<int>? serverVersion,
    Expression<String>? localRowJson,
    Expression<String>? serverRowJson,
    Expression<String>? diffFieldsJson,
    Expression<String>? remoteActorUserId,
    Expression<String>? remoteActorName,
    Expression<String>? remoteDeviceId,
    Expression<int>? remoteUpdatedAtMs,
    Expression<int>? openedAtMs,
    Expression<int>? resolvedAtMs,
    Expression<String>? resolvedByName,
    Expression<int>? serverUpdatedAtMs,
    Expression<String>? note,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverConflictId != null) 'server_conflict_id': serverConflictId,
      if (entity != null) 'entity': entity,
      if (rowId != null) 'row_id': rowId,
      if (kind != null) 'kind': kind,
      if (state != null) 'state': state,
      if (resolution != null) 'resolution': resolution,
      if (invalidatedReason != null) 'invalidated_reason': invalidatedReason,
      if (baseVersion != null) 'base_version': baseVersion,
      if (serverVersion != null) 'server_version': serverVersion,
      if (localRowJson != null) 'local_row_json': localRowJson,
      if (serverRowJson != null) 'server_row_json': serverRowJson,
      if (diffFieldsJson != null) 'diff_fields_json': diffFieldsJson,
      if (remoteActorUserId != null) 'remote_actor_user_id': remoteActorUserId,
      if (remoteActorName != null) 'remote_actor_name': remoteActorName,
      if (remoteDeviceId != null) 'remote_device_id': remoteDeviceId,
      if (remoteUpdatedAtMs != null) 'remote_updated_at_ms': remoteUpdatedAtMs,
      if (openedAtMs != null) 'opened_at_ms': openedAtMs,
      if (resolvedAtMs != null) 'resolved_at_ms': resolvedAtMs,
      if (resolvedByName != null) 'resolved_by_name': resolvedByName,
      if (serverUpdatedAtMs != null) 'server_updated_at_ms': serverUpdatedAtMs,
      if (note != null) 'note': note,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncConflictsCompanion copyWith({
    Value<String>? id,
    Value<String?>? serverConflictId,
    Value<String>? entity,
    Value<String>? rowId,
    Value<String>? kind,
    Value<String>? state,
    Value<String?>? resolution,
    Value<String?>? invalidatedReason,
    Value<int>? baseVersion,
    Value<int?>? serverVersion,
    Value<String>? localRowJson,
    Value<String?>? serverRowJson,
    Value<String>? diffFieldsJson,
    Value<String?>? remoteActorUserId,
    Value<String?>? remoteActorName,
    Value<String?>? remoteDeviceId,
    Value<int?>? remoteUpdatedAtMs,
    Value<int>? openedAtMs,
    Value<int?>? resolvedAtMs,
    Value<String?>? resolvedByName,
    Value<int>? serverUpdatedAtMs,
    Value<String?>? note,
    Value<int>? rowid,
  }) {
    return SyncConflictsCompanion(
      id: id ?? this.id,
      serverConflictId: serverConflictId ?? this.serverConflictId,
      entity: entity ?? this.entity,
      rowId: rowId ?? this.rowId,
      kind: kind ?? this.kind,
      state: state ?? this.state,
      resolution: resolution ?? this.resolution,
      invalidatedReason: invalidatedReason ?? this.invalidatedReason,
      baseVersion: baseVersion ?? this.baseVersion,
      serverVersion: serverVersion ?? this.serverVersion,
      localRowJson: localRowJson ?? this.localRowJson,
      serverRowJson: serverRowJson ?? this.serverRowJson,
      diffFieldsJson: diffFieldsJson ?? this.diffFieldsJson,
      remoteActorUserId: remoteActorUserId ?? this.remoteActorUserId,
      remoteActorName: remoteActorName ?? this.remoteActorName,
      remoteDeviceId: remoteDeviceId ?? this.remoteDeviceId,
      remoteUpdatedAtMs: remoteUpdatedAtMs ?? this.remoteUpdatedAtMs,
      openedAtMs: openedAtMs ?? this.openedAtMs,
      resolvedAtMs: resolvedAtMs ?? this.resolvedAtMs,
      resolvedByName: resolvedByName ?? this.resolvedByName,
      serverUpdatedAtMs: serverUpdatedAtMs ?? this.serverUpdatedAtMs,
      note: note ?? this.note,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverConflictId.present) {
      map['server_conflict_id'] = Variable<String>(serverConflictId.value);
    }
    if (entity.present) {
      map['entity'] = Variable<String>(entity.value);
    }
    if (rowId.present) {
      map['row_id'] = Variable<String>(rowId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (resolution.present) {
      map['resolution'] = Variable<String>(resolution.value);
    }
    if (invalidatedReason.present) {
      map['invalidated_reason'] = Variable<String>(invalidatedReason.value);
    }
    if (baseVersion.present) {
      map['base_version'] = Variable<int>(baseVersion.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<int>(serverVersion.value);
    }
    if (localRowJson.present) {
      map['local_row_json'] = Variable<String>(localRowJson.value);
    }
    if (serverRowJson.present) {
      map['server_row_json'] = Variable<String>(serverRowJson.value);
    }
    if (diffFieldsJson.present) {
      map['diff_fields_json'] = Variable<String>(diffFieldsJson.value);
    }
    if (remoteActorUserId.present) {
      map['remote_actor_user_id'] = Variable<String>(remoteActorUserId.value);
    }
    if (remoteActorName.present) {
      map['remote_actor_name'] = Variable<String>(remoteActorName.value);
    }
    if (remoteDeviceId.present) {
      map['remote_device_id'] = Variable<String>(remoteDeviceId.value);
    }
    if (remoteUpdatedAtMs.present) {
      map['remote_updated_at_ms'] = Variable<int>(remoteUpdatedAtMs.value);
    }
    if (openedAtMs.present) {
      map['opened_at_ms'] = Variable<int>(openedAtMs.value);
    }
    if (resolvedAtMs.present) {
      map['resolved_at_ms'] = Variable<int>(resolvedAtMs.value);
    }
    if (resolvedByName.present) {
      map['resolved_by_name'] = Variable<String>(resolvedByName.value);
    }
    if (serverUpdatedAtMs.present) {
      map['server_updated_at_ms'] = Variable<int>(serverUpdatedAtMs.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncConflictsCompanion(')
          ..write('id: $id, ')
          ..write('serverConflictId: $serverConflictId, ')
          ..write('entity: $entity, ')
          ..write('rowId: $rowId, ')
          ..write('kind: $kind, ')
          ..write('state: $state, ')
          ..write('resolution: $resolution, ')
          ..write('invalidatedReason: $invalidatedReason, ')
          ..write('baseVersion: $baseVersion, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('localRowJson: $localRowJson, ')
          ..write('serverRowJson: $serverRowJson, ')
          ..write('diffFieldsJson: $diffFieldsJson, ')
          ..write('remoteActorUserId: $remoteActorUserId, ')
          ..write('remoteActorName: $remoteActorName, ')
          ..write('remoteDeviceId: $remoteDeviceId, ')
          ..write('remoteUpdatedAtMs: $remoteUpdatedAtMs, ')
          ..write('openedAtMs: $openedAtMs, ')
          ..write('resolvedAtMs: $resolvedAtMs, ')
          ..write('resolvedByName: $resolvedByName, ')
          ..write('serverUpdatedAtMs: $serverUpdatedAtMs, ')
          ..write('note: $note, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BooksTable extends Books with TableInfo<$BooksTable, Book> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMsMeta = const VerificationMeta(
    'deletedAtMs',
  );
  @override
  late final GeneratedColumn<int> deletedAtMs = GeneratedColumn<int>(
    'deleted_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<int> syncStatus = GeneratedColumn<int>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(SyncStatus.pending),
  );
  static const VerificationMeta _localRevMeta = const VerificationMeta(
    'localRev',
  );
  @override
  late final GeneratedColumn<int> localRev = GeneratedColumn<int>(
    'local_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _missingParentAttemptsMeta =
      const VerificationMeta('missingParentAttempts');
  @override
  late final GeneratedColumn<int> missingParentAttempts = GeneratedColumn<int>(
    'missing_parent_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdByNameMeta = const VerificationMeta(
    'createdByName',
  );
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
    'created_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByNameMeta = const VerificationMeta(
    'updatedByName',
  );
  @override
  late final GeneratedColumn<String> updatedByName = GeneratedColumn<String>(
    'updated_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDeviceIdMeta = const VerificationMeta(
    'lastDeviceId',
  );
  @override
  late final GeneratedColumn<String> lastDeviceId = GeneratedColumn<String>(
    'last_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('CNY'),
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    name,
    currency,
    icon,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'books';
  @override
  VerificationContext validateIntegrity(
    Insertable<Book> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at_ms')) {
      context.handle(
        _deletedAtMsMeta,
        deletedAtMs.isAcceptableOrUnknown(
          data['deleted_at_ms']!,
          _deletedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('local_rev')) {
      context.handle(
        _localRevMeta,
        localRev.isAcceptableOrUnknown(data['local_rev']!, _localRevMeta),
      );
    }
    if (data.containsKey('missing_parent_attempts')) {
      context.handle(
        _missingParentAttemptsMeta,
        missingParentAttempts.isAcceptableOrUnknown(
          data['missing_parent_attempts']!,
          _missingParentAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
        _createdByNameMeta,
        createdByName.isAcceptableOrUnknown(
          data['created_by_name']!,
          _createdByNameMeta,
        ),
      );
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('updated_by_name')) {
      context.handle(
        _updatedByNameMeta,
        updatedByName.isAcceptableOrUnknown(
          data['updated_by_name']!,
          _updatedByNameMeta,
        ),
      );
    }
    if (data.containsKey('last_device_id')) {
      context.handle(
        _lastDeviceIdMeta,
        lastDeviceId.isAcceptableOrUnknown(
          data['last_device_id']!,
          _lastDeviceIdMeta,
        ),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Book map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Book(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at_ms'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_status'],
      )!,
      localRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_rev'],
      )!,
      missingParentAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}missing_parent_attempts'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
      createdByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by_name'],
      ),
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      ),
      updatedByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by_name'],
      ),
      lastDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_device_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $BooksTable createAlias(String alias) {
    return $BooksTable(attachedDatabase, alias);
  }
}

class Book extends DataClass implements Insertable<Book> {
  /// UUIDv7；系统种子数据为确定性 UUIDv5。
  final String id;

  /// 最后一次确认的服务端版本号（base version）。
  ///
  /// 0 = 从未被服务端接受（新建）。只能由 Push ACCEPTED 回写、Pull Apply 或
  /// **用户显式合并**修改，本地编辑绝不改它。
  final int version;
  final bool isDeleted;
  final int? deletedAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  /// 仅客户端维护，不上传。
  final int syncStatus;

  /// 本地写入修订号：每次本地变更 +1，用于 Push 期间并发修改的条件回写。
  /// 仅客户端维护，不上传。
  final int localRev;

  /// 连续收到 `REJECTED / MISSING_PARENT` 的轮数；达到 5 轮置 `sync_status = 3`。
  ///
  /// 必须**持久化**：只在内存里计数的话，App 重启会重置，父记录始终缺失的毒丸行
  /// 会永远重试。仅客户端维护，不上传。
  final int missingParentAttempts;
  final String? createdBy;
  final String? createdByName;
  final String? updatedBy;
  final String? updatedByName;
  final String? lastDeviceId;
  final String name;
  final String currency;
  final String? icon;
  final int sortOrder;
  const Book({
    required this.id,
    required this.version,
    required this.isDeleted,
    this.deletedAtMs,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.syncStatus,
    required this.localRev,
    required this.missingParentAttempts,
    this.createdBy,
    this.createdByName,
    this.updatedBy,
    this.updatedByName,
    this.lastDeviceId,
    required this.name,
    required this.currency,
    this.icon,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAtMs != null) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['sync_status'] = Variable<int>(syncStatus);
    map['local_rev'] = Variable<int>(localRev);
    map['missing_parent_attempts'] = Variable<int>(missingParentAttempts);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    if (!nullToAbsent || createdByName != null) {
      map['created_by_name'] = Variable<String>(createdByName);
    }
    if (!nullToAbsent || updatedBy != null) {
      map['updated_by'] = Variable<String>(updatedBy);
    }
    if (!nullToAbsent || updatedByName != null) {
      map['updated_by_name'] = Variable<String>(updatedByName);
    }
    if (!nullToAbsent || lastDeviceId != null) {
      map['last_device_id'] = Variable<String>(lastDeviceId);
    }
    map['name'] = Variable<String>(name);
    map['currency'] = Variable<String>(currency);
    if (!nullToAbsent || icon != null) {
      map['icon'] = Variable<String>(icon);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  BooksCompanion toCompanion(bool nullToAbsent) {
    return BooksCompanion(
      id: Value(id),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAtMs: deletedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAtMs),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      syncStatus: Value(syncStatus),
      localRev: Value(localRev),
      missingParentAttempts: Value(missingParentAttempts),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      createdByName: createdByName == null && nullToAbsent
          ? const Value.absent()
          : Value(createdByName),
      updatedBy: updatedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedBy),
      updatedByName: updatedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedByName),
      lastDeviceId: lastDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDeviceId),
      name: Value(name),
      currency: Value(currency),
      icon: icon == null && nullToAbsent ? const Value.absent() : Value(icon),
      sortOrder: Value(sortOrder),
    );
  }

  factory Book.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Book(
      id: serializer.fromJson<String>(json['id']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAtMs: serializer.fromJson<int?>(json['deletedAtMs']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      syncStatus: serializer.fromJson<int>(json['syncStatus']),
      localRev: serializer.fromJson<int>(json['localRev']),
      missingParentAttempts: serializer.fromJson<int>(
        json['missingParentAttempts'],
      ),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      createdByName: serializer.fromJson<String?>(json['createdByName']),
      updatedBy: serializer.fromJson<String?>(json['updatedBy']),
      updatedByName: serializer.fromJson<String?>(json['updatedByName']),
      lastDeviceId: serializer.fromJson<String?>(json['lastDeviceId']),
      name: serializer.fromJson<String>(json['name']),
      currency: serializer.fromJson<String>(json['currency']),
      icon: serializer.fromJson<String?>(json['icon']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAtMs': serializer.toJson<int?>(deletedAtMs),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'syncStatus': serializer.toJson<int>(syncStatus),
      'localRev': serializer.toJson<int>(localRev),
      'missingParentAttempts': serializer.toJson<int>(missingParentAttempts),
      'createdBy': serializer.toJson<String?>(createdBy),
      'createdByName': serializer.toJson<String?>(createdByName),
      'updatedBy': serializer.toJson<String?>(updatedBy),
      'updatedByName': serializer.toJson<String?>(updatedByName),
      'lastDeviceId': serializer.toJson<String?>(lastDeviceId),
      'name': serializer.toJson<String>(name),
      'currency': serializer.toJson<String>(currency),
      'icon': serializer.toJson<String?>(icon),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Book copyWith({
    String? id,
    int? version,
    bool? isDeleted,
    Value<int?> deletedAtMs = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
    int? syncStatus,
    int? localRev,
    int? missingParentAttempts,
    Value<String?> createdBy = const Value.absent(),
    Value<String?> createdByName = const Value.absent(),
    Value<String?> updatedBy = const Value.absent(),
    Value<String?> updatedByName = const Value.absent(),
    Value<String?> lastDeviceId = const Value.absent(),
    String? name,
    String? currency,
    Value<String?> icon = const Value.absent(),
    int? sortOrder,
  }) => Book(
    id: id ?? this.id,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAtMs: deletedAtMs.present ? deletedAtMs.value : this.deletedAtMs,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    syncStatus: syncStatus ?? this.syncStatus,
    localRev: localRev ?? this.localRev,
    missingParentAttempts: missingParentAttempts ?? this.missingParentAttempts,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
    createdByName: createdByName.present
        ? createdByName.value
        : this.createdByName,
    updatedBy: updatedBy.present ? updatedBy.value : this.updatedBy,
    updatedByName: updatedByName.present
        ? updatedByName.value
        : this.updatedByName,
    lastDeviceId: lastDeviceId.present ? lastDeviceId.value : this.lastDeviceId,
    name: name ?? this.name,
    currency: currency ?? this.currency,
    icon: icon.present ? icon.value : this.icon,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Book copyWithCompanion(BooksCompanion data) {
    return Book(
      id: data.id.present ? data.id.value : this.id,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAtMs: data.deletedAtMs.present
          ? data.deletedAtMs.value
          : this.deletedAtMs,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      localRev: data.localRev.present ? data.localRev.value : this.localRev,
      missingParentAttempts: data.missingParentAttempts.present
          ? data.missingParentAttempts.value
          : this.missingParentAttempts,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      updatedByName: data.updatedByName.present
          ? data.updatedByName.value
          : this.updatedByName,
      lastDeviceId: data.lastDeviceId.present
          ? data.lastDeviceId.value
          : this.lastDeviceId,
      name: data.name.present ? data.name.value : this.name,
      currency: data.currency.present ? data.currency.value : this.currency,
      icon: data.icon.present ? data.icon.value : this.icon,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Book(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('name: $name, ')
          ..write('currency: $currency, ')
          ..write('icon: $icon, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    name,
    currency,
    icon,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Book &&
          other.id == this.id &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAtMs == this.deletedAtMs &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.syncStatus == this.syncStatus &&
          other.localRev == this.localRev &&
          other.missingParentAttempts == this.missingParentAttempts &&
          other.createdBy == this.createdBy &&
          other.createdByName == this.createdByName &&
          other.updatedBy == this.updatedBy &&
          other.updatedByName == this.updatedByName &&
          other.lastDeviceId == this.lastDeviceId &&
          other.name == this.name &&
          other.currency == this.currency &&
          other.icon == this.icon &&
          other.sortOrder == this.sortOrder);
}

class BooksCompanion extends UpdateCompanion<Book> {
  final Value<String> id;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<int?> deletedAtMs;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> syncStatus;
  final Value<int> localRev;
  final Value<int> missingParentAttempts;
  final Value<String?> createdBy;
  final Value<String?> createdByName;
  final Value<String?> updatedBy;
  final Value<String?> updatedByName;
  final Value<String?> lastDeviceId;
  final Value<String> name;
  final Value<String> currency;
  final Value<String?> icon;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const BooksCompanion({
    this.id = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    this.name = const Value.absent(),
    this.currency = const Value.absent(),
    this.icon = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BooksCompanion.insert({
    required String id,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    required String name,
    this.currency = const Value.absent(),
    this.icon = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs),
       name = Value(name);
  static Insertable<Book> custom({
    Expression<String>? id,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<int>? deletedAtMs,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? syncStatus,
    Expression<int>? localRev,
    Expression<int>? missingParentAttempts,
    Expression<String>? createdBy,
    Expression<String>? createdByName,
    Expression<String>? updatedBy,
    Expression<String>? updatedByName,
    Expression<String>? lastDeviceId,
    Expression<String>? name,
    Expression<String>? currency,
    Expression<String>? icon,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAtMs != null) 'deleted_at_ms': deletedAtMs,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (localRev != null) 'local_rev': localRev,
      if (missingParentAttempts != null)
        'missing_parent_attempts': missingParentAttempts,
      if (createdBy != null) 'created_by': createdBy,
      if (createdByName != null) 'created_by_name': createdByName,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (updatedByName != null) 'updated_by_name': updatedByName,
      if (lastDeviceId != null) 'last_device_id': lastDeviceId,
      if (name != null) 'name': name,
      if (currency != null) 'currency': currency,
      if (icon != null) 'icon': icon,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BooksCompanion copyWith({
    Value<String>? id,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<int?>? deletedAtMs,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? syncStatus,
    Value<int>? localRev,
    Value<int>? missingParentAttempts,
    Value<String?>? createdBy,
    Value<String?>? createdByName,
    Value<String?>? updatedBy,
    Value<String?>? updatedByName,
    Value<String?>? lastDeviceId,
    Value<String>? name,
    Value<String>? currency,
    Value<String?>? icon,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return BooksCompanion(
      id: id ?? this.id,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAtMs: deletedAtMs ?? this.deletedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      syncStatus: syncStatus ?? this.syncStatus,
      localRev: localRev ?? this.localRev,
      missingParentAttempts:
          missingParentAttempts ?? this.missingParentAttempts,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedByName: updatedByName ?? this.updatedByName,
      lastDeviceId: lastDeviceId ?? this.lastDeviceId,
      name: name ?? this.name,
      currency: currency ?? this.currency,
      icon: icon ?? this.icon,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAtMs.present) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<int>(syncStatus.value);
    }
    if (localRev.present) {
      map['local_rev'] = Variable<int>(localRev.value);
    }
    if (missingParentAttempts.present) {
      map['missing_parent_attempts'] = Variable<int>(
        missingParentAttempts.value,
      );
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (updatedByName.present) {
      map['updated_by_name'] = Variable<String>(updatedByName.value);
    }
    if (lastDeviceId.present) {
      map['last_device_id'] = Variable<String>(lastDeviceId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BooksCompanion(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('name: $name, ')
          ..write('currency: $currency, ')
          ..write('icon: $icon, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AccountsTable extends Accounts with TableInfo<$AccountsTable, Account> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMsMeta = const VerificationMeta(
    'deletedAtMs',
  );
  @override
  late final GeneratedColumn<int> deletedAtMs = GeneratedColumn<int>(
    'deleted_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<int> syncStatus = GeneratedColumn<int>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(SyncStatus.pending),
  );
  static const VerificationMeta _localRevMeta = const VerificationMeta(
    'localRev',
  );
  @override
  late final GeneratedColumn<int> localRev = GeneratedColumn<int>(
    'local_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _missingParentAttemptsMeta =
      const VerificationMeta('missingParentAttempts');
  @override
  late final GeneratedColumn<int> missingParentAttempts = GeneratedColumn<int>(
    'missing_parent_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdByNameMeta = const VerificationMeta(
    'createdByName',
  );
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
    'created_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByNameMeta = const VerificationMeta(
    'updatedByName',
  );
  @override
  late final GeneratedColumn<String> updatedByName = GeneratedColumn<String>(
    'updated_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDeviceIdMeta = const VerificationMeta(
    'lastDeviceId',
  );
  @override
  late final GeneratedColumn<String> lastDeviceId = GeneratedColumn<String>(
    'last_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountTypeMeta = const VerificationMeta(
    'accountType',
  );
  @override
  late final GeneratedColumn<String> accountType = GeneratedColumn<String>(
    'account_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currencyMeta = const VerificationMeta(
    'currency',
  );
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
    'currency',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('CNY'),
  );
  static const VerificationMeta _initialBalanceMeta = const VerificationMeta(
    'initialBalance',
  );
  @override
  late final GeneratedColumn<int> initialBalance = GeneratedColumn<int>(
    'initial_balance',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _creditLimitMeta = const VerificationMeta(
    'creditLimit',
  );
  @override
  late final GeneratedColumn<int> creditLimit = GeneratedColumn<int>(
    'credit_limit',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repaymentDayMeta = const VerificationMeta(
    'repaymentDay',
  );
  @override
  late final GeneratedColumn<int> repaymentDay = GeneratedColumn<int>(
    'repayment_day',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _includeInNetMeta = const VerificationMeta(
    'includeInNet',
  );
  @override
  late final GeneratedColumn<bool> includeInNet = GeneratedColumn<bool>(
    'include_in_net',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("include_in_net" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    bookId,
    name,
    accountType,
    currency,
    initialBalance,
    creditLimit,
    repaymentDay,
    includeInNet,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<Account> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at_ms')) {
      context.handle(
        _deletedAtMsMeta,
        deletedAtMs.isAcceptableOrUnknown(
          data['deleted_at_ms']!,
          _deletedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('local_rev')) {
      context.handle(
        _localRevMeta,
        localRev.isAcceptableOrUnknown(data['local_rev']!, _localRevMeta),
      );
    }
    if (data.containsKey('missing_parent_attempts')) {
      context.handle(
        _missingParentAttemptsMeta,
        missingParentAttempts.isAcceptableOrUnknown(
          data['missing_parent_attempts']!,
          _missingParentAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
        _createdByNameMeta,
        createdByName.isAcceptableOrUnknown(
          data['created_by_name']!,
          _createdByNameMeta,
        ),
      );
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('updated_by_name')) {
      context.handle(
        _updatedByNameMeta,
        updatedByName.isAcceptableOrUnknown(
          data['updated_by_name']!,
          _updatedByNameMeta,
        ),
      );
    }
    if (data.containsKey('last_device_id')) {
      context.handle(
        _lastDeviceIdMeta,
        lastDeviceId.isAcceptableOrUnknown(
          data['last_device_id']!,
          _lastDeviceIdMeta,
        ),
      );
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('account_type')) {
      context.handle(
        _accountTypeMeta,
        accountType.isAcceptableOrUnknown(
          data['account_type']!,
          _accountTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountTypeMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('initial_balance')) {
      context.handle(
        _initialBalanceMeta,
        initialBalance.isAcceptableOrUnknown(
          data['initial_balance']!,
          _initialBalanceMeta,
        ),
      );
    }
    if (data.containsKey('credit_limit')) {
      context.handle(
        _creditLimitMeta,
        creditLimit.isAcceptableOrUnknown(
          data['credit_limit']!,
          _creditLimitMeta,
        ),
      );
    }
    if (data.containsKey('repayment_day')) {
      context.handle(
        _repaymentDayMeta,
        repaymentDay.isAcceptableOrUnknown(
          data['repayment_day']!,
          _repaymentDayMeta,
        ),
      );
    }
    if (data.containsKey('include_in_net')) {
      context.handle(
        _includeInNetMeta,
        includeInNet.isAcceptableOrUnknown(
          data['include_in_net']!,
          _includeInNetMeta,
        ),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Account map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Account(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at_ms'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_status'],
      )!,
      localRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_rev'],
      )!,
      missingParentAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}missing_parent_attempts'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
      createdByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by_name'],
      ),
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      ),
      updatedByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by_name'],
      ),
      lastDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_device_id'],
      ),
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      accountType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_type'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      initialBalance: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}initial_balance'],
      )!,
      creditLimit: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}credit_limit'],
      ),
      repaymentDay: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}repayment_day'],
      ),
      includeInNet: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}include_in_net'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $AccountsTable createAlias(String alias) {
    return $AccountsTable(attachedDatabase, alias);
  }
}

class Account extends DataClass implements Insertable<Account> {
  /// UUIDv7；系统种子数据为确定性 UUIDv5。
  final String id;

  /// 最后一次确认的服务端版本号（base version）。
  ///
  /// 0 = 从未被服务端接受（新建）。只能由 Push ACCEPTED 回写、Pull Apply 或
  /// **用户显式合并**修改，本地编辑绝不改它。
  final int version;
  final bool isDeleted;
  final int? deletedAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  /// 仅客户端维护，不上传。
  final int syncStatus;

  /// 本地写入修订号：每次本地变更 +1，用于 Push 期间并发修改的条件回写。
  /// 仅客户端维护，不上传。
  final int localRev;

  /// 连续收到 `REJECTED / MISSING_PARENT` 的轮数；达到 5 轮置 `sync_status = 3`。
  ///
  /// 必须**持久化**：只在内存里计数的话，App 重启会重置，父记录始终缺失的毒丸行
  /// 会永远重试。仅客户端维护，不上传。
  final int missingParentAttempts;
  final String? createdBy;
  final String? createdByName;
  final String? updatedBy;
  final String? updatedByName;
  final String? lastDeviceId;
  final String bookId;
  final String name;

  /// CASH / DEBIT / CREDIT / EWALLET / INVEST。
  final String accountType;
  final String currency;

  /// 最小货币单位，可为负（如信用卡初始欠款）。
  final int initialBalance;

  /// 信用卡额度（最小货币单位，可空；仅 CREDIT 有意义）。
  final int? creditLimit;

  /// 信用卡每月还款日（1–31；仅 CREDIT 有意义）。
  final int? repaymentDay;
  final bool includeInNet;
  final int sortOrder;
  const Account({
    required this.id,
    required this.version,
    required this.isDeleted,
    this.deletedAtMs,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.syncStatus,
    required this.localRev,
    required this.missingParentAttempts,
    this.createdBy,
    this.createdByName,
    this.updatedBy,
    this.updatedByName,
    this.lastDeviceId,
    required this.bookId,
    required this.name,
    required this.accountType,
    required this.currency,
    required this.initialBalance,
    this.creditLimit,
    this.repaymentDay,
    required this.includeInNet,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAtMs != null) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['sync_status'] = Variable<int>(syncStatus);
    map['local_rev'] = Variable<int>(localRev);
    map['missing_parent_attempts'] = Variable<int>(missingParentAttempts);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    if (!nullToAbsent || createdByName != null) {
      map['created_by_name'] = Variable<String>(createdByName);
    }
    if (!nullToAbsent || updatedBy != null) {
      map['updated_by'] = Variable<String>(updatedBy);
    }
    if (!nullToAbsent || updatedByName != null) {
      map['updated_by_name'] = Variable<String>(updatedByName);
    }
    if (!nullToAbsent || lastDeviceId != null) {
      map['last_device_id'] = Variable<String>(lastDeviceId);
    }
    map['book_id'] = Variable<String>(bookId);
    map['name'] = Variable<String>(name);
    map['account_type'] = Variable<String>(accountType);
    map['currency'] = Variable<String>(currency);
    map['initial_balance'] = Variable<int>(initialBalance);
    if (!nullToAbsent || creditLimit != null) {
      map['credit_limit'] = Variable<int>(creditLimit);
    }
    if (!nullToAbsent || repaymentDay != null) {
      map['repayment_day'] = Variable<int>(repaymentDay);
    }
    map['include_in_net'] = Variable<bool>(includeInNet);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  AccountsCompanion toCompanion(bool nullToAbsent) {
    return AccountsCompanion(
      id: Value(id),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAtMs: deletedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAtMs),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      syncStatus: Value(syncStatus),
      localRev: Value(localRev),
      missingParentAttempts: Value(missingParentAttempts),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      createdByName: createdByName == null && nullToAbsent
          ? const Value.absent()
          : Value(createdByName),
      updatedBy: updatedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedBy),
      updatedByName: updatedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedByName),
      lastDeviceId: lastDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDeviceId),
      bookId: Value(bookId),
      name: Value(name),
      accountType: Value(accountType),
      currency: Value(currency),
      initialBalance: Value(initialBalance),
      creditLimit: creditLimit == null && nullToAbsent
          ? const Value.absent()
          : Value(creditLimit),
      repaymentDay: repaymentDay == null && nullToAbsent
          ? const Value.absent()
          : Value(repaymentDay),
      includeInNet: Value(includeInNet),
      sortOrder: Value(sortOrder),
    );
  }

  factory Account.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Account(
      id: serializer.fromJson<String>(json['id']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAtMs: serializer.fromJson<int?>(json['deletedAtMs']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      syncStatus: serializer.fromJson<int>(json['syncStatus']),
      localRev: serializer.fromJson<int>(json['localRev']),
      missingParentAttempts: serializer.fromJson<int>(
        json['missingParentAttempts'],
      ),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      createdByName: serializer.fromJson<String?>(json['createdByName']),
      updatedBy: serializer.fromJson<String?>(json['updatedBy']),
      updatedByName: serializer.fromJson<String?>(json['updatedByName']),
      lastDeviceId: serializer.fromJson<String?>(json['lastDeviceId']),
      bookId: serializer.fromJson<String>(json['bookId']),
      name: serializer.fromJson<String>(json['name']),
      accountType: serializer.fromJson<String>(json['accountType']),
      currency: serializer.fromJson<String>(json['currency']),
      initialBalance: serializer.fromJson<int>(json['initialBalance']),
      creditLimit: serializer.fromJson<int?>(json['creditLimit']),
      repaymentDay: serializer.fromJson<int?>(json['repaymentDay']),
      includeInNet: serializer.fromJson<bool>(json['includeInNet']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAtMs': serializer.toJson<int?>(deletedAtMs),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'syncStatus': serializer.toJson<int>(syncStatus),
      'localRev': serializer.toJson<int>(localRev),
      'missingParentAttempts': serializer.toJson<int>(missingParentAttempts),
      'createdBy': serializer.toJson<String?>(createdBy),
      'createdByName': serializer.toJson<String?>(createdByName),
      'updatedBy': serializer.toJson<String?>(updatedBy),
      'updatedByName': serializer.toJson<String?>(updatedByName),
      'lastDeviceId': serializer.toJson<String?>(lastDeviceId),
      'bookId': serializer.toJson<String>(bookId),
      'name': serializer.toJson<String>(name),
      'accountType': serializer.toJson<String>(accountType),
      'currency': serializer.toJson<String>(currency),
      'initialBalance': serializer.toJson<int>(initialBalance),
      'creditLimit': serializer.toJson<int?>(creditLimit),
      'repaymentDay': serializer.toJson<int?>(repaymentDay),
      'includeInNet': serializer.toJson<bool>(includeInNet),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Account copyWith({
    String? id,
    int? version,
    bool? isDeleted,
    Value<int?> deletedAtMs = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
    int? syncStatus,
    int? localRev,
    int? missingParentAttempts,
    Value<String?> createdBy = const Value.absent(),
    Value<String?> createdByName = const Value.absent(),
    Value<String?> updatedBy = const Value.absent(),
    Value<String?> updatedByName = const Value.absent(),
    Value<String?> lastDeviceId = const Value.absent(),
    String? bookId,
    String? name,
    String? accountType,
    String? currency,
    int? initialBalance,
    Value<int?> creditLimit = const Value.absent(),
    Value<int?> repaymentDay = const Value.absent(),
    bool? includeInNet,
    int? sortOrder,
  }) => Account(
    id: id ?? this.id,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAtMs: deletedAtMs.present ? deletedAtMs.value : this.deletedAtMs,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    syncStatus: syncStatus ?? this.syncStatus,
    localRev: localRev ?? this.localRev,
    missingParentAttempts: missingParentAttempts ?? this.missingParentAttempts,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
    createdByName: createdByName.present
        ? createdByName.value
        : this.createdByName,
    updatedBy: updatedBy.present ? updatedBy.value : this.updatedBy,
    updatedByName: updatedByName.present
        ? updatedByName.value
        : this.updatedByName,
    lastDeviceId: lastDeviceId.present ? lastDeviceId.value : this.lastDeviceId,
    bookId: bookId ?? this.bookId,
    name: name ?? this.name,
    accountType: accountType ?? this.accountType,
    currency: currency ?? this.currency,
    initialBalance: initialBalance ?? this.initialBalance,
    creditLimit: creditLimit.present ? creditLimit.value : this.creditLimit,
    repaymentDay: repaymentDay.present ? repaymentDay.value : this.repaymentDay,
    includeInNet: includeInNet ?? this.includeInNet,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Account copyWithCompanion(AccountsCompanion data) {
    return Account(
      id: data.id.present ? data.id.value : this.id,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAtMs: data.deletedAtMs.present
          ? data.deletedAtMs.value
          : this.deletedAtMs,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      localRev: data.localRev.present ? data.localRev.value : this.localRev,
      missingParentAttempts: data.missingParentAttempts.present
          ? data.missingParentAttempts.value
          : this.missingParentAttempts,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      updatedByName: data.updatedByName.present
          ? data.updatedByName.value
          : this.updatedByName,
      lastDeviceId: data.lastDeviceId.present
          ? data.lastDeviceId.value
          : this.lastDeviceId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      name: data.name.present ? data.name.value : this.name,
      accountType: data.accountType.present
          ? data.accountType.value
          : this.accountType,
      currency: data.currency.present ? data.currency.value : this.currency,
      initialBalance: data.initialBalance.present
          ? data.initialBalance.value
          : this.initialBalance,
      creditLimit: data.creditLimit.present
          ? data.creditLimit.value
          : this.creditLimit,
      repaymentDay: data.repaymentDay.present
          ? data.repaymentDay.value
          : this.repaymentDay,
      includeInNet: data.includeInNet.present
          ? data.includeInNet.value
          : this.includeInNet,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Account(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('bookId: $bookId, ')
          ..write('name: $name, ')
          ..write('accountType: $accountType, ')
          ..write('currency: $currency, ')
          ..write('initialBalance: $initialBalance, ')
          ..write('creditLimit: $creditLimit, ')
          ..write('repaymentDay: $repaymentDay, ')
          ..write('includeInNet: $includeInNet, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    bookId,
    name,
    accountType,
    currency,
    initialBalance,
    creditLimit,
    repaymentDay,
    includeInNet,
    sortOrder,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Account &&
          other.id == this.id &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAtMs == this.deletedAtMs &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.syncStatus == this.syncStatus &&
          other.localRev == this.localRev &&
          other.missingParentAttempts == this.missingParentAttempts &&
          other.createdBy == this.createdBy &&
          other.createdByName == this.createdByName &&
          other.updatedBy == this.updatedBy &&
          other.updatedByName == this.updatedByName &&
          other.lastDeviceId == this.lastDeviceId &&
          other.bookId == this.bookId &&
          other.name == this.name &&
          other.accountType == this.accountType &&
          other.currency == this.currency &&
          other.initialBalance == this.initialBalance &&
          other.creditLimit == this.creditLimit &&
          other.repaymentDay == this.repaymentDay &&
          other.includeInNet == this.includeInNet &&
          other.sortOrder == this.sortOrder);
}

class AccountsCompanion extends UpdateCompanion<Account> {
  final Value<String> id;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<int?> deletedAtMs;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> syncStatus;
  final Value<int> localRev;
  final Value<int> missingParentAttempts;
  final Value<String?> createdBy;
  final Value<String?> createdByName;
  final Value<String?> updatedBy;
  final Value<String?> updatedByName;
  final Value<String?> lastDeviceId;
  final Value<String> bookId;
  final Value<String> name;
  final Value<String> accountType;
  final Value<String> currency;
  final Value<int> initialBalance;
  final Value<int?> creditLimit;
  final Value<int?> repaymentDay;
  final Value<bool> includeInNet;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const AccountsCompanion({
    this.id = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.name = const Value.absent(),
    this.accountType = const Value.absent(),
    this.currency = const Value.absent(),
    this.initialBalance = const Value.absent(),
    this.creditLimit = const Value.absent(),
    this.repaymentDay = const Value.absent(),
    this.includeInNet = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountsCompanion.insert({
    required String id,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    required String bookId,
    required String name,
    required String accountType,
    this.currency = const Value.absent(),
    this.initialBalance = const Value.absent(),
    this.creditLimit = const Value.absent(),
    this.repaymentDay = const Value.absent(),
    this.includeInNet = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs),
       bookId = Value(bookId),
       name = Value(name),
       accountType = Value(accountType);
  static Insertable<Account> custom({
    Expression<String>? id,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<int>? deletedAtMs,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? syncStatus,
    Expression<int>? localRev,
    Expression<int>? missingParentAttempts,
    Expression<String>? createdBy,
    Expression<String>? createdByName,
    Expression<String>? updatedBy,
    Expression<String>? updatedByName,
    Expression<String>? lastDeviceId,
    Expression<String>? bookId,
    Expression<String>? name,
    Expression<String>? accountType,
    Expression<String>? currency,
    Expression<int>? initialBalance,
    Expression<int>? creditLimit,
    Expression<int>? repaymentDay,
    Expression<bool>? includeInNet,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAtMs != null) 'deleted_at_ms': deletedAtMs,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (localRev != null) 'local_rev': localRev,
      if (missingParentAttempts != null)
        'missing_parent_attempts': missingParentAttempts,
      if (createdBy != null) 'created_by': createdBy,
      if (createdByName != null) 'created_by_name': createdByName,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (updatedByName != null) 'updated_by_name': updatedByName,
      if (lastDeviceId != null) 'last_device_id': lastDeviceId,
      if (bookId != null) 'book_id': bookId,
      if (name != null) 'name': name,
      if (accountType != null) 'account_type': accountType,
      if (currency != null) 'currency': currency,
      if (initialBalance != null) 'initial_balance': initialBalance,
      if (creditLimit != null) 'credit_limit': creditLimit,
      if (repaymentDay != null) 'repayment_day': repaymentDay,
      if (includeInNet != null) 'include_in_net': includeInNet,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountsCompanion copyWith({
    Value<String>? id,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<int?>? deletedAtMs,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? syncStatus,
    Value<int>? localRev,
    Value<int>? missingParentAttempts,
    Value<String?>? createdBy,
    Value<String?>? createdByName,
    Value<String?>? updatedBy,
    Value<String?>? updatedByName,
    Value<String?>? lastDeviceId,
    Value<String>? bookId,
    Value<String>? name,
    Value<String>? accountType,
    Value<String>? currency,
    Value<int>? initialBalance,
    Value<int?>? creditLimit,
    Value<int?>? repaymentDay,
    Value<bool>? includeInNet,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return AccountsCompanion(
      id: id ?? this.id,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAtMs: deletedAtMs ?? this.deletedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      syncStatus: syncStatus ?? this.syncStatus,
      localRev: localRev ?? this.localRev,
      missingParentAttempts:
          missingParentAttempts ?? this.missingParentAttempts,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedByName: updatedByName ?? this.updatedByName,
      lastDeviceId: lastDeviceId ?? this.lastDeviceId,
      bookId: bookId ?? this.bookId,
      name: name ?? this.name,
      accountType: accountType ?? this.accountType,
      currency: currency ?? this.currency,
      initialBalance: initialBalance ?? this.initialBalance,
      creditLimit: creditLimit ?? this.creditLimit,
      repaymentDay: repaymentDay ?? this.repaymentDay,
      includeInNet: includeInNet ?? this.includeInNet,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAtMs.present) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<int>(syncStatus.value);
    }
    if (localRev.present) {
      map['local_rev'] = Variable<int>(localRev.value);
    }
    if (missingParentAttempts.present) {
      map['missing_parent_attempts'] = Variable<int>(
        missingParentAttempts.value,
      );
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (updatedByName.present) {
      map['updated_by_name'] = Variable<String>(updatedByName.value);
    }
    if (lastDeviceId.present) {
      map['last_device_id'] = Variable<String>(lastDeviceId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (accountType.present) {
      map['account_type'] = Variable<String>(accountType.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (initialBalance.present) {
      map['initial_balance'] = Variable<int>(initialBalance.value);
    }
    if (creditLimit.present) {
      map['credit_limit'] = Variable<int>(creditLimit.value);
    }
    if (repaymentDay.present) {
      map['repayment_day'] = Variable<int>(repaymentDay.value);
    }
    if (includeInNet.present) {
      map['include_in_net'] = Variable<bool>(includeInNet.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountsCompanion(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('bookId: $bookId, ')
          ..write('name: $name, ')
          ..write('accountType: $accountType, ')
          ..write('currency: $currency, ')
          ..write('initialBalance: $initialBalance, ')
          ..write('creditLimit: $creditLimit, ')
          ..write('repaymentDay: $repaymentDay, ')
          ..write('includeInNet: $includeInNet, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalAccountBalancesTable extends LocalAccountBalances
    with TableInfo<$LocalAccountBalancesTable, LocalAccountBalance> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalAccountBalancesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _computedBalanceMeta = const VerificationMeta(
    'computedBalance',
  );
  @override
  late final GeneratedColumn<int> computedBalance = GeneratedColumn<int>(
    'computed_balance',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _recalculatedAtMsMeta = const VerificationMeta(
    'recalculatedAtMs',
  );
  @override
  late final GeneratedColumn<int> recalculatedAtMs = GeneratedColumn<int>(
    'recalculated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    accountId,
    computedBalance,
    recalculatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_account_balances';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalAccountBalance> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('computed_balance')) {
      context.handle(
        _computedBalanceMeta,
        computedBalance.isAcceptableOrUnknown(
          data['computed_balance']!,
          _computedBalanceMeta,
        ),
      );
    }
    if (data.containsKey('recalculated_at_ms')) {
      context.handle(
        _recalculatedAtMsMeta,
        recalculatedAtMs.isAcceptableOrUnknown(
          data['recalculated_at_ms']!,
          _recalculatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_recalculatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {accountId};
  @override
  LocalAccountBalance map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalAccountBalance(
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      computedBalance: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}computed_balance'],
      )!,
      recalculatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}recalculated_at_ms'],
      )!,
    );
  }

  @override
  $LocalAccountBalancesTable createAlias(String alias) {
    return $LocalAccountBalancesTable(attachedDatabase, alias);
  }
}

class LocalAccountBalance extends DataClass
    implements Insertable<LocalAccountBalance> {
  final String accountId;
  final int computedBalance;
  final int recalculatedAtMs;
  const LocalAccountBalance({
    required this.accountId,
    required this.computedBalance,
    required this.recalculatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_id'] = Variable<String>(accountId);
    map['computed_balance'] = Variable<int>(computedBalance);
    map['recalculated_at_ms'] = Variable<int>(recalculatedAtMs);
    return map;
  }

  LocalAccountBalancesCompanion toCompanion(bool nullToAbsent) {
    return LocalAccountBalancesCompanion(
      accountId: Value(accountId),
      computedBalance: Value(computedBalance),
      recalculatedAtMs: Value(recalculatedAtMs),
    );
  }

  factory LocalAccountBalance.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalAccountBalance(
      accountId: serializer.fromJson<String>(json['accountId']),
      computedBalance: serializer.fromJson<int>(json['computedBalance']),
      recalculatedAtMs: serializer.fromJson<int>(json['recalculatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountId': serializer.toJson<String>(accountId),
      'computedBalance': serializer.toJson<int>(computedBalance),
      'recalculatedAtMs': serializer.toJson<int>(recalculatedAtMs),
    };
  }

  LocalAccountBalance copyWith({
    String? accountId,
    int? computedBalance,
    int? recalculatedAtMs,
  }) => LocalAccountBalance(
    accountId: accountId ?? this.accountId,
    computedBalance: computedBalance ?? this.computedBalance,
    recalculatedAtMs: recalculatedAtMs ?? this.recalculatedAtMs,
  );
  LocalAccountBalance copyWithCompanion(LocalAccountBalancesCompanion data) {
    return LocalAccountBalance(
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      computedBalance: data.computedBalance.present
          ? data.computedBalance.value
          : this.computedBalance,
      recalculatedAtMs: data.recalculatedAtMs.present
          ? data.recalculatedAtMs.value
          : this.recalculatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalAccountBalance(')
          ..write('accountId: $accountId, ')
          ..write('computedBalance: $computedBalance, ')
          ..write('recalculatedAtMs: $recalculatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(accountId, computedBalance, recalculatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalAccountBalance &&
          other.accountId == this.accountId &&
          other.computedBalance == this.computedBalance &&
          other.recalculatedAtMs == this.recalculatedAtMs);
}

class LocalAccountBalancesCompanion
    extends UpdateCompanion<LocalAccountBalance> {
  final Value<String> accountId;
  final Value<int> computedBalance;
  final Value<int> recalculatedAtMs;
  final Value<int> rowid;
  const LocalAccountBalancesCompanion({
    this.accountId = const Value.absent(),
    this.computedBalance = const Value.absent(),
    this.recalculatedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalAccountBalancesCompanion.insert({
    required String accountId,
    this.computedBalance = const Value.absent(),
    required int recalculatedAtMs,
    this.rowid = const Value.absent(),
  }) : accountId = Value(accountId),
       recalculatedAtMs = Value(recalculatedAtMs);
  static Insertable<LocalAccountBalance> custom({
    Expression<String>? accountId,
    Expression<int>? computedBalance,
    Expression<int>? recalculatedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (accountId != null) 'account_id': accountId,
      if (computedBalance != null) 'computed_balance': computedBalance,
      if (recalculatedAtMs != null) 'recalculated_at_ms': recalculatedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalAccountBalancesCompanion copyWith({
    Value<String>? accountId,
    Value<int>? computedBalance,
    Value<int>? recalculatedAtMs,
    Value<int>? rowid,
  }) {
    return LocalAccountBalancesCompanion(
      accountId: accountId ?? this.accountId,
      computedBalance: computedBalance ?? this.computedBalance,
      recalculatedAtMs: recalculatedAtMs ?? this.recalculatedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (computedBalance.present) {
      map['computed_balance'] = Variable<int>(computedBalance.value);
    }
    if (recalculatedAtMs.present) {
      map['recalculated_at_ms'] = Variable<int>(recalculatedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalAccountBalancesCompanion(')
          ..write('accountId: $accountId, ')
          ..write('computedBalance: $computedBalance, ')
          ..write('recalculatedAtMs: $recalculatedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategoriesTable extends Categories
    with TableInfo<$CategoriesTable, Category> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMsMeta = const VerificationMeta(
    'deletedAtMs',
  );
  @override
  late final GeneratedColumn<int> deletedAtMs = GeneratedColumn<int>(
    'deleted_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<int> syncStatus = GeneratedColumn<int>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(SyncStatus.pending),
  );
  static const VerificationMeta _localRevMeta = const VerificationMeta(
    'localRev',
  );
  @override
  late final GeneratedColumn<int> localRev = GeneratedColumn<int>(
    'local_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _missingParentAttemptsMeta =
      const VerificationMeta('missingParentAttempts');
  @override
  late final GeneratedColumn<int> missingParentAttempts = GeneratedColumn<int>(
    'missing_parent_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdByNameMeta = const VerificationMeta(
    'createdByName',
  );
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
    'created_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByNameMeta = const VerificationMeta(
    'updatedByName',
  );
  @override
  late final GeneratedColumn<String> updatedByName = GeneratedColumn<String>(
    'updated_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDeviceIdMeta = const VerificationMeta(
    'lastDeviceId',
  );
  @override
  late final GeneratedColumn<String> lastDeviceId = GeneratedColumn<String>(
    'last_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id)',
    ),
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<String> parentId = GeneratedColumn<String>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _txTypeMeta = const VerificationMeta('txType');
  @override
  late final GeneratedColumn<int> txType = GeneratedColumn<int>(
    'tx_type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
    'icon',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorHexMeta = const VerificationMeta(
    'colorHex',
  );
  @override
  late final GeneratedColumn<String> colorHex = GeneratedColumn<String>(
    'color_hex',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    bookId,
    parentId,
    name,
    txType,
    icon,
    colorHex,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<Category> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at_ms')) {
      context.handle(
        _deletedAtMsMeta,
        deletedAtMs.isAcceptableOrUnknown(
          data['deleted_at_ms']!,
          _deletedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('local_rev')) {
      context.handle(
        _localRevMeta,
        localRev.isAcceptableOrUnknown(data['local_rev']!, _localRevMeta),
      );
    }
    if (data.containsKey('missing_parent_attempts')) {
      context.handle(
        _missingParentAttemptsMeta,
        missingParentAttempts.isAcceptableOrUnknown(
          data['missing_parent_attempts']!,
          _missingParentAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
        _createdByNameMeta,
        createdByName.isAcceptableOrUnknown(
          data['created_by_name']!,
          _createdByNameMeta,
        ),
      );
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('updated_by_name')) {
      context.handle(
        _updatedByNameMeta,
        updatedByName.isAcceptableOrUnknown(
          data['updated_by_name']!,
          _updatedByNameMeta,
        ),
      );
    }
    if (data.containsKey('last_device_id')) {
      context.handle(
        _lastDeviceIdMeta,
        lastDeviceId.isAcceptableOrUnknown(
          data['last_device_id']!,
          _lastDeviceIdMeta,
        ),
      );
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('tx_type')) {
      context.handle(
        _txTypeMeta,
        txType.isAcceptableOrUnknown(data['tx_type']!, _txTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_txTypeMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
        _iconMeta,
        icon.isAcceptableOrUnknown(data['icon']!, _iconMeta),
      );
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    if (data.containsKey('color_hex')) {
      context.handle(
        _colorHexMeta,
        colorHex.isAcceptableOrUnknown(data['color_hex']!, _colorHexMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Category map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Category(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at_ms'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_status'],
      )!,
      localRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_rev'],
      )!,
      missingParentAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}missing_parent_attempts'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
      createdByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by_name'],
      ),
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      ),
      updatedByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by_name'],
      ),
      lastDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_device_id'],
      ),
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      txType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tx_type'],
      )!,
      icon: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}icon'],
      )!,
      colorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}color_hex'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $CategoriesTable createAlias(String alias) {
    return $CategoriesTable(attachedDatabase, alias);
  }
}

class Category extends DataClass implements Insertable<Category> {
  /// UUIDv7；系统种子数据为确定性 UUIDv5。
  final String id;

  /// 最后一次确认的服务端版本号（base version）。
  ///
  /// 0 = 从未被服务端接受（新建）。只能由 Push ACCEPTED 回写、Pull Apply 或
  /// **用户显式合并**修改，本地编辑绝不改它。
  final int version;
  final bool isDeleted;
  final int? deletedAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  /// 仅客户端维护，不上传。
  final int syncStatus;

  /// 本地写入修订号：每次本地变更 +1，用于 Push 期间并发修改的条件回写。
  /// 仅客户端维护，不上传。
  final int localRev;

  /// 连续收到 `REJECTED / MISSING_PARENT` 的轮数；达到 5 轮置 `sync_status = 3`。
  ///
  /// 必须**持久化**：只在内存里计数的话，App 重启会重置，父记录始终缺失的毒丸行
  /// 会永远重试。仅客户端维护，不上传。
  final int missingParentAttempts;
  final String? createdBy;
  final String? createdByName;
  final String? updatedBy;
  final String? updatedByName;
  final String? lastDeviceId;
  final String bookId;
  final String? parentId;
  final String name;

  /// 1: 支出, 2: 收入。
  final int txType;

  /// 图标存字符串键（表定义禁止引入 `package:flutter/...`）。
  final String icon;

  /// 颜色存 hex 字符串。
  final String? colorHex;
  final int sortOrder;
  const Category({
    required this.id,
    required this.version,
    required this.isDeleted,
    this.deletedAtMs,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.syncStatus,
    required this.localRev,
    required this.missingParentAttempts,
    this.createdBy,
    this.createdByName,
    this.updatedBy,
    this.updatedByName,
    this.lastDeviceId,
    required this.bookId,
    this.parentId,
    required this.name,
    required this.txType,
    required this.icon,
    this.colorHex,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAtMs != null) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['sync_status'] = Variable<int>(syncStatus);
    map['local_rev'] = Variable<int>(localRev);
    map['missing_parent_attempts'] = Variable<int>(missingParentAttempts);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    if (!nullToAbsent || createdByName != null) {
      map['created_by_name'] = Variable<String>(createdByName);
    }
    if (!nullToAbsent || updatedBy != null) {
      map['updated_by'] = Variable<String>(updatedBy);
    }
    if (!nullToAbsent || updatedByName != null) {
      map['updated_by_name'] = Variable<String>(updatedByName);
    }
    if (!nullToAbsent || lastDeviceId != null) {
      map['last_device_id'] = Variable<String>(lastDeviceId);
    }
    map['book_id'] = Variable<String>(bookId);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['name'] = Variable<String>(name);
    map['tx_type'] = Variable<int>(txType);
    map['icon'] = Variable<String>(icon);
    if (!nullToAbsent || colorHex != null) {
      map['color_hex'] = Variable<String>(colorHex);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  CategoriesCompanion toCompanion(bool nullToAbsent) {
    return CategoriesCompanion(
      id: Value(id),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAtMs: deletedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAtMs),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      syncStatus: Value(syncStatus),
      localRev: Value(localRev),
      missingParentAttempts: Value(missingParentAttempts),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      createdByName: createdByName == null && nullToAbsent
          ? const Value.absent()
          : Value(createdByName),
      updatedBy: updatedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedBy),
      updatedByName: updatedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedByName),
      lastDeviceId: lastDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDeviceId),
      bookId: Value(bookId),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      name: Value(name),
      txType: Value(txType),
      icon: Value(icon),
      colorHex: colorHex == null && nullToAbsent
          ? const Value.absent()
          : Value(colorHex),
      sortOrder: Value(sortOrder),
    );
  }

  factory Category.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Category(
      id: serializer.fromJson<String>(json['id']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAtMs: serializer.fromJson<int?>(json['deletedAtMs']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      syncStatus: serializer.fromJson<int>(json['syncStatus']),
      localRev: serializer.fromJson<int>(json['localRev']),
      missingParentAttempts: serializer.fromJson<int>(
        json['missingParentAttempts'],
      ),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      createdByName: serializer.fromJson<String?>(json['createdByName']),
      updatedBy: serializer.fromJson<String?>(json['updatedBy']),
      updatedByName: serializer.fromJson<String?>(json['updatedByName']),
      lastDeviceId: serializer.fromJson<String?>(json['lastDeviceId']),
      bookId: serializer.fromJson<String>(json['bookId']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      name: serializer.fromJson<String>(json['name']),
      txType: serializer.fromJson<int>(json['txType']),
      icon: serializer.fromJson<String>(json['icon']),
      colorHex: serializer.fromJson<String?>(json['colorHex']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAtMs': serializer.toJson<int?>(deletedAtMs),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'syncStatus': serializer.toJson<int>(syncStatus),
      'localRev': serializer.toJson<int>(localRev),
      'missingParentAttempts': serializer.toJson<int>(missingParentAttempts),
      'createdBy': serializer.toJson<String?>(createdBy),
      'createdByName': serializer.toJson<String?>(createdByName),
      'updatedBy': serializer.toJson<String?>(updatedBy),
      'updatedByName': serializer.toJson<String?>(updatedByName),
      'lastDeviceId': serializer.toJson<String?>(lastDeviceId),
      'bookId': serializer.toJson<String>(bookId),
      'parentId': serializer.toJson<String?>(parentId),
      'name': serializer.toJson<String>(name),
      'txType': serializer.toJson<int>(txType),
      'icon': serializer.toJson<String>(icon),
      'colorHex': serializer.toJson<String?>(colorHex),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  Category copyWith({
    String? id,
    int? version,
    bool? isDeleted,
    Value<int?> deletedAtMs = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
    int? syncStatus,
    int? localRev,
    int? missingParentAttempts,
    Value<String?> createdBy = const Value.absent(),
    Value<String?> createdByName = const Value.absent(),
    Value<String?> updatedBy = const Value.absent(),
    Value<String?> updatedByName = const Value.absent(),
    Value<String?> lastDeviceId = const Value.absent(),
    String? bookId,
    Value<String?> parentId = const Value.absent(),
    String? name,
    int? txType,
    String? icon,
    Value<String?> colorHex = const Value.absent(),
    int? sortOrder,
  }) => Category(
    id: id ?? this.id,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAtMs: deletedAtMs.present ? deletedAtMs.value : this.deletedAtMs,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    syncStatus: syncStatus ?? this.syncStatus,
    localRev: localRev ?? this.localRev,
    missingParentAttempts: missingParentAttempts ?? this.missingParentAttempts,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
    createdByName: createdByName.present
        ? createdByName.value
        : this.createdByName,
    updatedBy: updatedBy.present ? updatedBy.value : this.updatedBy,
    updatedByName: updatedByName.present
        ? updatedByName.value
        : this.updatedByName,
    lastDeviceId: lastDeviceId.present ? lastDeviceId.value : this.lastDeviceId,
    bookId: bookId ?? this.bookId,
    parentId: parentId.present ? parentId.value : this.parentId,
    name: name ?? this.name,
    txType: txType ?? this.txType,
    icon: icon ?? this.icon,
    colorHex: colorHex.present ? colorHex.value : this.colorHex,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  Category copyWithCompanion(CategoriesCompanion data) {
    return Category(
      id: data.id.present ? data.id.value : this.id,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAtMs: data.deletedAtMs.present
          ? data.deletedAtMs.value
          : this.deletedAtMs,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      localRev: data.localRev.present ? data.localRev.value : this.localRev,
      missingParentAttempts: data.missingParentAttempts.present
          ? data.missingParentAttempts.value
          : this.missingParentAttempts,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      updatedByName: data.updatedByName.present
          ? data.updatedByName.value
          : this.updatedByName,
      lastDeviceId: data.lastDeviceId.present
          ? data.lastDeviceId.value
          : this.lastDeviceId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      name: data.name.present ? data.name.value : this.name,
      txType: data.txType.present ? data.txType.value : this.txType,
      icon: data.icon.present ? data.icon.value : this.icon,
      colorHex: data.colorHex.present ? data.colorHex.value : this.colorHex,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Category(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('bookId: $bookId, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('txType: $txType, ')
          ..write('icon: $icon, ')
          ..write('colorHex: $colorHex, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    bookId,
    parentId,
    name,
    txType,
    icon,
    colorHex,
    sortOrder,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Category &&
          other.id == this.id &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAtMs == this.deletedAtMs &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.syncStatus == this.syncStatus &&
          other.localRev == this.localRev &&
          other.missingParentAttempts == this.missingParentAttempts &&
          other.createdBy == this.createdBy &&
          other.createdByName == this.createdByName &&
          other.updatedBy == this.updatedBy &&
          other.updatedByName == this.updatedByName &&
          other.lastDeviceId == this.lastDeviceId &&
          other.bookId == this.bookId &&
          other.parentId == this.parentId &&
          other.name == this.name &&
          other.txType == this.txType &&
          other.icon == this.icon &&
          other.colorHex == this.colorHex &&
          other.sortOrder == this.sortOrder);
}

class CategoriesCompanion extends UpdateCompanion<Category> {
  final Value<String> id;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<int?> deletedAtMs;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> syncStatus;
  final Value<int> localRev;
  final Value<int> missingParentAttempts;
  final Value<String?> createdBy;
  final Value<String?> createdByName;
  final Value<String?> updatedBy;
  final Value<String?> updatedByName;
  final Value<String?> lastDeviceId;
  final Value<String> bookId;
  final Value<String?> parentId;
  final Value<String> name;
  final Value<int> txType;
  final Value<String> icon;
  final Value<String?> colorHex;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const CategoriesCompanion({
    this.id = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.parentId = const Value.absent(),
    this.name = const Value.absent(),
    this.txType = const Value.absent(),
    this.icon = const Value.absent(),
    this.colorHex = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategoriesCompanion.insert({
    required String id,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    required String bookId,
    this.parentId = const Value.absent(),
    required String name,
    required int txType,
    required String icon,
    this.colorHex = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs),
       bookId = Value(bookId),
       name = Value(name),
       txType = Value(txType),
       icon = Value(icon);
  static Insertable<Category> custom({
    Expression<String>? id,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<int>? deletedAtMs,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? syncStatus,
    Expression<int>? localRev,
    Expression<int>? missingParentAttempts,
    Expression<String>? createdBy,
    Expression<String>? createdByName,
    Expression<String>? updatedBy,
    Expression<String>? updatedByName,
    Expression<String>? lastDeviceId,
    Expression<String>? bookId,
    Expression<String>? parentId,
    Expression<String>? name,
    Expression<int>? txType,
    Expression<String>? icon,
    Expression<String>? colorHex,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAtMs != null) 'deleted_at_ms': deletedAtMs,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (localRev != null) 'local_rev': localRev,
      if (missingParentAttempts != null)
        'missing_parent_attempts': missingParentAttempts,
      if (createdBy != null) 'created_by': createdBy,
      if (createdByName != null) 'created_by_name': createdByName,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (updatedByName != null) 'updated_by_name': updatedByName,
      if (lastDeviceId != null) 'last_device_id': lastDeviceId,
      if (bookId != null) 'book_id': bookId,
      if (parentId != null) 'parent_id': parentId,
      if (name != null) 'name': name,
      if (txType != null) 'tx_type': txType,
      if (icon != null) 'icon': icon,
      if (colorHex != null) 'color_hex': colorHex,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategoriesCompanion copyWith({
    Value<String>? id,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<int?>? deletedAtMs,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? syncStatus,
    Value<int>? localRev,
    Value<int>? missingParentAttempts,
    Value<String?>? createdBy,
    Value<String?>? createdByName,
    Value<String?>? updatedBy,
    Value<String?>? updatedByName,
    Value<String?>? lastDeviceId,
    Value<String>? bookId,
    Value<String?>? parentId,
    Value<String>? name,
    Value<int>? txType,
    Value<String>? icon,
    Value<String?>? colorHex,
    Value<int>? sortOrder,
    Value<int>? rowid,
  }) {
    return CategoriesCompanion(
      id: id ?? this.id,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAtMs: deletedAtMs ?? this.deletedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      syncStatus: syncStatus ?? this.syncStatus,
      localRev: localRev ?? this.localRev,
      missingParentAttempts:
          missingParentAttempts ?? this.missingParentAttempts,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedByName: updatedByName ?? this.updatedByName,
      lastDeviceId: lastDeviceId ?? this.lastDeviceId,
      bookId: bookId ?? this.bookId,
      parentId: parentId ?? this.parentId,
      name: name ?? this.name,
      txType: txType ?? this.txType,
      icon: icon ?? this.icon,
      colorHex: colorHex ?? this.colorHex,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAtMs.present) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<int>(syncStatus.value);
    }
    if (localRev.present) {
      map['local_rev'] = Variable<int>(localRev.value);
    }
    if (missingParentAttempts.present) {
      map['missing_parent_attempts'] = Variable<int>(
        missingParentAttempts.value,
      );
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (updatedByName.present) {
      map['updated_by_name'] = Variable<String>(updatedByName.value);
    }
    if (lastDeviceId.present) {
      map['last_device_id'] = Variable<String>(lastDeviceId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (txType.present) {
      map['tx_type'] = Variable<int>(txType.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (colorHex.present) {
      map['color_hex'] = Variable<String>(colorHex.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategoriesCompanion(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('bookId: $bookId, ')
          ..write('parentId: $parentId, ')
          ..write('name: $name, ')
          ..write('txType: $txType, ')
          ..write('icon: $icon, ')
          ..write('colorHex: $colorHex, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransactionsTable extends Transactions
    with TableInfo<$TransactionsTable, LedgerTransaction> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransactionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _versionMeta = const VerificationMeta(
    'version',
  );
  @override
  late final GeneratedColumn<int> version = GeneratedColumn<int>(
    'version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isDeletedMeta = const VerificationMeta(
    'isDeleted',
  );
  @override
  late final GeneratedColumn<bool> isDeleted = GeneratedColumn<bool>(
    'is_deleted',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_deleted" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _deletedAtMsMeta = const VerificationMeta(
    'deletedAtMs',
  );
  @override
  late final GeneratedColumn<int> deletedAtMs = GeneratedColumn<int>(
    'deleted_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncStatusMeta = const VerificationMeta(
    'syncStatus',
  );
  @override
  late final GeneratedColumn<int> syncStatus = GeneratedColumn<int>(
    'sync_status',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(SyncStatus.pending),
  );
  static const VerificationMeta _localRevMeta = const VerificationMeta(
    'localRev',
  );
  @override
  late final GeneratedColumn<int> localRev = GeneratedColumn<int>(
    'local_rev',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _missingParentAttemptsMeta =
      const VerificationMeta('missingParentAttempts');
  @override
  late final GeneratedColumn<int> missingParentAttempts = GeneratedColumn<int>(
    'missing_parent_attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdByMeta = const VerificationMeta(
    'createdBy',
  );
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
    'created_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdByNameMeta = const VerificationMeta(
    'createdByName',
  );
  @override
  late final GeneratedColumn<String> createdByName = GeneratedColumn<String>(
    'created_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByMeta = const VerificationMeta(
    'updatedBy',
  );
  @override
  late final GeneratedColumn<String> updatedBy = GeneratedColumn<String>(
    'updated_by',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _updatedByNameMeta = const VerificationMeta(
    'updatedByName',
  );
  @override
  late final GeneratedColumn<String> updatedByName = GeneratedColumn<String>(
    'updated_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastDeviceIdMeta = const VerificationMeta(
    'lastDeviceId',
  );
  @override
  late final GeneratedColumn<String> lastDeviceId = GeneratedColumn<String>(
    'last_device_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id)',
    ),
  );
  static const VerificationMeta _accountIdMeta = const VerificationMeta(
    'accountId',
  );
  @override
  late final GeneratedColumn<String> accountId = GeneratedColumn<String>(
    'account_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _toAccountIdMeta = const VerificationMeta(
    'toAccountId',
  );
  @override
  late final GeneratedColumn<String> toAccountId = GeneratedColumn<String>(
    'to_account_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES accounts (id)',
    ),
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categories (id)',
    ),
  );
  static const VerificationMeta _txTypeMeta = const VerificationMeta('txType');
  @override
  late final GeneratedColumn<int> txType = GeneratedColumn<int>(
    'tx_type',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<int> amount = GeneratedColumn<int>(
    'amount',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toAmountMeta = const VerificationMeta(
    'toAmount',
  );
  @override
  late final GeneratedColumn<int> toAmount = GeneratedColumn<int>(
    'to_amount',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _occurredAtMsMeta = const VerificationMeta(
    'occurredAtMs',
  );
  @override
  late final GeneratedColumn<int> occurredAtMs = GeneratedColumn<int>(
    'occurred_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tzOffsetMinMeta = const VerificationMeta(
    'tzOffsetMin',
  );
  @override
  late final GeneratedColumn<int> tzOffsetMin = GeneratedColumn<int>(
    'tz_offset_min',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metadataJsonMeta = const VerificationMeta(
    'metadataJson',
  );
  @override
  late final GeneratedColumn<String> metadataJson = GeneratedColumn<String>(
    'metadata_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('{}'),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    bookId,
    accountId,
    toAccountId,
    categoryId,
    txType,
    amount,
    toAmount,
    occurredAtMs,
    tzOffsetMin,
    note,
    metadataJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transactions';
  @override
  VerificationContext validateIntegrity(
    Insertable<LedgerTransaction> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('version')) {
      context.handle(
        _versionMeta,
        version.isAcceptableOrUnknown(data['version']!, _versionMeta),
      );
    }
    if (data.containsKey('is_deleted')) {
      context.handle(
        _isDeletedMeta,
        isDeleted.isAcceptableOrUnknown(data['is_deleted']!, _isDeletedMeta),
      );
    }
    if (data.containsKey('deleted_at_ms')) {
      context.handle(
        _deletedAtMsMeta,
        deletedAtMs.isAcceptableOrUnknown(
          data['deleted_at_ms']!,
          _deletedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
        _syncStatusMeta,
        syncStatus.isAcceptableOrUnknown(data['sync_status']!, _syncStatusMeta),
      );
    }
    if (data.containsKey('local_rev')) {
      context.handle(
        _localRevMeta,
        localRev.isAcceptableOrUnknown(data['local_rev']!, _localRevMeta),
      );
    }
    if (data.containsKey('missing_parent_attempts')) {
      context.handle(
        _missingParentAttemptsMeta,
        missingParentAttempts.isAcceptableOrUnknown(
          data['missing_parent_attempts']!,
          _missingParentAttemptsMeta,
        ),
      );
    }
    if (data.containsKey('created_by')) {
      context.handle(
        _createdByMeta,
        createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta),
      );
    }
    if (data.containsKey('created_by_name')) {
      context.handle(
        _createdByNameMeta,
        createdByName.isAcceptableOrUnknown(
          data['created_by_name']!,
          _createdByNameMeta,
        ),
      );
    }
    if (data.containsKey('updated_by')) {
      context.handle(
        _updatedByMeta,
        updatedBy.isAcceptableOrUnknown(data['updated_by']!, _updatedByMeta),
      );
    }
    if (data.containsKey('updated_by_name')) {
      context.handle(
        _updatedByNameMeta,
        updatedByName.isAcceptableOrUnknown(
          data['updated_by_name']!,
          _updatedByNameMeta,
        ),
      );
    }
    if (data.containsKey('last_device_id')) {
      context.handle(
        _lastDeviceIdMeta,
        lastDeviceId.isAcceptableOrUnknown(
          data['last_device_id']!,
          _lastDeviceIdMeta,
        ),
      );
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('account_id')) {
      context.handle(
        _accountIdMeta,
        accountId.isAcceptableOrUnknown(data['account_id']!, _accountIdMeta),
      );
    } else if (isInserting) {
      context.missing(_accountIdMeta);
    }
    if (data.containsKey('to_account_id')) {
      context.handle(
        _toAccountIdMeta,
        toAccountId.isAcceptableOrUnknown(
          data['to_account_id']!,
          _toAccountIdMeta,
        ),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    }
    if (data.containsKey('tx_type')) {
      context.handle(
        _txTypeMeta,
        txType.isAcceptableOrUnknown(data['tx_type']!, _txTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_txTypeMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    } else if (isInserting) {
      context.missing(_amountMeta);
    }
    if (data.containsKey('to_amount')) {
      context.handle(
        _toAmountMeta,
        toAmount.isAcceptableOrUnknown(data['to_amount']!, _toAmountMeta),
      );
    }
    if (data.containsKey('occurred_at_ms')) {
      context.handle(
        _occurredAtMsMeta,
        occurredAtMs.isAcceptableOrUnknown(
          data['occurred_at_ms']!,
          _occurredAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMsMeta);
    }
    if (data.containsKey('tz_offset_min')) {
      context.handle(
        _tzOffsetMinMeta,
        tzOffsetMin.isAcceptableOrUnknown(
          data['tz_offset_min']!,
          _tzOffsetMinMeta,
        ),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    if (data.containsKey('metadata_json')) {
      context.handle(
        _metadataJsonMeta,
        metadataJson.isAcceptableOrUnknown(
          data['metadata_json']!,
          _metadataJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LedgerTransaction map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LedgerTransaction(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      version: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}version'],
      )!,
      isDeleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_deleted'],
      )!,
      deletedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}deleted_at_ms'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
      syncStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sync_status'],
      )!,
      localRev: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}local_rev'],
      )!,
      missingParentAttempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}missing_parent_attempts'],
      )!,
      createdBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by'],
      ),
      createdByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}created_by_name'],
      ),
      updatedBy: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by'],
      ),
      updatedByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}updated_by_name'],
      ),
      lastDeviceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_device_id'],
      ),
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      accountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_id'],
      )!,
      toAccountId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}to_account_id'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category_id'],
      ),
      txType: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tx_type'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}amount'],
      )!,
      toAmount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_amount'],
      ),
      occurredAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at_ms'],
      )!,
      tzOffsetMin: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tz_offset_min'],
      ),
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
      metadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_json'],
      )!,
    );
  }

  @override
  $TransactionsTable createAlias(String alias) {
    return $TransactionsTable(attachedDatabase, alias);
  }
}

class LedgerTransaction extends DataClass
    implements Insertable<LedgerTransaction> {
  /// UUIDv7；系统种子数据为确定性 UUIDv5。
  final String id;

  /// 最后一次确认的服务端版本号（base version）。
  ///
  /// 0 = 从未被服务端接受（新建）。只能由 Push ACCEPTED 回写、Pull Apply 或
  /// **用户显式合并**修改，本地编辑绝不改它。
  final int version;
  final bool isDeleted;
  final int? deletedAtMs;
  final int createdAtMs;
  final int updatedAtMs;

  /// 仅客户端维护，不上传。
  final int syncStatus;

  /// 本地写入修订号：每次本地变更 +1，用于 Push 期间并发修改的条件回写。
  /// 仅客户端维护，不上传。
  final int localRev;

  /// 连续收到 `REJECTED / MISSING_PARENT` 的轮数；达到 5 轮置 `sync_status = 3`。
  ///
  /// 必须**持久化**：只在内存里计数的话，App 重启会重置，父记录始终缺失的毒丸行
  /// 会永远重试。仅客户端维护，不上传。
  final int missingParentAttempts;
  final String? createdBy;
  final String? createdByName;
  final String? updatedBy;
  final String? updatedByName;
  final String? lastDeviceId;
  final String bookId;
  final String accountId;
  final String? toAccountId;
  final String? categoryId;

  /// 1: 支出, 2: 收入, 3: 转账。
  final int txType;

  /// 最小货币单位，非负。
  final int amount;

  /// 跨币种转账的转入金额；同币种为 NULL（等同 `amount`）。
  final int? toAmount;
  final int occurredAtMs;
  final int? tzOffsetMin;
  final String? note;

  /// 未知键必须原样保留（小票 / 导入来源 / AI 标签等 v2 预留键位）。
  final String metadataJson;
  const LedgerTransaction({
    required this.id,
    required this.version,
    required this.isDeleted,
    this.deletedAtMs,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.syncStatus,
    required this.localRev,
    required this.missingParentAttempts,
    this.createdBy,
    this.createdByName,
    this.updatedBy,
    this.updatedByName,
    this.lastDeviceId,
    required this.bookId,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    required this.txType,
    required this.amount,
    this.toAmount,
    required this.occurredAtMs,
    this.tzOffsetMin,
    this.note,
    required this.metadataJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['version'] = Variable<int>(version);
    map['is_deleted'] = Variable<bool>(isDeleted);
    if (!nullToAbsent || deletedAtMs != null) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    map['sync_status'] = Variable<int>(syncStatus);
    map['local_rev'] = Variable<int>(localRev);
    map['missing_parent_attempts'] = Variable<int>(missingParentAttempts);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    if (!nullToAbsent || createdByName != null) {
      map['created_by_name'] = Variable<String>(createdByName);
    }
    if (!nullToAbsent || updatedBy != null) {
      map['updated_by'] = Variable<String>(updatedBy);
    }
    if (!nullToAbsent || updatedByName != null) {
      map['updated_by_name'] = Variable<String>(updatedByName);
    }
    if (!nullToAbsent || lastDeviceId != null) {
      map['last_device_id'] = Variable<String>(lastDeviceId);
    }
    map['book_id'] = Variable<String>(bookId);
    map['account_id'] = Variable<String>(accountId);
    if (!nullToAbsent || toAccountId != null) {
      map['to_account_id'] = Variable<String>(toAccountId);
    }
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<String>(categoryId);
    }
    map['tx_type'] = Variable<int>(txType);
    map['amount'] = Variable<int>(amount);
    if (!nullToAbsent || toAmount != null) {
      map['to_amount'] = Variable<int>(toAmount);
    }
    map['occurred_at_ms'] = Variable<int>(occurredAtMs);
    if (!nullToAbsent || tzOffsetMin != null) {
      map['tz_offset_min'] = Variable<int>(tzOffsetMin);
    }
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    map['metadata_json'] = Variable<String>(metadataJson);
    return map;
  }

  TransactionsCompanion toCompanion(bool nullToAbsent) {
    return TransactionsCompanion(
      id: Value(id),
      version: Value(version),
      isDeleted: Value(isDeleted),
      deletedAtMs: deletedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAtMs),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
      syncStatus: Value(syncStatus),
      localRev: Value(localRev),
      missingParentAttempts: Value(missingParentAttempts),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      createdByName: createdByName == null && nullToAbsent
          ? const Value.absent()
          : Value(createdByName),
      updatedBy: updatedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedBy),
      updatedByName: updatedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedByName),
      lastDeviceId: lastDeviceId == null && nullToAbsent
          ? const Value.absent()
          : Value(lastDeviceId),
      bookId: Value(bookId),
      accountId: Value(accountId),
      toAccountId: toAccountId == null && nullToAbsent
          ? const Value.absent()
          : Value(toAccountId),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      txType: Value(txType),
      amount: Value(amount),
      toAmount: toAmount == null && nullToAbsent
          ? const Value.absent()
          : Value(toAmount),
      occurredAtMs: Value(occurredAtMs),
      tzOffsetMin: tzOffsetMin == null && nullToAbsent
          ? const Value.absent()
          : Value(tzOffsetMin),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
      metadataJson: Value(metadataJson),
    );
  }

  factory LedgerTransaction.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LedgerTransaction(
      id: serializer.fromJson<String>(json['id']),
      version: serializer.fromJson<int>(json['version']),
      isDeleted: serializer.fromJson<bool>(json['isDeleted']),
      deletedAtMs: serializer.fromJson<int?>(json['deletedAtMs']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
      syncStatus: serializer.fromJson<int>(json['syncStatus']),
      localRev: serializer.fromJson<int>(json['localRev']),
      missingParentAttempts: serializer.fromJson<int>(
        json['missingParentAttempts'],
      ),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      createdByName: serializer.fromJson<String?>(json['createdByName']),
      updatedBy: serializer.fromJson<String?>(json['updatedBy']),
      updatedByName: serializer.fromJson<String?>(json['updatedByName']),
      lastDeviceId: serializer.fromJson<String?>(json['lastDeviceId']),
      bookId: serializer.fromJson<String>(json['bookId']),
      accountId: serializer.fromJson<String>(json['accountId']),
      toAccountId: serializer.fromJson<String?>(json['toAccountId']),
      categoryId: serializer.fromJson<String?>(json['categoryId']),
      txType: serializer.fromJson<int>(json['txType']),
      amount: serializer.fromJson<int>(json['amount']),
      toAmount: serializer.fromJson<int?>(json['toAmount']),
      occurredAtMs: serializer.fromJson<int>(json['occurredAtMs']),
      tzOffsetMin: serializer.fromJson<int?>(json['tzOffsetMin']),
      note: serializer.fromJson<String?>(json['note']),
      metadataJson: serializer.fromJson<String>(json['metadataJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'version': serializer.toJson<int>(version),
      'isDeleted': serializer.toJson<bool>(isDeleted),
      'deletedAtMs': serializer.toJson<int?>(deletedAtMs),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
      'syncStatus': serializer.toJson<int>(syncStatus),
      'localRev': serializer.toJson<int>(localRev),
      'missingParentAttempts': serializer.toJson<int>(missingParentAttempts),
      'createdBy': serializer.toJson<String?>(createdBy),
      'createdByName': serializer.toJson<String?>(createdByName),
      'updatedBy': serializer.toJson<String?>(updatedBy),
      'updatedByName': serializer.toJson<String?>(updatedByName),
      'lastDeviceId': serializer.toJson<String?>(lastDeviceId),
      'bookId': serializer.toJson<String>(bookId),
      'accountId': serializer.toJson<String>(accountId),
      'toAccountId': serializer.toJson<String?>(toAccountId),
      'categoryId': serializer.toJson<String?>(categoryId),
      'txType': serializer.toJson<int>(txType),
      'amount': serializer.toJson<int>(amount),
      'toAmount': serializer.toJson<int?>(toAmount),
      'occurredAtMs': serializer.toJson<int>(occurredAtMs),
      'tzOffsetMin': serializer.toJson<int?>(tzOffsetMin),
      'note': serializer.toJson<String?>(note),
      'metadataJson': serializer.toJson<String>(metadataJson),
    };
  }

  LedgerTransaction copyWith({
    String? id,
    int? version,
    bool? isDeleted,
    Value<int?> deletedAtMs = const Value.absent(),
    int? createdAtMs,
    int? updatedAtMs,
    int? syncStatus,
    int? localRev,
    int? missingParentAttempts,
    Value<String?> createdBy = const Value.absent(),
    Value<String?> createdByName = const Value.absent(),
    Value<String?> updatedBy = const Value.absent(),
    Value<String?> updatedByName = const Value.absent(),
    Value<String?> lastDeviceId = const Value.absent(),
    String? bookId,
    String? accountId,
    Value<String?> toAccountId = const Value.absent(),
    Value<String?> categoryId = const Value.absent(),
    int? txType,
    int? amount,
    Value<int?> toAmount = const Value.absent(),
    int? occurredAtMs,
    Value<int?> tzOffsetMin = const Value.absent(),
    Value<String?> note = const Value.absent(),
    String? metadataJson,
  }) => LedgerTransaction(
    id: id ?? this.id,
    version: version ?? this.version,
    isDeleted: isDeleted ?? this.isDeleted,
    deletedAtMs: deletedAtMs.present ? deletedAtMs.value : this.deletedAtMs,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    syncStatus: syncStatus ?? this.syncStatus,
    localRev: localRev ?? this.localRev,
    missingParentAttempts: missingParentAttempts ?? this.missingParentAttempts,
    createdBy: createdBy.present ? createdBy.value : this.createdBy,
    createdByName: createdByName.present
        ? createdByName.value
        : this.createdByName,
    updatedBy: updatedBy.present ? updatedBy.value : this.updatedBy,
    updatedByName: updatedByName.present
        ? updatedByName.value
        : this.updatedByName,
    lastDeviceId: lastDeviceId.present ? lastDeviceId.value : this.lastDeviceId,
    bookId: bookId ?? this.bookId,
    accountId: accountId ?? this.accountId,
    toAccountId: toAccountId.present ? toAccountId.value : this.toAccountId,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    txType: txType ?? this.txType,
    amount: amount ?? this.amount,
    toAmount: toAmount.present ? toAmount.value : this.toAmount,
    occurredAtMs: occurredAtMs ?? this.occurredAtMs,
    tzOffsetMin: tzOffsetMin.present ? tzOffsetMin.value : this.tzOffsetMin,
    note: note.present ? note.value : this.note,
    metadataJson: metadataJson ?? this.metadataJson,
  );
  LedgerTransaction copyWithCompanion(TransactionsCompanion data) {
    return LedgerTransaction(
      id: data.id.present ? data.id.value : this.id,
      version: data.version.present ? data.version.value : this.version,
      isDeleted: data.isDeleted.present ? data.isDeleted.value : this.isDeleted,
      deletedAtMs: data.deletedAtMs.present
          ? data.deletedAtMs.value
          : this.deletedAtMs,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
      syncStatus: data.syncStatus.present
          ? data.syncStatus.value
          : this.syncStatus,
      localRev: data.localRev.present ? data.localRev.value : this.localRev,
      missingParentAttempts: data.missingParentAttempts.present
          ? data.missingParentAttempts.value
          : this.missingParentAttempts,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      createdByName: data.createdByName.present
          ? data.createdByName.value
          : this.createdByName,
      updatedBy: data.updatedBy.present ? data.updatedBy.value : this.updatedBy,
      updatedByName: data.updatedByName.present
          ? data.updatedByName.value
          : this.updatedByName,
      lastDeviceId: data.lastDeviceId.present
          ? data.lastDeviceId.value
          : this.lastDeviceId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      accountId: data.accountId.present ? data.accountId.value : this.accountId,
      toAccountId: data.toAccountId.present
          ? data.toAccountId.value
          : this.toAccountId,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      txType: data.txType.present ? data.txType.value : this.txType,
      amount: data.amount.present ? data.amount.value : this.amount,
      toAmount: data.toAmount.present ? data.toAmount.value : this.toAmount,
      occurredAtMs: data.occurredAtMs.present
          ? data.occurredAtMs.value
          : this.occurredAtMs,
      tzOffsetMin: data.tzOffsetMin.present
          ? data.tzOffsetMin.value
          : this.tzOffsetMin,
      note: data.note.present ? data.note.value : this.note,
      metadataJson: data.metadataJson.present
          ? data.metadataJson.value
          : this.metadataJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LedgerTransaction(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('bookId: $bookId, ')
          ..write('accountId: $accountId, ')
          ..write('toAccountId: $toAccountId, ')
          ..write('categoryId: $categoryId, ')
          ..write('txType: $txType, ')
          ..write('amount: $amount, ')
          ..write('toAmount: $toAmount, ')
          ..write('occurredAtMs: $occurredAtMs, ')
          ..write('tzOffsetMin: $tzOffsetMin, ')
          ..write('note: $note, ')
          ..write('metadataJson: $metadataJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    version,
    isDeleted,
    deletedAtMs,
    createdAtMs,
    updatedAtMs,
    syncStatus,
    localRev,
    missingParentAttempts,
    createdBy,
    createdByName,
    updatedBy,
    updatedByName,
    lastDeviceId,
    bookId,
    accountId,
    toAccountId,
    categoryId,
    txType,
    amount,
    toAmount,
    occurredAtMs,
    tzOffsetMin,
    note,
    metadataJson,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LedgerTransaction &&
          other.id == this.id &&
          other.version == this.version &&
          other.isDeleted == this.isDeleted &&
          other.deletedAtMs == this.deletedAtMs &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs &&
          other.syncStatus == this.syncStatus &&
          other.localRev == this.localRev &&
          other.missingParentAttempts == this.missingParentAttempts &&
          other.createdBy == this.createdBy &&
          other.createdByName == this.createdByName &&
          other.updatedBy == this.updatedBy &&
          other.updatedByName == this.updatedByName &&
          other.lastDeviceId == this.lastDeviceId &&
          other.bookId == this.bookId &&
          other.accountId == this.accountId &&
          other.toAccountId == this.toAccountId &&
          other.categoryId == this.categoryId &&
          other.txType == this.txType &&
          other.amount == this.amount &&
          other.toAmount == this.toAmount &&
          other.occurredAtMs == this.occurredAtMs &&
          other.tzOffsetMin == this.tzOffsetMin &&
          other.note == this.note &&
          other.metadataJson == this.metadataJson);
}

class TransactionsCompanion extends UpdateCompanion<LedgerTransaction> {
  final Value<String> id;
  final Value<int> version;
  final Value<bool> isDeleted;
  final Value<int?> deletedAtMs;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  final Value<int> syncStatus;
  final Value<int> localRev;
  final Value<int> missingParentAttempts;
  final Value<String?> createdBy;
  final Value<String?> createdByName;
  final Value<String?> updatedBy;
  final Value<String?> updatedByName;
  final Value<String?> lastDeviceId;
  final Value<String> bookId;
  final Value<String> accountId;
  final Value<String?> toAccountId;
  final Value<String?> categoryId;
  final Value<int> txType;
  final Value<int> amount;
  final Value<int?> toAmount;
  final Value<int> occurredAtMs;
  final Value<int?> tzOffsetMin;
  final Value<String?> note;
  final Value<String> metadataJson;
  final Value<int> rowid;
  const TransactionsCompanion({
    this.id = const Value.absent(),
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.accountId = const Value.absent(),
    this.toAccountId = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.txType = const Value.absent(),
    this.amount = const Value.absent(),
    this.toAmount = const Value.absent(),
    this.occurredAtMs = const Value.absent(),
    this.tzOffsetMin = const Value.absent(),
    this.note = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransactionsCompanion.insert({
    required String id,
    this.version = const Value.absent(),
    this.isDeleted = const Value.absent(),
    this.deletedAtMs = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
    this.syncStatus = const Value.absent(),
    this.localRev = const Value.absent(),
    this.missingParentAttempts = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.createdByName = const Value.absent(),
    this.updatedBy = const Value.absent(),
    this.updatedByName = const Value.absent(),
    this.lastDeviceId = const Value.absent(),
    required String bookId,
    required String accountId,
    this.toAccountId = const Value.absent(),
    this.categoryId = const Value.absent(),
    required int txType,
    required int amount,
    this.toAmount = const Value.absent(),
    required int occurredAtMs,
    this.tzOffsetMin = const Value.absent(),
    this.note = const Value.absent(),
    this.metadataJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs),
       bookId = Value(bookId),
       accountId = Value(accountId),
       txType = Value(txType),
       amount = Value(amount),
       occurredAtMs = Value(occurredAtMs);
  static Insertable<LedgerTransaction> custom({
    Expression<String>? id,
    Expression<int>? version,
    Expression<bool>? isDeleted,
    Expression<int>? deletedAtMs,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
    Expression<int>? syncStatus,
    Expression<int>? localRev,
    Expression<int>? missingParentAttempts,
    Expression<String>? createdBy,
    Expression<String>? createdByName,
    Expression<String>? updatedBy,
    Expression<String>? updatedByName,
    Expression<String>? lastDeviceId,
    Expression<String>? bookId,
    Expression<String>? accountId,
    Expression<String>? toAccountId,
    Expression<String>? categoryId,
    Expression<int>? txType,
    Expression<int>? amount,
    Expression<int>? toAmount,
    Expression<int>? occurredAtMs,
    Expression<int>? tzOffsetMin,
    Expression<String>? note,
    Expression<String>? metadataJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (version != null) 'version': version,
      if (isDeleted != null) 'is_deleted': isDeleted,
      if (deletedAtMs != null) 'deleted_at_ms': deletedAtMs,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (localRev != null) 'local_rev': localRev,
      if (missingParentAttempts != null)
        'missing_parent_attempts': missingParentAttempts,
      if (createdBy != null) 'created_by': createdBy,
      if (createdByName != null) 'created_by_name': createdByName,
      if (updatedBy != null) 'updated_by': updatedBy,
      if (updatedByName != null) 'updated_by_name': updatedByName,
      if (lastDeviceId != null) 'last_device_id': lastDeviceId,
      if (bookId != null) 'book_id': bookId,
      if (accountId != null) 'account_id': accountId,
      if (toAccountId != null) 'to_account_id': toAccountId,
      if (categoryId != null) 'category_id': categoryId,
      if (txType != null) 'tx_type': txType,
      if (amount != null) 'amount': amount,
      if (toAmount != null) 'to_amount': toAmount,
      if (occurredAtMs != null) 'occurred_at_ms': occurredAtMs,
      if (tzOffsetMin != null) 'tz_offset_min': tzOffsetMin,
      if (note != null) 'note': note,
      if (metadataJson != null) 'metadata_json': metadataJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransactionsCompanion copyWith({
    Value<String>? id,
    Value<int>? version,
    Value<bool>? isDeleted,
    Value<int?>? deletedAtMs,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
    Value<int>? syncStatus,
    Value<int>? localRev,
    Value<int>? missingParentAttempts,
    Value<String?>? createdBy,
    Value<String?>? createdByName,
    Value<String?>? updatedBy,
    Value<String?>? updatedByName,
    Value<String?>? lastDeviceId,
    Value<String>? bookId,
    Value<String>? accountId,
    Value<String?>? toAccountId,
    Value<String?>? categoryId,
    Value<int>? txType,
    Value<int>? amount,
    Value<int?>? toAmount,
    Value<int>? occurredAtMs,
    Value<int?>? tzOffsetMin,
    Value<String?>? note,
    Value<String>? metadataJson,
    Value<int>? rowid,
  }) {
    return TransactionsCompanion(
      id: id ?? this.id,
      version: version ?? this.version,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAtMs: deletedAtMs ?? this.deletedAtMs,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      syncStatus: syncStatus ?? this.syncStatus,
      localRev: localRev ?? this.localRev,
      missingParentAttempts:
          missingParentAttempts ?? this.missingParentAttempts,
      createdBy: createdBy ?? this.createdBy,
      createdByName: createdByName ?? this.createdByName,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedByName: updatedByName ?? this.updatedByName,
      lastDeviceId: lastDeviceId ?? this.lastDeviceId,
      bookId: bookId ?? this.bookId,
      accountId: accountId ?? this.accountId,
      toAccountId: toAccountId ?? this.toAccountId,
      categoryId: categoryId ?? this.categoryId,
      txType: txType ?? this.txType,
      amount: amount ?? this.amount,
      toAmount: toAmount ?? this.toAmount,
      occurredAtMs: occurredAtMs ?? this.occurredAtMs,
      tzOffsetMin: tzOffsetMin ?? this.tzOffsetMin,
      note: note ?? this.note,
      metadataJson: metadataJson ?? this.metadataJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (version.present) {
      map['version'] = Variable<int>(version.value);
    }
    if (isDeleted.present) {
      map['is_deleted'] = Variable<bool>(isDeleted.value);
    }
    if (deletedAtMs.present) {
      map['deleted_at_ms'] = Variable<int>(deletedAtMs.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<int>(syncStatus.value);
    }
    if (localRev.present) {
      map['local_rev'] = Variable<int>(localRev.value);
    }
    if (missingParentAttempts.present) {
      map['missing_parent_attempts'] = Variable<int>(
        missingParentAttempts.value,
      );
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (createdByName.present) {
      map['created_by_name'] = Variable<String>(createdByName.value);
    }
    if (updatedBy.present) {
      map['updated_by'] = Variable<String>(updatedBy.value);
    }
    if (updatedByName.present) {
      map['updated_by_name'] = Variable<String>(updatedByName.value);
    }
    if (lastDeviceId.present) {
      map['last_device_id'] = Variable<String>(lastDeviceId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (accountId.present) {
      map['account_id'] = Variable<String>(accountId.value);
    }
    if (toAccountId.present) {
      map['to_account_id'] = Variable<String>(toAccountId.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (txType.present) {
      map['tx_type'] = Variable<int>(txType.value);
    }
    if (amount.present) {
      map['amount'] = Variable<int>(amount.value);
    }
    if (toAmount.present) {
      map['to_amount'] = Variable<int>(toAmount.value);
    }
    if (occurredAtMs.present) {
      map['occurred_at_ms'] = Variable<int>(occurredAtMs.value);
    }
    if (tzOffsetMin.present) {
      map['tz_offset_min'] = Variable<int>(tzOffsetMin.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (metadataJson.present) {
      map['metadata_json'] = Variable<String>(metadataJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransactionsCompanion(')
          ..write('id: $id, ')
          ..write('version: $version, ')
          ..write('isDeleted: $isDeleted, ')
          ..write('deletedAtMs: $deletedAtMs, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('localRev: $localRev, ')
          ..write('missingParentAttempts: $missingParentAttempts, ')
          ..write('createdBy: $createdBy, ')
          ..write('createdByName: $createdByName, ')
          ..write('updatedBy: $updatedBy, ')
          ..write('updatedByName: $updatedByName, ')
          ..write('lastDeviceId: $lastDeviceId, ')
          ..write('bookId: $bookId, ')
          ..write('accountId: $accountId, ')
          ..write('toAccountId: $toAccountId, ')
          ..write('categoryId: $categoryId, ')
          ..write('txType: $txType, ')
          ..write('amount: $amount, ')
          ..write('toAmount: $toAmount, ')
          ..write('occurredAtMs: $occurredAtMs, ')
          ..write('tzOffsetMin: $tzOffsetMin, ')
          ..write('note: $note, ')
          ..write('metadataJson: $metadataJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $SyncStatesTable syncStates = $SyncStatesTable(this);
  late final $SyncOutboxTable syncOutbox = $SyncOutboxTable(this);
  late final $SyncInboxTable syncInbox = $SyncInboxTable(this);
  late final $SyncConflictsTable syncConflicts = $SyncConflictsTable(this);
  late final $BooksTable books = $BooksTable(this);
  late final $AccountsTable accounts = $AccountsTable(this);
  late final $LocalAccountBalancesTable localAccountBalances =
      $LocalAccountBalancesTable(this);
  late final $CategoriesTable categories = $CategoriesTable(this);
  late final $TransactionsTable transactions = $TransactionsTable(this);
  late final Index idxConflictsOpen = Index(
    'idx_conflicts_open',
    'CREATE INDEX idx_conflicts_open ON sync_conflicts (state, opened_at_ms) WHERE state = \'OPEN\'',
  );
  late final Index idxConflictsRow = Index(
    'idx_conflicts_row',
    'CREATE INDEX idx_conflicts_row ON sync_conflicts (entity, row_id)',
  );
  late final Index idxBooksPending = Index(
    'idx_books_pending',
    'CREATE INDEX idx_books_pending ON books (sync_status) WHERE sync_status <> 0',
  );
  late final Index idxAccountsPending = Index(
    'idx_accounts_pending',
    'CREATE INDEX idx_accounts_pending ON accounts (sync_status) WHERE sync_status <> 0',
  );
  late final Index idxCategoriesPending = Index(
    'idx_categories_pending',
    'CREATE INDEX idx_categories_pending ON categories (sync_status) WHERE sync_status <> 0',
  );
  late final Index idxTxPending = Index(
    'idx_tx_pending',
    'CREATE INDEX idx_tx_pending ON transactions (sync_status) WHERE sync_status <> 0',
  );
  late final Index idxTxBookTime = Index(
    'idx_tx_book_time',
    'CREATE INDEX idx_tx_book_time ON transactions (book_id, is_deleted, occurred_at_ms)',
  );
  late final Index idxTxAccount = Index(
    'idx_tx_account',
    'CREATE INDEX idx_tx_account ON transactions (account_id)',
  );
  late final Index idxTxToAccount = Index(
    'idx_tx_to_account',
    'CREATE INDEX idx_tx_to_account ON transactions (to_account_id)',
  );
  late final Index idxTxCategory = Index(
    'idx_tx_category',
    'CREATE INDEX idx_tx_category ON transactions (category_id)',
  );
  late final LedgerDao ledgerDao = LedgerDao(this as AppDatabase);
  late final SyncDao syncDao = SyncDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    syncStates,
    syncOutbox,
    syncInbox,
    syncConflicts,
    books,
    accounts,
    localAccountBalances,
    categories,
    transactions,
    idxConflictsOpen,
    idxConflictsRow,
    idxBooksPending,
    idxAccountsPending,
    idxCategoriesPending,
    idxTxPending,
    idxTxBookTime,
    idxTxAccount,
    idxTxToAccount,
    idxTxCategory,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'accounts',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('local_account_balances', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$SyncStatesTableCreateCompanionBuilder = SyncStatesCompanion Function({
  required String bookId,
  required String userId,
  required String deviceId,
  Value<int> syncEpoch,
  Value<int> lastSyncSeq,
  Value<int?> lastSyncAtMs,
  Value<bool> syncPaused,
  Value<String?> pauseReason,
  Value<int> applyFailureCount,
  Value<String?> leaseOwner,
  Value<int?> leaseExpiresAtMs,
  Value<String> role,
  Value<String> membershipStatus,
  Value<int> lastEventId,
  Value<int?> conflictsSyncedAtMs,
  Value<int?> registeredAtMs,
  Value<int> rowid,
});
typedef $$SyncStatesTableUpdateCompanionBuilder = SyncStatesCompanion Function({
  Value<String> bookId,
  Value<String> userId,
  Value<String> deviceId,
  Value<int> syncEpoch,
  Value<int> lastSyncSeq,
  Value<int?> lastSyncAtMs,
  Value<bool> syncPaused,
  Value<String?> pauseReason,
  Value<int> applyFailureCount,
  Value<String?> leaseOwner,
  Value<int?> leaseExpiresAtMs,
  Value<String> role,
  Value<String> membershipStatus,
  Value<int> lastEventId,
  Value<int?> conflictsSyncedAtMs,
  Value<int?> registeredAtMs,
  Value<int> rowid,
});

class $$SyncStatesTableFilterComposer
    extends Composer<_$AppDatabase, $SyncStatesTable> {
  $$SyncStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncEpoch => $composableBuilder(
    column: $table.syncEpoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSyncSeq => $composableBuilder(
    column: $table.lastSyncSeq,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSyncAtMs => $composableBuilder(
    column: $table.lastSyncAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get syncPaused => $composableBuilder(
    column: $table.syncPaused,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pauseReason => $composableBuilder(
    column: $table.pauseReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get applyFailureCount => $composableBuilder(
    column: $table.applyFailureCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get leaseOwner => $composableBuilder(
    column: $table.leaseOwner,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leaseExpiresAtMs => $composableBuilder(
    column: $table.leaseExpiresAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get membershipStatus => $composableBuilder(
    column: $table.membershipStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastEventId => $composableBuilder(
    column: $table.lastEventId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get conflictsSyncedAtMs => $composableBuilder(
    column: $table.conflictsSyncedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get registeredAtMs => $composableBuilder(
    column: $table.registeredAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncStatesTable> {
  $$SyncStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get bookId => $composableBuilder(
    column: $table.bookId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get deviceId => $composableBuilder(
    column: $table.deviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncEpoch => $composableBuilder(
    column: $table.syncEpoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncSeq => $composableBuilder(
    column: $table.lastSyncSeq,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncAtMs => $composableBuilder(
    column: $table.lastSyncAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get syncPaused => $composableBuilder(
    column: $table.syncPaused,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pauseReason => $composableBuilder(
    column: $table.pauseReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get applyFailureCount => $composableBuilder(
    column: $table.applyFailureCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get leaseOwner => $composableBuilder(
    column: $table.leaseOwner,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leaseExpiresAtMs => $composableBuilder(
    column: $table.leaseExpiresAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get membershipStatus => $composableBuilder(
    column: $table.membershipStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastEventId => $composableBuilder(
    column: $table.lastEventId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get conflictsSyncedAtMs => $composableBuilder(
    column: $table.conflictsSyncedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get registeredAtMs => $composableBuilder(
    column: $table.registeredAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncStatesTable> {
  $$SyncStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookId =>
      $composableBuilder(column: $table.bookId, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get deviceId =>
      $composableBuilder(column: $table.deviceId, builder: (column) => column);

  GeneratedColumn<int> get syncEpoch =>
      $composableBuilder(column: $table.syncEpoch, builder: (column) => column);

  GeneratedColumn<int> get lastSyncSeq => $composableBuilder(
    column: $table.lastSyncSeq,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSyncAtMs => $composableBuilder(
    column: $table.lastSyncAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get syncPaused => $composableBuilder(
    column: $table.syncPaused,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pauseReason => $composableBuilder(
    column: $table.pauseReason,
    builder: (column) => column,
  );

  GeneratedColumn<int> get applyFailureCount => $composableBuilder(
    column: $table.applyFailureCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get leaseOwner => $composableBuilder(
    column: $table.leaseOwner,
    builder: (column) => column,
  );

  GeneratedColumn<int> get leaseExpiresAtMs => $composableBuilder(
    column: $table.leaseExpiresAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get membershipStatus => $composableBuilder(
    column: $table.membershipStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastEventId => $composableBuilder(
    column: $table.lastEventId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get conflictsSyncedAtMs => $composableBuilder(
    column: $table.conflictsSyncedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get registeredAtMs => $composableBuilder(
    column: $table.registeredAtMs,
    builder: (column) => column,
  );
}

class $$SyncStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncStatesTable,
          SyncState,
          $$SyncStatesTableFilterComposer,
          $$SyncStatesTableOrderingComposer,
          $$SyncStatesTableAnnotationComposer,
          $$SyncStatesTableCreateCompanionBuilder,
          $$SyncStatesTableUpdateCompanionBuilder,
          (
            SyncState,
            BaseReferences<_$AppDatabase, $SyncStatesTable, SyncState>,
          ),
          SyncState,
          PrefetchHooks Function()
        > {
  $$SyncStatesTableTableManager(_$AppDatabase db, $SyncStatesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookId = const Value.absent(),
                Value<String> userId = const Value.absent(),
                Value<String> deviceId = const Value.absent(),
                Value<int> syncEpoch = const Value.absent(),
                Value<int> lastSyncSeq = const Value.absent(),
                Value<int?> lastSyncAtMs = const Value.absent(),
                Value<bool> syncPaused = const Value.absent(),
                Value<String?> pauseReason = const Value.absent(),
                Value<int> applyFailureCount = const Value.absent(),
                Value<String?> leaseOwner = const Value.absent(),
                Value<int?> leaseExpiresAtMs = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String> membershipStatus = const Value.absent(),
                Value<int> lastEventId = const Value.absent(),
                Value<int?> conflictsSyncedAtMs = const Value.absent(),
                Value<int?> registeredAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncStatesCompanion(
                bookId: bookId,
                userId: userId,
                deviceId: deviceId,
                syncEpoch: syncEpoch,
                lastSyncSeq: lastSyncSeq,
                lastSyncAtMs: lastSyncAtMs,
                syncPaused: syncPaused,
                pauseReason: pauseReason,
                applyFailureCount: applyFailureCount,
                leaseOwner: leaseOwner,
                leaseExpiresAtMs: leaseExpiresAtMs,
                role: role,
                membershipStatus: membershipStatus,
                lastEventId: lastEventId,
                conflictsSyncedAtMs: conflictsSyncedAtMs,
                registeredAtMs: registeredAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookId,
                required String userId,
                required String deviceId,
                Value<int> syncEpoch = const Value.absent(),
                Value<int> lastSyncSeq = const Value.absent(),
                Value<int?> lastSyncAtMs = const Value.absent(),
                Value<bool> syncPaused = const Value.absent(),
                Value<String?> pauseReason = const Value.absent(),
                Value<int> applyFailureCount = const Value.absent(),
                Value<String?> leaseOwner = const Value.absent(),
                Value<int?> leaseExpiresAtMs = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String> membershipStatus = const Value.absent(),
                Value<int> lastEventId = const Value.absent(),
                Value<int?> conflictsSyncedAtMs = const Value.absent(),
                Value<int?> registeredAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncStatesCompanion.insert(
                bookId: bookId,
                userId: userId,
                deviceId: deviceId,
                syncEpoch: syncEpoch,
                lastSyncSeq: lastSyncSeq,
                lastSyncAtMs: lastSyncAtMs,
                syncPaused: syncPaused,
                pauseReason: pauseReason,
                applyFailureCount: applyFailureCount,
                leaseOwner: leaseOwner,
                leaseExpiresAtMs: leaseExpiresAtMs,
                role: role,
                membershipStatus: membershipStatus,
                lastEventId: lastEventId,
                conflictsSyncedAtMs: conflictsSyncedAtMs,
                registeredAtMs: registeredAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncStatesTable, SyncState>(table),
                  BaseReferences<_$AppDatabase, $SyncStatesTable, SyncState>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncStatesTable,
      SyncState,
      $$SyncStatesTableFilterComposer,
      $$SyncStatesTableOrderingComposer,
      $$SyncStatesTableAnnotationComposer,
      $$SyncStatesTableCreateCompanionBuilder,
      $$SyncStatesTableUpdateCompanionBuilder,
      (SyncState, BaseReferences<_$AppDatabase, $SyncStatesTable, SyncState>),
      SyncState,
      PrefetchHooks Function()
    >;
typedef $$SyncOutboxTableCreateCompanionBuilder = SyncOutboxCompanion Function({
  required String batchId,
  required int syncEpoch,
  required String payloadJson,
  required String revMapJson,
  Value<int> attemptCount,
  Value<int?> nextAttemptAtMs,
  required int createdAtMs,
  Value<int> rowid,
});
typedef $$SyncOutboxTableUpdateCompanionBuilder = SyncOutboxCompanion Function({
  Value<String> batchId,
  Value<int> syncEpoch,
  Value<String> payloadJson,
  Value<String> revMapJson,
  Value<int> attemptCount,
  Value<int?> nextAttemptAtMs,
  Value<int> createdAtMs,
  Value<int> rowid,
});

class $$SyncOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncEpoch => $composableBuilder(
    column: $table.syncEpoch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get revMapJson => $composableBuilder(
    column: $table.revMapJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get nextAttemptAtMs => $composableBuilder(
    column: $table.nextAttemptAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncEpoch => $composableBuilder(
    column: $table.syncEpoch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get revMapJson => $composableBuilder(
    column: $table.revMapJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get nextAttemptAtMs => $composableBuilder(
    column: $table.nextAttemptAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncOutboxTable> {
  $$SyncOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<int> get syncEpoch =>
      $composableBuilder(column: $table.syncEpoch, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get revMapJson => $composableBuilder(
    column: $table.revMapJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get attemptCount => $composableBuilder(
    column: $table.attemptCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get nextAttemptAtMs => $composableBuilder(
    column: $table.nextAttemptAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$SyncOutboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncOutboxTable,
          SyncOutboxBatch,
          $$SyncOutboxTableFilterComposer,
          $$SyncOutboxTableOrderingComposer,
          $$SyncOutboxTableAnnotationComposer,
          $$SyncOutboxTableCreateCompanionBuilder,
          $$SyncOutboxTableUpdateCompanionBuilder,
          (
            SyncOutboxBatch,
            BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxBatch>,
          ),
          SyncOutboxBatch,
          PrefetchHooks Function()
        > {
  $$SyncOutboxTableTableManager(_$AppDatabase db, $SyncOutboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> batchId = const Value.absent(),
                Value<int> syncEpoch = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<String> revMapJson = const Value.absent(),
                Value<int> attemptCount = const Value.absent(),
                Value<int?> nextAttemptAtMs = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion(
                batchId: batchId,
                syncEpoch: syncEpoch,
                payloadJson: payloadJson,
                revMapJson: revMapJson,
                attemptCount: attemptCount,
                nextAttemptAtMs: nextAttemptAtMs,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String batchId,
                required int syncEpoch,
                required String payloadJson,
                required String revMapJson,
                Value<int> attemptCount = const Value.absent(),
                Value<int?> nextAttemptAtMs = const Value.absent(),
                required int createdAtMs,
                Value<int> rowid = const Value.absent(),
              }) => SyncOutboxCompanion.insert(
                batchId: batchId,
                syncEpoch: syncEpoch,
                payloadJson: payloadJson,
                revMapJson: revMapJson,
                attemptCount: attemptCount,
                nextAttemptAtMs: nextAttemptAtMs,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncOutboxTable, SyncOutboxBatch>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncOutboxTable,
                    SyncOutboxBatch
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncOutboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncOutboxTable,
      SyncOutboxBatch,
      $$SyncOutboxTableFilterComposer,
      $$SyncOutboxTableOrderingComposer,
      $$SyncOutboxTableAnnotationComposer,
      $$SyncOutboxTableCreateCompanionBuilder,
      $$SyncOutboxTableUpdateCompanionBuilder,
      (
        SyncOutboxBatch,
        BaseReferences<_$AppDatabase, $SyncOutboxTable, SyncOutboxBatch>,
      ),
      SyncOutboxBatch,
      PrefetchHooks Function()
    >;
typedef $$SyncInboxTableCreateCompanionBuilder = SyncInboxCompanion Function({
  Value<int> seqNo,
  required String sessionId,
  required String kind,
  required String entity,
  required String rowId,
  required String payloadJson,
  required int watermark,
});
typedef $$SyncInboxTableUpdateCompanionBuilder = SyncInboxCompanion Function({
  Value<int> seqNo,
  Value<String> sessionId,
  Value<String> kind,
  Value<String> entity,
  Value<String> rowId,
  Value<String> payloadJson,
  Value<int> watermark,
});

class $$SyncInboxTableFilterComposer
    extends Composer<_$AppDatabase, $SyncInboxTable> {
  $$SyncInboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get seqNo => $composableBuilder(
    column: $table.seqNo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entity => $composableBuilder(
    column: $table.entity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get watermark => $composableBuilder(
    column: $table.watermark,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncInboxTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncInboxTable> {
  $$SyncInboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get seqNo => $composableBuilder(
    column: $table.seqNo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entity => $composableBuilder(
    column: $table.entity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get watermark => $composableBuilder(
    column: $table.watermark,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncInboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncInboxTable> {
  $$SyncInboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get seqNo =>
      $composableBuilder(column: $table.seqNo, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get entity =>
      $composableBuilder(column: $table.entity, builder: (column) => column);

  GeneratedColumn<String> get rowId =>
      $composableBuilder(column: $table.rowId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get watermark =>
      $composableBuilder(column: $table.watermark, builder: (column) => column);
}

class $$SyncInboxTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncInboxTable,
          SyncInboxEntry,
          $$SyncInboxTableFilterComposer,
          $$SyncInboxTableOrderingComposer,
          $$SyncInboxTableAnnotationComposer,
          $$SyncInboxTableCreateCompanionBuilder,
          $$SyncInboxTableUpdateCompanionBuilder,
          (
            SyncInboxEntry,
            BaseReferences<_$AppDatabase, $SyncInboxTable, SyncInboxEntry>,
          ),
          SyncInboxEntry,
          PrefetchHooks Function()
        > {
  $$SyncInboxTableTableManager(_$AppDatabase db, $SyncInboxTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncInboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncInboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncInboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> seqNo = const Value.absent(),
                Value<String> sessionId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> entity = const Value.absent(),
                Value<String> rowId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> watermark = const Value.absent(),
              }) => SyncInboxCompanion(
                seqNo: seqNo,
                sessionId: sessionId,
                kind: kind,
                entity: entity,
                rowId: rowId,
                payloadJson: payloadJson,
                watermark: watermark,
              ),
          createCompanionCallback:
              ({
                Value<int> seqNo = const Value.absent(),
                required String sessionId,
                required String kind,
                required String entity,
                required String rowId,
                required String payloadJson,
                required int watermark,
              }) => SyncInboxCompanion.insert(
                seqNo: seqNo,
                sessionId: sessionId,
                kind: kind,
                entity: entity,
                rowId: rowId,
                payloadJson: payloadJson,
                watermark: watermark,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncInboxTable, SyncInboxEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncInboxTable,
                    SyncInboxEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncInboxTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncInboxTable,
      SyncInboxEntry,
      $$SyncInboxTableFilterComposer,
      $$SyncInboxTableOrderingComposer,
      $$SyncInboxTableAnnotationComposer,
      $$SyncInboxTableCreateCompanionBuilder,
      $$SyncInboxTableUpdateCompanionBuilder,
      (
        SyncInboxEntry,
        BaseReferences<_$AppDatabase, $SyncInboxTable, SyncInboxEntry>,
      ),
      SyncInboxEntry,
      PrefetchHooks Function()
    >;
typedef $$SyncConflictsTableCreateCompanionBuilder =
    SyncConflictsCompanion Function({
      required String id,
      Value<String?> serverConflictId,
      required String entity,
      required String rowId,
      required String kind,
      required String state,
      Value<String?> resolution,
      Value<String?> invalidatedReason,
      required int baseVersion,
      Value<int?> serverVersion,
      required String localRowJson,
      Value<String?> serverRowJson,
      Value<String> diffFieldsJson,
      Value<String?> remoteActorUserId,
      Value<String?> remoteActorName,
      Value<String?> remoteDeviceId,
      Value<int?> remoteUpdatedAtMs,
      required int openedAtMs,
      Value<int?> resolvedAtMs,
      Value<String?> resolvedByName,
      required int serverUpdatedAtMs,
      Value<String?> note,
      Value<int> rowid,
    });
typedef $$SyncConflictsTableUpdateCompanionBuilder =
    SyncConflictsCompanion Function({
      Value<String> id,
      Value<String?> serverConflictId,
      Value<String> entity,
      Value<String> rowId,
      Value<String> kind,
      Value<String> state,
      Value<String?> resolution,
      Value<String?> invalidatedReason,
      Value<int> baseVersion,
      Value<int?> serverVersion,
      Value<String> localRowJson,
      Value<String?> serverRowJson,
      Value<String> diffFieldsJson,
      Value<String?> remoteActorUserId,
      Value<String?> remoteActorName,
      Value<String?> remoteDeviceId,
      Value<int?> remoteUpdatedAtMs,
      Value<int> openedAtMs,
      Value<int?> resolvedAtMs,
      Value<String?> resolvedByName,
      Value<int> serverUpdatedAtMs,
      Value<String?> note,
      Value<int> rowid,
    });

class $$SyncConflictsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverConflictId => $composableBuilder(
    column: $table.serverConflictId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entity => $composableBuilder(
    column: $table.entity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get invalidatedReason => $composableBuilder(
    column: $table.invalidatedReason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localRowJson => $composableBuilder(
    column: $table.localRowJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverRowJson => $composableBuilder(
    column: $table.serverRowJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get diffFieldsJson => $composableBuilder(
    column: $table.diffFieldsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteActorUserId => $composableBuilder(
    column: $table.remoteActorUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteActorName => $composableBuilder(
    column: $table.remoteActorName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteDeviceId => $composableBuilder(
    column: $table.remoteDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get remoteUpdatedAtMs => $composableBuilder(
    column: $table.remoteUpdatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get openedAtMs => $composableBuilder(
    column: $table.openedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get resolvedAtMs => $composableBuilder(
    column: $table.resolvedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resolvedByName => $composableBuilder(
    column: $table.resolvedByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get serverUpdatedAtMs => $composableBuilder(
    column: $table.serverUpdatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncConflictsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverConflictId => $composableBuilder(
    column: $table.serverConflictId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entity => $composableBuilder(
    column: $table.entity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rowId => $composableBuilder(
    column: $table.rowId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get invalidatedReason => $composableBuilder(
    column: $table.invalidatedReason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localRowJson => $composableBuilder(
    column: $table.localRowJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverRowJson => $composableBuilder(
    column: $table.serverRowJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get diffFieldsJson => $composableBuilder(
    column: $table.diffFieldsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteActorUserId => $composableBuilder(
    column: $table.remoteActorUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteActorName => $composableBuilder(
    column: $table.remoteActorName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteDeviceId => $composableBuilder(
    column: $table.remoteDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get remoteUpdatedAtMs => $composableBuilder(
    column: $table.remoteUpdatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get openedAtMs => $composableBuilder(
    column: $table.openedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get resolvedAtMs => $composableBuilder(
    column: $table.resolvedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resolvedByName => $composableBuilder(
    column: $table.resolvedByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get serverUpdatedAtMs => $composableBuilder(
    column: $table.serverUpdatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncConflictsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncConflictsTable> {
  $$SyncConflictsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverConflictId => $composableBuilder(
    column: $table.serverConflictId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get entity =>
      $composableBuilder(column: $table.entity, builder: (column) => column);

  GeneratedColumn<String> get rowId =>
      $composableBuilder(column: $table.rowId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<String> get resolution => $composableBuilder(
    column: $table.resolution,
    builder: (column) => column,
  );

  GeneratedColumn<String> get invalidatedReason => $composableBuilder(
    column: $table.invalidatedReason,
    builder: (column) => column,
  );

  GeneratedColumn<int> get baseVersion => $composableBuilder(
    column: $table.baseVersion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localRowJson => $composableBuilder(
    column: $table.localRowJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverRowJson => $composableBuilder(
    column: $table.serverRowJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get diffFieldsJson => $composableBuilder(
    column: $table.diffFieldsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteActorUserId => $composableBuilder(
    column: $table.remoteActorUserId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteActorName => $composableBuilder(
    column: $table.remoteActorName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteDeviceId => $composableBuilder(
    column: $table.remoteDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get remoteUpdatedAtMs => $composableBuilder(
    column: $table.remoteUpdatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get openedAtMs => $composableBuilder(
    column: $table.openedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get resolvedAtMs => $composableBuilder(
    column: $table.resolvedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get resolvedByName => $composableBuilder(
    column: $table.resolvedByName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get serverUpdatedAtMs => $composableBuilder(
    column: $table.serverUpdatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);
}

class $$SyncConflictsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncConflictsTable,
          SyncConflict,
          $$SyncConflictsTableFilterComposer,
          $$SyncConflictsTableOrderingComposer,
          $$SyncConflictsTableAnnotationComposer,
          $$SyncConflictsTableCreateCompanionBuilder,
          $$SyncConflictsTableUpdateCompanionBuilder,
          (
            SyncConflict,
            BaseReferences<_$AppDatabase, $SyncConflictsTable, SyncConflict>,
          ),
          SyncConflict,
          PrefetchHooks Function()
        > {
  $$SyncConflictsTableTableManager(_$AppDatabase db, $SyncConflictsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncConflictsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncConflictsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncConflictsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> serverConflictId = const Value.absent(),
                Value<String> entity = const Value.absent(),
                Value<String> rowId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<String?> resolution = const Value.absent(),
                Value<String?> invalidatedReason = const Value.absent(),
                Value<int> baseVersion = const Value.absent(),
                Value<int?> serverVersion = const Value.absent(),
                Value<String> localRowJson = const Value.absent(),
                Value<String?> serverRowJson = const Value.absent(),
                Value<String> diffFieldsJson = const Value.absent(),
                Value<String?> remoteActorUserId = const Value.absent(),
                Value<String?> remoteActorName = const Value.absent(),
                Value<String?> remoteDeviceId = const Value.absent(),
                Value<int?> remoteUpdatedAtMs = const Value.absent(),
                Value<int> openedAtMs = const Value.absent(),
                Value<int?> resolvedAtMs = const Value.absent(),
                Value<String?> resolvedByName = const Value.absent(),
                Value<int> serverUpdatedAtMs = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncConflictsCompanion(
                id: id,
                serverConflictId: serverConflictId,
                entity: entity,
                rowId: rowId,
                kind: kind,
                state: state,
                resolution: resolution,
                invalidatedReason: invalidatedReason,
                baseVersion: baseVersion,
                serverVersion: serverVersion,
                localRowJson: localRowJson,
                serverRowJson: serverRowJson,
                diffFieldsJson: diffFieldsJson,
                remoteActorUserId: remoteActorUserId,
                remoteActorName: remoteActorName,
                remoteDeviceId: remoteDeviceId,
                remoteUpdatedAtMs: remoteUpdatedAtMs,
                openedAtMs: openedAtMs,
                resolvedAtMs: resolvedAtMs,
                resolvedByName: resolvedByName,
                serverUpdatedAtMs: serverUpdatedAtMs,
                note: note,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> serverConflictId = const Value.absent(),
                required String entity,
                required String rowId,
                required String kind,
                required String state,
                Value<String?> resolution = const Value.absent(),
                Value<String?> invalidatedReason = const Value.absent(),
                required int baseVersion,
                Value<int?> serverVersion = const Value.absent(),
                required String localRowJson,
                Value<String?> serverRowJson = const Value.absent(),
                Value<String> diffFieldsJson = const Value.absent(),
                Value<String?> remoteActorUserId = const Value.absent(),
                Value<String?> remoteActorName = const Value.absent(),
                Value<String?> remoteDeviceId = const Value.absent(),
                Value<int?> remoteUpdatedAtMs = const Value.absent(),
                required int openedAtMs,
                Value<int?> resolvedAtMs = const Value.absent(),
                Value<String?> resolvedByName = const Value.absent(),
                required int serverUpdatedAtMs,
                Value<String?> note = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncConflictsCompanion.insert(
                id: id,
                serverConflictId: serverConflictId,
                entity: entity,
                rowId: rowId,
                kind: kind,
                state: state,
                resolution: resolution,
                invalidatedReason: invalidatedReason,
                baseVersion: baseVersion,
                serverVersion: serverVersion,
                localRowJson: localRowJson,
                serverRowJson: serverRowJson,
                diffFieldsJson: diffFieldsJson,
                remoteActorUserId: remoteActorUserId,
                remoteActorName: remoteActorName,
                remoteDeviceId: remoteDeviceId,
                remoteUpdatedAtMs: remoteUpdatedAtMs,
                openedAtMs: openedAtMs,
                resolvedAtMs: resolvedAtMs,
                resolvedByName: resolvedByName,
                serverUpdatedAtMs: serverUpdatedAtMs,
                note: note,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncConflictsTable, SyncConflict>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $SyncConflictsTable,
                    SyncConflict
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SyncConflictsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncConflictsTable,
      SyncConflict,
      $$SyncConflictsTableFilterComposer,
      $$SyncConflictsTableOrderingComposer,
      $$SyncConflictsTableAnnotationComposer,
      $$SyncConflictsTableCreateCompanionBuilder,
      $$SyncConflictsTableUpdateCompanionBuilder,
      (
        SyncConflict,
        BaseReferences<_$AppDatabase, $SyncConflictsTable, SyncConflict>,
      ),
      SyncConflict,
      PrefetchHooks Function()
    >;
typedef $$BooksTableCreateCompanionBuilder = BooksCompanion Function({
  required String id,
  Value<int> version,
  Value<bool> isDeleted,
  Value<int?> deletedAtMs,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int> syncStatus,
  Value<int> localRev,
  Value<int> missingParentAttempts,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> updatedBy,
  Value<String?> updatedByName,
  Value<String?> lastDeviceId,
  required String name,
  Value<String> currency,
  Value<String?> icon,
  Value<int> sortOrder,
  Value<int> rowid,
});
typedef $$BooksTableUpdateCompanionBuilder = BooksCompanion Function({
  Value<String> id,
  Value<int> version,
  Value<bool> isDeleted,
  Value<int?> deletedAtMs,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int> syncStatus,
  Value<int> localRev,
  Value<int> missingParentAttempts,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> updatedBy,
  Value<String?> updatedByName,
  Value<String?> lastDeviceId,
  Value<String> name,
  Value<String> currency,
  Value<String?> icon,
  Value<int> sortOrder,
  Value<int> rowid,
});

final class $$BooksTableReferences
    extends BaseReferences<_$AppDatabase, $BooksTable, Book> {
  $$BooksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$AccountsTable, List<Account>> _accountsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.accounts,
    aliasName: 'books__id__accounts__book_id',
  );

  $$AccountsTableProcessedTableManager get accountsRefs {
    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_accountsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CategoriesTable, List<Category>>
  _categoriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.categories,
    aliasName: 'books__id__categories__book_id',
  );

  $$CategoriesTableProcessedTableManager get categoriesRefs {
    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_categoriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransactionsTable, List<LedgerTransaction>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'books__id__transactions__book_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BooksTableFilterComposer extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> accountsRefs(
    Expression<bool> Function($$AccountsTableFilterComposer f) f,
  ) {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> categoriesRefs(
    Expression<bool> Function($$CategoriesTableFilterComposer f) f,
  ) {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BooksTableOrderingComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localRev =>
      $composableBuilder(column: $table.localRev, builder: (column) => column);

  GeneratedColumn<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> accountsRefs<T extends Object>(
    Expression<T> Function($$AccountsTableAnnotationComposer a) f,
  ) {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> categoriesRefs<T extends Object>(
    Expression<T> Function($$CategoriesTableAnnotationComposer a) f,
  ) {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BooksTable,
          Book,
          $$BooksTableFilterComposer,
          $$BooksTableOrderingComposer,
          $$BooksTableAnnotationComposer,
          $$BooksTableCreateCompanionBuilder,
          $$BooksTableUpdateCompanionBuilder,
          (Book, $$BooksTableReferences),
          Book,
          PrefetchHooks Function({
            bool accountsRefs,
            bool categoriesRefs,
            bool transactionsRefs,
          })
        > {
  $$BooksTableTableManager(_$AppDatabase db, $BooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                name: name,
                currency: currency,
                icon: icon,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                required String name,
                Value<String> currency = const Value.absent(),
                Value<String?> icon = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BooksCompanion.insert(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                name: name,
                currency: currency,
                icon: icon,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BooksTable, Book>(table),
                  $$BooksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                accountsRefs = false,
                categoriesRefs = false,
                transactionsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (accountsRefs) db.accounts,
                    if (categoriesRefs) db.categories,
                    if (transactionsRefs) db.transactions,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (accountsRefs)
                        await $_getPrefetchedDataByColumns<
                          Book,
                          $BooksTable,
                          Account,
                          $AccountsTable
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._accountsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).accountsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'book_id',
                          typedResults: items,
                        ),
                      if (categoriesRefs)
                        await $_getPrefetchedDataByColumns<
                          Book,
                          $BooksTable,
                          Category,
                          $CategoriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._categoriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).categoriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'book_id',
                          typedResults: items,
                        ),
                      if (transactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Book,
                          $BooksTable,
                          LedgerTransaction,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._transactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'book_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$BooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BooksTable,
      Book,
      $$BooksTableFilterComposer,
      $$BooksTableOrderingComposer,
      $$BooksTableAnnotationComposer,
      $$BooksTableCreateCompanionBuilder,
      $$BooksTableUpdateCompanionBuilder,
      (Book, $$BooksTableReferences),
      Book,
      PrefetchHooks Function({
        bool accountsRefs,
        bool categoriesRefs,
        bool transactionsRefs,
      })
    >;
typedef $$AccountsTableCreateCompanionBuilder = AccountsCompanion Function({
  required String id,
  Value<int> version,
  Value<bool> isDeleted,
  Value<int?> deletedAtMs,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int> syncStatus,
  Value<int> localRev,
  Value<int> missingParentAttempts,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> updatedBy,
  Value<String?> updatedByName,
  Value<String?> lastDeviceId,
  required String bookId,
  required String name,
  required String accountType,
  Value<String> currency,
  Value<int> initialBalance,
  Value<int?> creditLimit,
  Value<int?> repaymentDay,
  Value<bool> includeInNet,
  Value<int> sortOrder,
  Value<int> rowid,
});
typedef $$AccountsTableUpdateCompanionBuilder = AccountsCompanion Function({
  Value<String> id,
  Value<int> version,
  Value<bool> isDeleted,
  Value<int?> deletedAtMs,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int> syncStatus,
  Value<int> localRev,
  Value<int> missingParentAttempts,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> updatedBy,
  Value<String?> updatedByName,
  Value<String?> lastDeviceId,
  Value<String> bookId,
  Value<String> name,
  Value<String> accountType,
  Value<String> currency,
  Value<int> initialBalance,
  Value<int?> creditLimit,
  Value<int?> repaymentDay,
  Value<bool> includeInNet,
  Value<int> sortOrder,
  Value<int> rowid,
});

final class $$AccountsTableReferences
    extends BaseReferences<_$AppDatabase, $AccountsTable, Account> {
  $$AccountsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) =>
      db.books.createAlias('accounts__book_id__books__id');

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<String>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<
    $LocalAccountBalancesTable,
    List<LocalAccountBalance>
  >
  _localAccountBalancesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.localAccountBalances,
        aliasName: 'accounts__id__local_account_balances__account_id',
      );

  $$LocalAccountBalancesTableProcessedTableManager
  get localAccountBalancesRefs {
    final manager = $$LocalAccountBalancesTableTableManager(
      $_db,
      $_db.localAccountBalances,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _localAccountBalancesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransactionsTable, List<LedgerTransaction>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'accounts__id__transactions__account_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.accountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransactionsTable, List<LedgerTransaction>>
  _toAccountTransactionsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.transactions,
        aliasName: 'accounts__id__transactions__to_account_id',
      );

  $$TransactionsTableProcessedTableManager get toAccountTransactions {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.toAccountId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _toAccountTransactionsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$AccountsTableFilterComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get initialBalance => $composableBuilder(
    column: $table.initialBalance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get creditLimit => $composableBuilder(
    column: $table.creditLimit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get repaymentDay => $composableBuilder(
    column: $table.repaymentDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get includeInNet => $composableBuilder(
    column: $table.includeInNet,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> localAccountBalancesRefs(
    Expression<bool> Function($$LocalAccountBalancesTableFilterComposer f) f,
  ) {
    final $$LocalAccountBalancesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.localAccountBalances,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LocalAccountBalancesTableFilterComposer(
            $db: $db,
            $table: $db.localAccountBalances,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> toAccountTransactions(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.toAccountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get initialBalance => $composableBuilder(
    column: $table.initialBalance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get creditLimit => $composableBuilder(
    column: $table.creditLimit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get repaymentDay => $composableBuilder(
    column: $table.repaymentDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get includeInNet => $composableBuilder(
    column: $table.includeInNet,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AccountsTable> {
  $$AccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localRev =>
      $composableBuilder(column: $table.localRev, builder: (column) => column);

  GeneratedColumn<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get accountType => $composableBuilder(
    column: $table.accountType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<int> get initialBalance => $composableBuilder(
    column: $table.initialBalance,
    builder: (column) => column,
  );

  GeneratedColumn<int> get creditLimit => $composableBuilder(
    column: $table.creditLimit,
    builder: (column) => column,
  );

  GeneratedColumn<int> get repaymentDay => $composableBuilder(
    column: $table.repaymentDay,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get includeInNet => $composableBuilder(
    column: $table.includeInNet,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> localAccountBalancesRefs<T extends Object>(
    Expression<T> Function($$LocalAccountBalancesTableAnnotationComposer a) f,
  ) {
    final $$LocalAccountBalancesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.localAccountBalances,
          getReferencedColumn: (t) => t.accountId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$LocalAccountBalancesTableAnnotationComposer(
                $db: $db,
                $table: $db.localAccountBalances,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.accountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> toAccountTransactions<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.toAccountId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$AccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AccountsTable,
          Account,
          $$AccountsTableFilterComposer,
          $$AccountsTableOrderingComposer,
          $$AccountsTableAnnotationComposer,
          $$AccountsTableCreateCompanionBuilder,
          $$AccountsTableUpdateCompanionBuilder,
          (Account, $$AccountsTableReferences),
          Account,
          PrefetchHooks Function({
            bool bookId,
            bool localAccountBalancesRefs,
            bool transactionsRefs,
            bool toAccountTransactions,
          })
        > {
  $$AccountsTableTableManager(_$AppDatabase db, $AccountsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                Value<String> bookId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> accountType = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<int> initialBalance = const Value.absent(),
                Value<int?> creditLimit = const Value.absent(),
                Value<int?> repaymentDay = const Value.absent(),
                Value<bool> includeInNet = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                bookId: bookId,
                name: name,
                accountType: accountType,
                currency: currency,
                initialBalance: initialBalance,
                creditLimit: creditLimit,
                repaymentDay: repaymentDay,
                includeInNet: includeInNet,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                required String bookId,
                required String name,
                required String accountType,
                Value<String> currency = const Value.absent(),
                Value<int> initialBalance = const Value.absent(),
                Value<int?> creditLimit = const Value.absent(),
                Value<int?> repaymentDay = const Value.absent(),
                Value<bool> includeInNet = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountsCompanion.insert(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                bookId: bookId,
                name: name,
                accountType: accountType,
                currency: currency,
                initialBalance: initialBalance,
                creditLimit: creditLimit,
                repaymentDay: repaymentDay,
                includeInNet: includeInNet,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountsTable, Account>(table),
                  $$AccountsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                bookId = false,
                localAccountBalancesRefs = false,
                transactionsRefs = false,
                toAccountTransactions = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (localAccountBalancesRefs) db.localAccountBalances,
                    if (transactionsRefs) db.transactions,
                    if (toAccountTransactions) db.transactions,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (bookId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.bookId,
                            referencedTable: $$AccountsTableReferences
                                ._bookIdTable(db),
                            referencedColumn: $$AccountsTableReferences
                                ._bookIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (localAccountBalancesRefs)
                        await $_getPrefetchedDataByColumns<
                          Account,
                          $AccountsTable,
                          LocalAccountBalance,
                          $LocalAccountBalancesTable
                        >(
                          currentTable: table,
                          referencedTable: $$AccountsTableReferences
                              ._localAccountBalancesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).localAccountBalancesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                      if (transactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Account,
                          $AccountsTable,
                          LedgerTransaction,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$AccountsTableReferences
                              ._transactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'account_id',
                          typedResults: items,
                        ),
                      if (toAccountTransactions)
                        await $_getPrefetchedDataByColumns<
                          Account,
                          $AccountsTable,
                          LedgerTransaction,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$AccountsTableReferences
                              ._toAccountTransactionsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$AccountsTableReferences(
                                db,
                                table,
                                p0,
                              ).toAccountTransactions,
                          currentColumn: 'id',
                          referencedColumn: 'to_account_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$AccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AccountsTable,
      Account,
      $$AccountsTableFilterComposer,
      $$AccountsTableOrderingComposer,
      $$AccountsTableAnnotationComposer,
      $$AccountsTableCreateCompanionBuilder,
      $$AccountsTableUpdateCompanionBuilder,
      (Account, $$AccountsTableReferences),
      Account,
      PrefetchHooks Function({
        bool bookId,
        bool localAccountBalancesRefs,
        bool transactionsRefs,
        bool toAccountTransactions,
      })
    >;
typedef $$LocalAccountBalancesTableCreateCompanionBuilder =
    LocalAccountBalancesCompanion Function({
      required String accountId,
      Value<int> computedBalance,
      required int recalculatedAtMs,
      Value<int> rowid,
    });
typedef $$LocalAccountBalancesTableUpdateCompanionBuilder =
    LocalAccountBalancesCompanion Function({
      Value<String> accountId,
      Value<int> computedBalance,
      Value<int> recalculatedAtMs,
      Value<int> rowid,
    });

final class $$LocalAccountBalancesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $LocalAccountBalancesTable,
          LocalAccountBalance
        > {
  $$LocalAccountBalancesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $AccountsTable _accountIdTable(_$AppDatabase db) => db.accounts
      .createAlias('local_account_balances__account_id__accounts__id');

  $$AccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LocalAccountBalancesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalAccountBalancesTable> {
  $$LocalAccountBalancesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get computedBalance => $composableBuilder(
    column: $table.computedBalance,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get recalculatedAtMs => $composableBuilder(
    column: $table.recalculatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$AccountsTableFilterComposer get accountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalAccountBalancesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalAccountBalancesTable> {
  $$LocalAccountBalancesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get computedBalance => $composableBuilder(
    column: $table.computedBalance,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get recalculatedAtMs => $composableBuilder(
    column: $table.recalculatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$AccountsTableOrderingComposer get accountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalAccountBalancesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalAccountBalancesTable> {
  $$LocalAccountBalancesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get computedBalance => $composableBuilder(
    column: $table.computedBalance,
    builder: (column) => column,
  );

  GeneratedColumn<int> get recalculatedAtMs => $composableBuilder(
    column: $table.recalculatedAtMs,
    builder: (column) => column,
  );

  $$AccountsTableAnnotationComposer get accountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LocalAccountBalancesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalAccountBalancesTable,
          LocalAccountBalance,
          $$LocalAccountBalancesTableFilterComposer,
          $$LocalAccountBalancesTableOrderingComposer,
          $$LocalAccountBalancesTableAnnotationComposer,
          $$LocalAccountBalancesTableCreateCompanionBuilder,
          $$LocalAccountBalancesTableUpdateCompanionBuilder,
          (LocalAccountBalance, $$LocalAccountBalancesTableReferences),
          LocalAccountBalance,
          PrefetchHooks Function({bool accountId})
        > {
  $$LocalAccountBalancesTableTableManager(
    _$AppDatabase db,
    $LocalAccountBalancesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalAccountBalancesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalAccountBalancesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalAccountBalancesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> accountId = const Value.absent(),
                Value<int> computedBalance = const Value.absent(),
                Value<int> recalculatedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalAccountBalancesCompanion(
                accountId: accountId,
                computedBalance: computedBalance,
                recalculatedAtMs: recalculatedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String accountId,
                Value<int> computedBalance = const Value.absent(),
                required int recalculatedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => LocalAccountBalancesCompanion.insert(
                accountId: accountId,
                computedBalance: computedBalance,
                recalculatedAtMs: recalculatedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalAccountBalancesTable, LocalAccountBalance>(
                    table,
                  ),
                  $$LocalAccountBalancesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({accountId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (accountId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.accountId,
                        referencedTable: $$LocalAccountBalancesTableReferences
                            ._accountIdTable(db),
                        referencedColumn: $$LocalAccountBalancesTableReferences
                            ._accountIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LocalAccountBalancesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalAccountBalancesTable,
      LocalAccountBalance,
      $$LocalAccountBalancesTableFilterComposer,
      $$LocalAccountBalancesTableOrderingComposer,
      $$LocalAccountBalancesTableAnnotationComposer,
      $$LocalAccountBalancesTableCreateCompanionBuilder,
      $$LocalAccountBalancesTableUpdateCompanionBuilder,
      (LocalAccountBalance, $$LocalAccountBalancesTableReferences),
      LocalAccountBalance,
      PrefetchHooks Function({bool accountId})
    >;
typedef $$CategoriesTableCreateCompanionBuilder = CategoriesCompanion Function({
  required String id,
  Value<int> version,
  Value<bool> isDeleted,
  Value<int?> deletedAtMs,
  required int createdAtMs,
  required int updatedAtMs,
  Value<int> syncStatus,
  Value<int> localRev,
  Value<int> missingParentAttempts,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> updatedBy,
  Value<String?> updatedByName,
  Value<String?> lastDeviceId,
  required String bookId,
  Value<String?> parentId,
  required String name,
  required int txType,
  required String icon,
  Value<String?> colorHex,
  Value<int> sortOrder,
  Value<int> rowid,
});
typedef $$CategoriesTableUpdateCompanionBuilder = CategoriesCompanion Function({
  Value<String> id,
  Value<int> version,
  Value<bool> isDeleted,
  Value<int?> deletedAtMs,
  Value<int> createdAtMs,
  Value<int> updatedAtMs,
  Value<int> syncStatus,
  Value<int> localRev,
  Value<int> missingParentAttempts,
  Value<String?> createdBy,
  Value<String?> createdByName,
  Value<String?> updatedBy,
  Value<String?> updatedByName,
  Value<String?> lastDeviceId,
  Value<String> bookId,
  Value<String?> parentId,
  Value<String> name,
  Value<int> txType,
  Value<String> icon,
  Value<String?> colorHex,
  Value<int> sortOrder,
  Value<int> rowid,
});

final class $$CategoriesTableReferences
    extends BaseReferences<_$AppDatabase, $CategoriesTable, Category> {
  $$CategoriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) =>
      db.books.createAlias('categories__book_id__books__id');

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<String>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoriesTable _parentIdTable(_$AppDatabase db) =>
      db.categories.createAlias('categories__parent_id__categories__id');

  $$CategoriesTableProcessedTableManager? get parentId {
    final $_column = $_itemColumn<String>('parent_id');
    if ($_column == null) return null;
    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_parentIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$TransactionsTable, List<LedgerTransaction>>
  _transactionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.transactions,
    aliasName: 'categories__id__transactions__category_id',
  );

  $$TransactionsTableProcessedTableManager get transactionsRefs {
    final manager = $$TransactionsTableTableManager(
      $_db,
      $_db.transactions,
    ).filter((f) => f.categoryId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transactionsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get txType => $composableBuilder(
    column: $table.txType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableFilterComposer get parentId {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> transactionsRefs(
    Expression<bool> Function($$TransactionsTableFilterComposer f) f,
  ) {
    final $$TransactionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableFilterComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get txType => $composableBuilder(
    column: $table.txType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get icon => $composableBuilder(
    column: $table.icon,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get colorHex => $composableBuilder(
    column: $table.colorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableOrderingComposer get parentId {
    final $$CategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CategoriesTable> {
  $$CategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localRev =>
      $composableBuilder(column: $table.localRev, builder: (column) => column);

  GeneratedColumn<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get txType =>
      $composableBuilder(column: $table.txType, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get colorHex =>
      $composableBuilder(column: $table.colorHex, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableAnnotationComposer get parentId {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.parentId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> transactionsRefs<T extends Object>(
    Expression<T> Function($$TransactionsTableAnnotationComposer a) f,
  ) {
    final $$TransactionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transactions,
      getReferencedColumn: (t) => t.categoryId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransactionsTableAnnotationComposer(
            $db: $db,
            $table: $db.transactions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CategoriesTable,
          Category,
          $$CategoriesTableFilterComposer,
          $$CategoriesTableOrderingComposer,
          $$CategoriesTableAnnotationComposer,
          $$CategoriesTableCreateCompanionBuilder,
          $$CategoriesTableUpdateCompanionBuilder,
          (Category, $$CategoriesTableReferences),
          Category,
          PrefetchHooks Function({
            bool bookId,
            bool parentId,
            bool transactionsRefs,
          })
        > {
  $$CategoriesTableTableManager(_$AppDatabase db, $CategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                Value<String> bookId = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> txType = const Value.absent(),
                Value<String> icon = const Value.absent(),
                Value<String?> colorHex = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                bookId: bookId,
                parentId: parentId,
                name: name,
                txType: txType,
                icon: icon,
                colorHex: colorHex,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                required String bookId,
                Value<String?> parentId = const Value.absent(),
                required String name,
                required int txType,
                required String icon,
                Value<String?> colorHex = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategoriesCompanion.insert(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                bookId: bookId,
                parentId: parentId,
                name: name,
                txType: txType,
                icon: icon,
                colorHex: colorHex,
                sortOrder: sortOrder,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategoriesTable, Category>(table),
                  $$CategoriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({bookId = false, parentId = false, transactionsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (transactionsRefs) db.transactions,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (bookId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.bookId,
                            referencedTable: $$CategoriesTableReferences
                                ._bookIdTable(db),
                            referencedColumn: $$CategoriesTableReferences
                                ._bookIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (parentId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.parentId,
                            referencedTable: $$CategoriesTableReferences
                                ._parentIdTable(db),
                            referencedColumn: $$CategoriesTableReferences
                                ._parentIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (transactionsRefs)
                        await $_getPrefetchedDataByColumns<
                          Category,
                          $CategoriesTable,
                          LedgerTransaction,
                          $TransactionsTable
                        >(
                          currentTable: table,
                          referencedTable: $$CategoriesTableReferences
                              ._transactionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategoriesTableReferences(
                                db,
                                table,
                                p0,
                              ).transactionsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'category_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CategoriesTable,
      Category,
      $$CategoriesTableFilterComposer,
      $$CategoriesTableOrderingComposer,
      $$CategoriesTableAnnotationComposer,
      $$CategoriesTableCreateCompanionBuilder,
      $$CategoriesTableUpdateCompanionBuilder,
      (Category, $$CategoriesTableReferences),
      Category,
      PrefetchHooks Function({
        bool bookId,
        bool parentId,
        bool transactionsRefs,
      })
    >;
typedef $$TransactionsTableCreateCompanionBuilder =
    TransactionsCompanion Function({
      required String id,
      Value<int> version,
      Value<bool> isDeleted,
      Value<int?> deletedAtMs,
      required int createdAtMs,
      required int updatedAtMs,
      Value<int> syncStatus,
      Value<int> localRev,
      Value<int> missingParentAttempts,
      Value<String?> createdBy,
      Value<String?> createdByName,
      Value<String?> updatedBy,
      Value<String?> updatedByName,
      Value<String?> lastDeviceId,
      required String bookId,
      required String accountId,
      Value<String?> toAccountId,
      Value<String?> categoryId,
      required int txType,
      required int amount,
      Value<int?> toAmount,
      required int occurredAtMs,
      Value<int?> tzOffsetMin,
      Value<String?> note,
      Value<String> metadataJson,
      Value<int> rowid,
    });
typedef $$TransactionsTableUpdateCompanionBuilder =
    TransactionsCompanion Function({
      Value<String> id,
      Value<int> version,
      Value<bool> isDeleted,
      Value<int?> deletedAtMs,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
      Value<int> syncStatus,
      Value<int> localRev,
      Value<int> missingParentAttempts,
      Value<String?> createdBy,
      Value<String?> createdByName,
      Value<String?> updatedBy,
      Value<String?> updatedByName,
      Value<String?> lastDeviceId,
      Value<String> bookId,
      Value<String> accountId,
      Value<String?> toAccountId,
      Value<String?> categoryId,
      Value<int> txType,
      Value<int> amount,
      Value<int?> toAmount,
      Value<int> occurredAtMs,
      Value<int?> tzOffsetMin,
      Value<String?> note,
      Value<String> metadataJson,
      Value<int> rowid,
    });

final class $$TransactionsTableReferences
    extends
        BaseReferences<_$AppDatabase, $TransactionsTable, LedgerTransaction> {
  $$TransactionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) =>
      db.books.createAlias('transactions__book_id__books__id');

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<String>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountsTable _accountIdTable(_$AppDatabase db) =>
      db.accounts.createAlias('transactions__account_id__accounts__id');

  $$AccountsTableProcessedTableManager get accountId {
    final $_column = $_itemColumn<String>('account_id')!;

    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_accountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $AccountsTable _toAccountIdTable(_$AppDatabase db) =>
      db.accounts.createAlias('transactions__to_account_id__accounts__id');

  $$AccountsTableProcessedTableManager? get toAccountId {
    final $_column = $_itemColumn<String>('to_account_id');
    if ($_column == null) return null;
    final manager = $$AccountsTableTableManager(
      $_db,
      $_db.accounts,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_toAccountIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategoriesTable _categoryIdTable(_$AppDatabase db) =>
      db.categories.createAlias('transactions__category_id__categories__id');

  $$CategoriesTableProcessedTableManager? get categoryId {
    final $_column = $_itemColumn<String>('category_id');
    if ($_column == null) return null;
    final manager = $$CategoriesTableTableManager(
      $_db,
      $_db.categories,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TransactionsTableFilterComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get txType => $composableBuilder(
    column: $table.txType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toAmount => $composableBuilder(
    column: $table.toAmount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get occurredAtMs => $composableBuilder(
    column: $table.occurredAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tzOffsetMin => $composableBuilder(
    column: $table.tzOffsetMin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableFilterComposer get accountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableFilterComposer get toAccountId {
    final $$AccountsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.toAccountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableFilterComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableFilterComposer get categoryId {
    final $$CategoriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableFilterComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableOrderingComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get version => $composableBuilder(
    column: $table.version,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDeleted => $composableBuilder(
    column: $table.isDeleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get localRev => $composableBuilder(
    column: $table.localRev,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdBy => $composableBuilder(
    column: $table.createdBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedBy => $composableBuilder(
    column: $table.updatedBy,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get txType => $composableBuilder(
    column: $table.txType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toAmount => $composableBuilder(
    column: $table.toAmount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get occurredAtMs => $composableBuilder(
    column: $table.occurredAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tzOffsetMin => $composableBuilder(
    column: $table.tzOffsetMin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableOrderingComposer get accountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableOrderingComposer get toAccountId {
    final $$AccountsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.toAccountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableOrderingComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableOrderingComposer get categoryId {
    final $$CategoriesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableOrderingComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TransactionsTable> {
  $$TransactionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<bool> get isDeleted =>
      $composableBuilder(column: $table.isDeleted, builder: (column) => column);

  GeneratedColumn<int> get deletedAtMs => $composableBuilder(
    column: $table.deletedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get syncStatus => $composableBuilder(
    column: $table.syncStatus,
    builder: (column) => column,
  );

  GeneratedColumn<int> get localRev =>
      $composableBuilder(column: $table.localRev, builder: (column) => column);

  GeneratedColumn<int> get missingParentAttempts => $composableBuilder(
    column: $table.missingParentAttempts,
    builder: (column) => column,
  );

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<String> get createdByName => $composableBuilder(
    column: $table.createdByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get updatedBy =>
      $composableBuilder(column: $table.updatedBy, builder: (column) => column);

  GeneratedColumn<String> get updatedByName => $composableBuilder(
    column: $table.updatedByName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastDeviceId => $composableBuilder(
    column: $table.lastDeviceId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get txType =>
      $composableBuilder(column: $table.txType, builder: (column) => column);

  GeneratedColumn<int> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  GeneratedColumn<int> get toAmount =>
      $composableBuilder(column: $table.toAmount, builder: (column) => column);

  GeneratedColumn<int> get occurredAtMs => $composableBuilder(
    column: $table.occurredAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get tzOffsetMin => $composableBuilder(
    column: $table.tzOffsetMin,
    builder: (column) => column,
  );

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get metadataJson => $composableBuilder(
    column: $table.metadataJson,
    builder: (column) => column,
  );

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableAnnotationComposer get accountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.accountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$AccountsTableAnnotationComposer get toAccountId {
    final $$AccountsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.toAccountId,
      referencedTable: $db.accounts,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AccountsTableAnnotationComposer(
            $db: $db,
            $table: $db.accounts,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategoriesTableAnnotationComposer get categoryId {
    final $$CategoriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoryId,
      referencedTable: $db.categories,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategoriesTableAnnotationComposer(
            $db: $db,
            $table: $db.categories,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransactionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TransactionsTable,
          LedgerTransaction,
          $$TransactionsTableFilterComposer,
          $$TransactionsTableOrderingComposer,
          $$TransactionsTableAnnotationComposer,
          $$TransactionsTableCreateCompanionBuilder,
          $$TransactionsTableUpdateCompanionBuilder,
          (LedgerTransaction, $$TransactionsTableReferences),
          LedgerTransaction,
          PrefetchHooks Function({
            bool bookId,
            bool accountId,
            bool toAccountId,
            bool categoryId,
          })
        > {
  $$TransactionsTableTableManager(_$AppDatabase db, $TransactionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransactionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransactionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransactionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                Value<String> bookId = const Value.absent(),
                Value<String> accountId = const Value.absent(),
                Value<String?> toAccountId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                Value<int> txType = const Value.absent(),
                Value<int> amount = const Value.absent(),
                Value<int?> toAmount = const Value.absent(),
                Value<int> occurredAtMs = const Value.absent(),
                Value<int?> tzOffsetMin = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                bookId: bookId,
                accountId: accountId,
                toAccountId: toAccountId,
                categoryId: categoryId,
                txType: txType,
                amount: amount,
                toAmount: toAmount,
                occurredAtMs: occurredAtMs,
                tzOffsetMin: tzOffsetMin,
                note: note,
                metadataJson: metadataJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<int> version = const Value.absent(),
                Value<bool> isDeleted = const Value.absent(),
                Value<int?> deletedAtMs = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
                Value<int> syncStatus = const Value.absent(),
                Value<int> localRev = const Value.absent(),
                Value<int> missingParentAttempts = const Value.absent(),
                Value<String?> createdBy = const Value.absent(),
                Value<String?> createdByName = const Value.absent(),
                Value<String?> updatedBy = const Value.absent(),
                Value<String?> updatedByName = const Value.absent(),
                Value<String?> lastDeviceId = const Value.absent(),
                required String bookId,
                required String accountId,
                Value<String?> toAccountId = const Value.absent(),
                Value<String?> categoryId = const Value.absent(),
                required int txType,
                required int amount,
                Value<int?> toAmount = const Value.absent(),
                required int occurredAtMs,
                Value<int?> tzOffsetMin = const Value.absent(),
                Value<String?> note = const Value.absent(),
                Value<String> metadataJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransactionsCompanion.insert(
                id: id,
                version: version,
                isDeleted: isDeleted,
                deletedAtMs: deletedAtMs,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
                syncStatus: syncStatus,
                localRev: localRev,
                missingParentAttempts: missingParentAttempts,
                createdBy: createdBy,
                createdByName: createdByName,
                updatedBy: updatedBy,
                updatedByName: updatedByName,
                lastDeviceId: lastDeviceId,
                bookId: bookId,
                accountId: accountId,
                toAccountId: toAccountId,
                categoryId: categoryId,
                txType: txType,
                amount: amount,
                toAmount: toAmount,
                occurredAtMs: occurredAtMs,
                tzOffsetMin: tzOffsetMin,
                note: note,
                metadataJson: metadataJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransactionsTable, LedgerTransaction>(table),
                  $$TransactionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                bookId = false,
                accountId = false,
                toAccountId = false,
                categoryId = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (bookId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.bookId,
                            referencedTable: $$TransactionsTableReferences
                                ._bookIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._bookIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (accountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.accountId,
                            referencedTable: $$TransactionsTableReferences
                                ._accountIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._accountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (toAccountId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.toAccountId,
                            referencedTable: $$TransactionsTableReferences
                                ._toAccountIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._toAccountIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (categoryId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoryId,
                            referencedTable: $$TransactionsTableReferences
                                ._categoryIdTable(db),
                            referencedColumn: $$TransactionsTableReferences
                                ._categoryIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$TransactionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TransactionsTable,
      LedgerTransaction,
      $$TransactionsTableFilterComposer,
      $$TransactionsTableOrderingComposer,
      $$TransactionsTableAnnotationComposer,
      $$TransactionsTableCreateCompanionBuilder,
      $$TransactionsTableUpdateCompanionBuilder,
      (LedgerTransaction, $$TransactionsTableReferences),
      LedgerTransaction,
      PrefetchHooks Function({
        bool bookId,
        bool accountId,
        bool toAccountId,
        bool categoryId,
      })
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$SyncStatesTableTableManager get syncStates =>
      $$SyncStatesTableTableManager(_db, _db.syncStates);
  $$SyncOutboxTableTableManager get syncOutbox =>
      $$SyncOutboxTableTableManager(_db, _db.syncOutbox);
  $$SyncInboxTableTableManager get syncInbox =>
      $$SyncInboxTableTableManager(_db, _db.syncInbox);
  $$SyncConflictsTableTableManager get syncConflicts =>
      $$SyncConflictsTableTableManager(_db, _db.syncConflicts);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db, _db.books);
  $$AccountsTableTableManager get accounts =>
      $$AccountsTableTableManager(_db, _db.accounts);
  $$LocalAccountBalancesTableTableManager get localAccountBalances =>
      $$LocalAccountBalancesTableTableManager(_db, _db.localAccountBalances);
  $$CategoriesTableTableManager get categories =>
      $$CategoriesTableTableManager(_db, _db.categories);
  $$TransactionsTableTableManager get transactions =>
      $$TransactionsTableTableManager(_db, _db.transactions);
}
