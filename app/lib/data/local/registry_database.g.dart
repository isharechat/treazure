// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'registry_database.dart';

// ignore_for_file: type=lint
class $BookRegistryTable extends BookRegistry
    with TableInfo<$BookRegistryTable, BookEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookRegistryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<String> bookId = GeneratedColumn<String>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _displayNameMeta = const VerificationMeta(
    'displayName',
  );
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
    'display_name',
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
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
    'role',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readOnlyMeta = const VerificationMeta(
    'readOnly',
  );
  @override
  late final GeneratedColumn<bool> readOnly = GeneratedColumn<bool>(
    'read_only',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("read_only" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _memberCountMeta = const VerificationMeta(
    'memberCount',
  );
  @override
  late final GeneratedColumn<int> memberCount = GeneratedColumn<int>(
    'member_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(1),
  );
  static const VerificationMeta _removedAtMsMeta = const VerificationMeta(
    'removedAtMs',
  );
  @override
  late final GeneratedColumn<int> removedAtMs = GeneratedColumn<int>(
    'removed_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _removedByNameMeta = const VerificationMeta(
    'removedByName',
  );
  @override
  late final GeneratedColumn<String> removedByName = GeneratedColumn<String>(
    'removed_by_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _membershipUpdatedAtMsMeta =
      const VerificationMeta('membershipUpdatedAtMs');
  @override
  late final GeneratedColumn<int> membershipUpdatedAtMs = GeneratedColumn<int>(
    'membership_updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isDefaultMeta = const VerificationMeta(
    'isDefault',
  );
  @override
  late final GeneratedColumn<bool> isDefault = GeneratedColumn<bool>(
    'is_default',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_default" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _openConflictCountMeta = const VerificationMeta(
    'openConflictCount',
  );
  @override
  late final GeneratedColumn<int> openConflictCount = GeneratedColumn<int>(
    'open_conflict_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    bookId,
    fileName,
    displayName,
    currency,
    role,
    membershipStatus,
    readOnly,
    memberCount,
    removedAtMs,
    removedByName,
    membershipUpdatedAtMs,
    isDefault,
    sortOrder,
    openConflictCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_registry';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookEntry> instance, {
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
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(
        _currencyMeta,
        currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta),
      );
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('membership_status')) {
      context.handle(
        _membershipStatusMeta,
        membershipStatus.isAcceptableOrUnknown(
          data['membership_status']!,
          _membershipStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_membershipStatusMeta);
    }
    if (data.containsKey('read_only')) {
      context.handle(
        _readOnlyMeta,
        readOnly.isAcceptableOrUnknown(data['read_only']!, _readOnlyMeta),
      );
    }
    if (data.containsKey('member_count')) {
      context.handle(
        _memberCountMeta,
        memberCount.isAcceptableOrUnknown(
          data['member_count']!,
          _memberCountMeta,
        ),
      );
    }
    if (data.containsKey('removed_at_ms')) {
      context.handle(
        _removedAtMsMeta,
        removedAtMs.isAcceptableOrUnknown(
          data['removed_at_ms']!,
          _removedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('removed_by_name')) {
      context.handle(
        _removedByNameMeta,
        removedByName.isAcceptableOrUnknown(
          data['removed_by_name']!,
          _removedByNameMeta,
        ),
      );
    }
    if (data.containsKey('membership_updated_at_ms')) {
      context.handle(
        _membershipUpdatedAtMsMeta,
        membershipUpdatedAtMs.isAcceptableOrUnknown(
          data['membership_updated_at_ms']!,
          _membershipUpdatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_membershipUpdatedAtMsMeta);
    }
    if (data.containsKey('is_default')) {
      context.handle(
        _isDefaultMeta,
        isDefault.isAcceptableOrUnknown(data['is_default']!, _isDefaultMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('open_conflict_count')) {
      context.handle(
        _openConflictCountMeta,
        openConflictCount.isAcceptableOrUnknown(
          data['open_conflict_count']!,
          _openConflictCountMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookId};
  @override
  BookEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookEntry(
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}book_id'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      )!,
      currency: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}currency'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      membershipStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}membership_status'],
      )!,
      readOnly: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}read_only'],
      )!,
      memberCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}member_count'],
      )!,
      removedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}removed_at_ms'],
      ),
      removedByName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}removed_by_name'],
      ),
      membershipUpdatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}membership_updated_at_ms'],
      )!,
      isDefault: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_default'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      openConflictCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}open_conflict_count'],
      )!,
    );
  }

  @override
  $BookRegistryTable createAlias(String alias) {
    return $BookRegistryTable(attachedDatabase, alias);
  }
}

class BookEntry extends DataClass implements Insertable<BookEntry> {
  final String bookId;

  /// 对应 sqlite 文件名。
  final String fileName;

  /// 账本名快照，仅列表展示。
  final String displayName;
  final String currency;

  /// OWNER / EDITOR。
  final String role;

  /// INVITED / ACTIVE / LEFT / REMOVED。
  final String membershipStatus;
  final bool readOnly;
  final int memberCount;
  final int? removedAtMs;
  final String? removedByName;
  final int membershipUpdatedAtMs;

  /// 纯本地偏好：默认账本不上传（服务端已移除 `books.is_default`）。
  final bool isDefault;
  final int sortOrder;

  /// 列表角标缓存（OPEN 冲突数），可随时从账本库重算。
  final int openConflictCount;
  const BookEntry({
    required this.bookId,
    required this.fileName,
    required this.displayName,
    required this.currency,
    required this.role,
    required this.membershipStatus,
    required this.readOnly,
    required this.memberCount,
    this.removedAtMs,
    this.removedByName,
    required this.membershipUpdatedAtMs,
    required this.isDefault,
    required this.sortOrder,
    required this.openConflictCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_id'] = Variable<String>(bookId);
    map['file_name'] = Variable<String>(fileName);
    map['display_name'] = Variable<String>(displayName);
    map['currency'] = Variable<String>(currency);
    map['role'] = Variable<String>(role);
    map['membership_status'] = Variable<String>(membershipStatus);
    map['read_only'] = Variable<bool>(readOnly);
    map['member_count'] = Variable<int>(memberCount);
    if (!nullToAbsent || removedAtMs != null) {
      map['removed_at_ms'] = Variable<int>(removedAtMs);
    }
    if (!nullToAbsent || removedByName != null) {
      map['removed_by_name'] = Variable<String>(removedByName);
    }
    map['membership_updated_at_ms'] = Variable<int>(membershipUpdatedAtMs);
    map['is_default'] = Variable<bool>(isDefault);
    map['sort_order'] = Variable<int>(sortOrder);
    map['open_conflict_count'] = Variable<int>(openConflictCount);
    return map;
  }

  BookRegistryCompanion toCompanion(bool nullToAbsent) {
    return BookRegistryCompanion(
      bookId: Value(bookId),
      fileName: Value(fileName),
      displayName: Value(displayName),
      currency: Value(currency),
      role: Value(role),
      membershipStatus: Value(membershipStatus),
      readOnly: Value(readOnly),
      memberCount: Value(memberCount),
      removedAtMs: removedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(removedAtMs),
      removedByName: removedByName == null && nullToAbsent
          ? const Value.absent()
          : Value(removedByName),
      membershipUpdatedAtMs: Value(membershipUpdatedAtMs),
      isDefault: Value(isDefault),
      sortOrder: Value(sortOrder),
      openConflictCount: Value(openConflictCount),
    );
  }

  factory BookEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookEntry(
      bookId: serializer.fromJson<String>(json['bookId']),
      fileName: serializer.fromJson<String>(json['fileName']),
      displayName: serializer.fromJson<String>(json['displayName']),
      currency: serializer.fromJson<String>(json['currency']),
      role: serializer.fromJson<String>(json['role']),
      membershipStatus: serializer.fromJson<String>(json['membershipStatus']),
      readOnly: serializer.fromJson<bool>(json['readOnly']),
      memberCount: serializer.fromJson<int>(json['memberCount']),
      removedAtMs: serializer.fromJson<int?>(json['removedAtMs']),
      removedByName: serializer.fromJson<String?>(json['removedByName']),
      membershipUpdatedAtMs: serializer.fromJson<int>(
        json['membershipUpdatedAtMs'],
      ),
      isDefault: serializer.fromJson<bool>(json['isDefault']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      openConflictCount: serializer.fromJson<int>(json['openConflictCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookId': serializer.toJson<String>(bookId),
      'fileName': serializer.toJson<String>(fileName),
      'displayName': serializer.toJson<String>(displayName),
      'currency': serializer.toJson<String>(currency),
      'role': serializer.toJson<String>(role),
      'membershipStatus': serializer.toJson<String>(membershipStatus),
      'readOnly': serializer.toJson<bool>(readOnly),
      'memberCount': serializer.toJson<int>(memberCount),
      'removedAtMs': serializer.toJson<int?>(removedAtMs),
      'removedByName': serializer.toJson<String?>(removedByName),
      'membershipUpdatedAtMs': serializer.toJson<int>(membershipUpdatedAtMs),
      'isDefault': serializer.toJson<bool>(isDefault),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'openConflictCount': serializer.toJson<int>(openConflictCount),
    };
  }

  BookEntry copyWith({
    String? bookId,
    String? fileName,
    String? displayName,
    String? currency,
    String? role,
    String? membershipStatus,
    bool? readOnly,
    int? memberCount,
    Value<int?> removedAtMs = const Value.absent(),
    Value<String?> removedByName = const Value.absent(),
    int? membershipUpdatedAtMs,
    bool? isDefault,
    int? sortOrder,
    int? openConflictCount,
  }) => BookEntry(
    bookId: bookId ?? this.bookId,
    fileName: fileName ?? this.fileName,
    displayName: displayName ?? this.displayName,
    currency: currency ?? this.currency,
    role: role ?? this.role,
    membershipStatus: membershipStatus ?? this.membershipStatus,
    readOnly: readOnly ?? this.readOnly,
    memberCount: memberCount ?? this.memberCount,
    removedAtMs: removedAtMs.present ? removedAtMs.value : this.removedAtMs,
    removedByName: removedByName.present
        ? removedByName.value
        : this.removedByName,
    membershipUpdatedAtMs: membershipUpdatedAtMs ?? this.membershipUpdatedAtMs,
    isDefault: isDefault ?? this.isDefault,
    sortOrder: sortOrder ?? this.sortOrder,
    openConflictCount: openConflictCount ?? this.openConflictCount,
  );
  BookEntry copyWithCompanion(BookRegistryCompanion data) {
    return BookEntry(
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      currency: data.currency.present ? data.currency.value : this.currency,
      role: data.role.present ? data.role.value : this.role,
      membershipStatus: data.membershipStatus.present
          ? data.membershipStatus.value
          : this.membershipStatus,
      readOnly: data.readOnly.present ? data.readOnly.value : this.readOnly,
      memberCount: data.memberCount.present
          ? data.memberCount.value
          : this.memberCount,
      removedAtMs: data.removedAtMs.present
          ? data.removedAtMs.value
          : this.removedAtMs,
      removedByName: data.removedByName.present
          ? data.removedByName.value
          : this.removedByName,
      membershipUpdatedAtMs: data.membershipUpdatedAtMs.present
          ? data.membershipUpdatedAtMs.value
          : this.membershipUpdatedAtMs,
      isDefault: data.isDefault.present ? data.isDefault.value : this.isDefault,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      openConflictCount: data.openConflictCount.present
          ? data.openConflictCount.value
          : this.openConflictCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookEntry(')
          ..write('bookId: $bookId, ')
          ..write('fileName: $fileName, ')
          ..write('displayName: $displayName, ')
          ..write('currency: $currency, ')
          ..write('role: $role, ')
          ..write('membershipStatus: $membershipStatus, ')
          ..write('readOnly: $readOnly, ')
          ..write('memberCount: $memberCount, ')
          ..write('removedAtMs: $removedAtMs, ')
          ..write('removedByName: $removedByName, ')
          ..write('membershipUpdatedAtMs: $membershipUpdatedAtMs, ')
          ..write('isDefault: $isDefault, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('openConflictCount: $openConflictCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    bookId,
    fileName,
    displayName,
    currency,
    role,
    membershipStatus,
    readOnly,
    memberCount,
    removedAtMs,
    removedByName,
    membershipUpdatedAtMs,
    isDefault,
    sortOrder,
    openConflictCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookEntry &&
          other.bookId == this.bookId &&
          other.fileName == this.fileName &&
          other.displayName == this.displayName &&
          other.currency == this.currency &&
          other.role == this.role &&
          other.membershipStatus == this.membershipStatus &&
          other.readOnly == this.readOnly &&
          other.memberCount == this.memberCount &&
          other.removedAtMs == this.removedAtMs &&
          other.removedByName == this.removedByName &&
          other.membershipUpdatedAtMs == this.membershipUpdatedAtMs &&
          other.isDefault == this.isDefault &&
          other.sortOrder == this.sortOrder &&
          other.openConflictCount == this.openConflictCount);
}

class BookRegistryCompanion extends UpdateCompanion<BookEntry> {
  final Value<String> bookId;
  final Value<String> fileName;
  final Value<String> displayName;
  final Value<String> currency;
  final Value<String> role;
  final Value<String> membershipStatus;
  final Value<bool> readOnly;
  final Value<int> memberCount;
  final Value<int?> removedAtMs;
  final Value<String?> removedByName;
  final Value<int> membershipUpdatedAtMs;
  final Value<bool> isDefault;
  final Value<int> sortOrder;
  final Value<int> openConflictCount;
  final Value<int> rowid;
  const BookRegistryCompanion({
    this.bookId = const Value.absent(),
    this.fileName = const Value.absent(),
    this.displayName = const Value.absent(),
    this.currency = const Value.absent(),
    this.role = const Value.absent(),
    this.membershipStatus = const Value.absent(),
    this.readOnly = const Value.absent(),
    this.memberCount = const Value.absent(),
    this.removedAtMs = const Value.absent(),
    this.removedByName = const Value.absent(),
    this.membershipUpdatedAtMs = const Value.absent(),
    this.isDefault = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.openConflictCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookRegistryCompanion.insert({
    required String bookId,
    required String fileName,
    required String displayName,
    this.currency = const Value.absent(),
    required String role,
    required String membershipStatus,
    this.readOnly = const Value.absent(),
    this.memberCount = const Value.absent(),
    this.removedAtMs = const Value.absent(),
    this.removedByName = const Value.absent(),
    required int membershipUpdatedAtMs,
    this.isDefault = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.openConflictCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : bookId = Value(bookId),
       fileName = Value(fileName),
       displayName = Value(displayName),
       role = Value(role),
       membershipStatus = Value(membershipStatus),
       membershipUpdatedAtMs = Value(membershipUpdatedAtMs);
  static Insertable<BookEntry> custom({
    Expression<String>? bookId,
    Expression<String>? fileName,
    Expression<String>? displayName,
    Expression<String>? currency,
    Expression<String>? role,
    Expression<String>? membershipStatus,
    Expression<bool>? readOnly,
    Expression<int>? memberCount,
    Expression<int>? removedAtMs,
    Expression<String>? removedByName,
    Expression<int>? membershipUpdatedAtMs,
    Expression<bool>? isDefault,
    Expression<int>? sortOrder,
    Expression<int>? openConflictCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookId != null) 'book_id': bookId,
      if (fileName != null) 'file_name': fileName,
      if (displayName != null) 'display_name': displayName,
      if (currency != null) 'currency': currency,
      if (role != null) 'role': role,
      if (membershipStatus != null) 'membership_status': membershipStatus,
      if (readOnly != null) 'read_only': readOnly,
      if (memberCount != null) 'member_count': memberCount,
      if (removedAtMs != null) 'removed_at_ms': removedAtMs,
      if (removedByName != null) 'removed_by_name': removedByName,
      if (membershipUpdatedAtMs != null)
        'membership_updated_at_ms': membershipUpdatedAtMs,
      if (isDefault != null) 'is_default': isDefault,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (openConflictCount != null) 'open_conflict_count': openConflictCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookRegistryCompanion copyWith({
    Value<String>? bookId,
    Value<String>? fileName,
    Value<String>? displayName,
    Value<String>? currency,
    Value<String>? role,
    Value<String>? membershipStatus,
    Value<bool>? readOnly,
    Value<int>? memberCount,
    Value<int?>? removedAtMs,
    Value<String?>? removedByName,
    Value<int>? membershipUpdatedAtMs,
    Value<bool>? isDefault,
    Value<int>? sortOrder,
    Value<int>? openConflictCount,
    Value<int>? rowid,
  }) {
    return BookRegistryCompanion(
      bookId: bookId ?? this.bookId,
      fileName: fileName ?? this.fileName,
      displayName: displayName ?? this.displayName,
      currency: currency ?? this.currency,
      role: role ?? this.role,
      membershipStatus: membershipStatus ?? this.membershipStatus,
      readOnly: readOnly ?? this.readOnly,
      memberCount: memberCount ?? this.memberCount,
      removedAtMs: removedAtMs ?? this.removedAtMs,
      removedByName: removedByName ?? this.removedByName,
      membershipUpdatedAtMs:
          membershipUpdatedAtMs ?? this.membershipUpdatedAtMs,
      isDefault: isDefault ?? this.isDefault,
      sortOrder: sortOrder ?? this.sortOrder,
      openConflictCount: openConflictCount ?? this.openConflictCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookId.present) {
      map['book_id'] = Variable<String>(bookId.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (membershipStatus.present) {
      map['membership_status'] = Variable<String>(membershipStatus.value);
    }
    if (readOnly.present) {
      map['read_only'] = Variable<bool>(readOnly.value);
    }
    if (memberCount.present) {
      map['member_count'] = Variable<int>(memberCount.value);
    }
    if (removedAtMs.present) {
      map['removed_at_ms'] = Variable<int>(removedAtMs.value);
    }
    if (removedByName.present) {
      map['removed_by_name'] = Variable<String>(removedByName.value);
    }
    if (membershipUpdatedAtMs.present) {
      map['membership_updated_at_ms'] = Variable<int>(
        membershipUpdatedAtMs.value,
      );
    }
    if (isDefault.present) {
      map['is_default'] = Variable<bool>(isDefault.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (openConflictCount.present) {
      map['open_conflict_count'] = Variable<int>(openConflictCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookRegistryCompanion(')
          ..write('bookId: $bookId, ')
          ..write('fileName: $fileName, ')
          ..write('displayName: $displayName, ')
          ..write('currency: $currency, ')
          ..write('role: $role, ')
          ..write('membershipStatus: $membershipStatus, ')
          ..write('readOnly: $readOnly, ')
          ..write('memberCount: $memberCount, ')
          ..write('removedAtMs: $removedAtMs, ')
          ..write('removedByName: $removedByName, ')
          ..write('membershipUpdatedAtMs: $membershipUpdatedAtMs, ')
          ..write('isDefault: $isDefault, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('openConflictCount: $openConflictCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AccountAuthStatesTable extends AccountAuthStates
    with TableInfo<$AccountAuthStatesTable, AccountAuthState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AccountAuthStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
    'user_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authRequiredMeta = const VerificationMeta(
    'authRequired',
  );
  @override
  late final GeneratedColumn<bool> authRequired = GeneratedColumn<bool>(
    'auth_required',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("auth_required" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pausedAtMsMeta = const VerificationMeta(
    'pausedAtMs',
  );
  @override
  late final GeneratedColumn<int> pausedAtMs = GeneratedColumn<int>(
    'paused_at_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [userId, authRequired, pausedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'account_auth_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<AccountAuthState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(
        _userIdMeta,
        userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta),
      );
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('auth_required')) {
      context.handle(
        _authRequiredMeta,
        authRequired.isAcceptableOrUnknown(
          data['auth_required']!,
          _authRequiredMeta,
        ),
      );
    }
    if (data.containsKey('paused_at_ms')) {
      context.handle(
        _pausedAtMsMeta,
        pausedAtMs.isAcceptableOrUnknown(
          data['paused_at_ms']!,
          _pausedAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  AccountAuthState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AccountAuthState(
      userId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_id'],
      )!,
      authRequired: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}auth_required'],
      )!,
      pausedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}paused_at_ms'],
      ),
    );
  }

  @override
  $AccountAuthStatesTable createAlias(String alias) {
    return $AccountAuthStatesTable(attachedDatabase, alias);
  }
}

class AccountAuthState extends DataClass
    implements Insertable<AccountAuthState> {
  final String userId;
  final bool authRequired;
  final int? pausedAtMs;
  const AccountAuthState({
    required this.userId,
    required this.authRequired,
    this.pausedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['auth_required'] = Variable<bool>(authRequired);
    if (!nullToAbsent || pausedAtMs != null) {
      map['paused_at_ms'] = Variable<int>(pausedAtMs);
    }
    return map;
  }

  AccountAuthStatesCompanion toCompanion(bool nullToAbsent) {
    return AccountAuthStatesCompanion(
      userId: Value(userId),
      authRequired: Value(authRequired),
      pausedAtMs: pausedAtMs == null && nullToAbsent
          ? const Value.absent()
          : Value(pausedAtMs),
    );
  }

  factory AccountAuthState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AccountAuthState(
      userId: serializer.fromJson<String>(json['userId']),
      authRequired: serializer.fromJson<bool>(json['authRequired']),
      pausedAtMs: serializer.fromJson<int?>(json['pausedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'authRequired': serializer.toJson<bool>(authRequired),
      'pausedAtMs': serializer.toJson<int?>(pausedAtMs),
    };
  }

  AccountAuthState copyWith({
    String? userId,
    bool? authRequired,
    Value<int?> pausedAtMs = const Value.absent(),
  }) => AccountAuthState(
    userId: userId ?? this.userId,
    authRequired: authRequired ?? this.authRequired,
    pausedAtMs: pausedAtMs.present ? pausedAtMs.value : this.pausedAtMs,
  );
  AccountAuthState copyWithCompanion(AccountAuthStatesCompanion data) {
    return AccountAuthState(
      userId: data.userId.present ? data.userId.value : this.userId,
      authRequired: data.authRequired.present
          ? data.authRequired.value
          : this.authRequired,
      pausedAtMs: data.pausedAtMs.present
          ? data.pausedAtMs.value
          : this.pausedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AccountAuthState(')
          ..write('userId: $userId, ')
          ..write('authRequired: $authRequired, ')
          ..write('pausedAtMs: $pausedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, authRequired, pausedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AccountAuthState &&
          other.userId == this.userId &&
          other.authRequired == this.authRequired &&
          other.pausedAtMs == this.pausedAtMs);
}

class AccountAuthStatesCompanion extends UpdateCompanion<AccountAuthState> {
  final Value<String> userId;
  final Value<bool> authRequired;
  final Value<int?> pausedAtMs;
  final Value<int> rowid;
  const AccountAuthStatesCompanion({
    this.userId = const Value.absent(),
    this.authRequired = const Value.absent(),
    this.pausedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AccountAuthStatesCompanion.insert({
    required String userId,
    this.authRequired = const Value.absent(),
    this.pausedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId);
  static Insertable<AccountAuthState> custom({
    Expression<String>? userId,
    Expression<bool>? authRequired,
    Expression<int>? pausedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (authRequired != null) 'auth_required': authRequired,
      if (pausedAtMs != null) 'paused_at_ms': pausedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AccountAuthStatesCompanion copyWith({
    Value<String>? userId,
    Value<bool>? authRequired,
    Value<int?>? pausedAtMs,
    Value<int>? rowid,
  }) {
    return AccountAuthStatesCompanion(
      userId: userId ?? this.userId,
      authRequired: authRequired ?? this.authRequired,
      pausedAtMs: pausedAtMs ?? this.pausedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (authRequired.present) {
      map['auth_required'] = Variable<bool>(authRequired.value);
    }
    if (pausedAtMs.present) {
      map['paused_at_ms'] = Variable<int>(pausedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AccountAuthStatesCompanion(')
          ..write('userId: $userId, ')
          ..write('authRequired: $authRequired, ')
          ..write('pausedAtMs: $pausedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$RegistryDatabase extends GeneratedDatabase {
  _$RegistryDatabase(QueryExecutor e) : super(e);
  $RegistryDatabaseManager get managers => $RegistryDatabaseManager(this);
  late final $BookRegistryTable bookRegistry = $BookRegistryTable(this);
  late final $AccountAuthStatesTable accountAuthStates =
      $AccountAuthStatesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    bookRegistry,
    accountAuthStates,
  ];
}

typedef $$BookRegistryTableCreateCompanionBuilder =
    BookRegistryCompanion Function({
      required String bookId,
      required String fileName,
      required String displayName,
      Value<String> currency,
      required String role,
      required String membershipStatus,
      Value<bool> readOnly,
      Value<int> memberCount,
      Value<int?> removedAtMs,
      Value<String?> removedByName,
      required int membershipUpdatedAtMs,
      Value<bool> isDefault,
      Value<int> sortOrder,
      Value<int> openConflictCount,
      Value<int> rowid,
    });
typedef $$BookRegistryTableUpdateCompanionBuilder =
    BookRegistryCompanion Function({
      Value<String> bookId,
      Value<String> fileName,
      Value<String> displayName,
      Value<String> currency,
      Value<String> role,
      Value<String> membershipStatus,
      Value<bool> readOnly,
      Value<int> memberCount,
      Value<int?> removedAtMs,
      Value<String?> removedByName,
      Value<int> membershipUpdatedAtMs,
      Value<bool> isDefault,
      Value<int> sortOrder,
      Value<int> openConflictCount,
      Value<int> rowid,
    });

class $$BookRegistryTableFilterComposer
    extends Composer<_$RegistryDatabase, $BookRegistryTable> {
  $$BookRegistryTableFilterComposer({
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

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currency => $composableBuilder(
    column: $table.currency,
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

  ColumnFilters<bool> get readOnly => $composableBuilder(
    column: $table.readOnly,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get memberCount => $composableBuilder(
    column: $table.memberCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get removedAtMs => $composableBuilder(
    column: $table.removedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get removedByName => $composableBuilder(
    column: $table.removedByName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get membershipUpdatedAtMs => $composableBuilder(
    column: $table.membershipUpdatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get openConflictCount => $composableBuilder(
    column: $table.openConflictCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$BookRegistryTableOrderingComposer
    extends Composer<_$RegistryDatabase, $BookRegistryTable> {
  $$BookRegistryTableOrderingComposer({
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

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currency => $composableBuilder(
    column: $table.currency,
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

  ColumnOrderings<bool> get readOnly => $composableBuilder(
    column: $table.readOnly,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get memberCount => $composableBuilder(
    column: $table.memberCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get removedAtMs => $composableBuilder(
    column: $table.removedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get removedByName => $composableBuilder(
    column: $table.removedByName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get membershipUpdatedAtMs => $composableBuilder(
    column: $table.membershipUpdatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isDefault => $composableBuilder(
    column: $table.isDefault,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get openConflictCount => $composableBuilder(
    column: $table.openConflictCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookRegistryTableAnnotationComposer
    extends Composer<_$RegistryDatabase, $BookRegistryTable> {
  $$BookRegistryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get bookId =>
      $composableBuilder(column: $table.bookId, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get membershipStatus => $composableBuilder(
    column: $table.membershipStatus,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get readOnly =>
      $composableBuilder(column: $table.readOnly, builder: (column) => column);

  GeneratedColumn<int> get memberCount => $composableBuilder(
    column: $table.memberCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get removedAtMs => $composableBuilder(
    column: $table.removedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get removedByName => $composableBuilder(
    column: $table.removedByName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get membershipUpdatedAtMs => $composableBuilder(
    column: $table.membershipUpdatedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isDefault =>
      $composableBuilder(column: $table.isDefault, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get openConflictCount => $composableBuilder(
    column: $table.openConflictCount,
    builder: (column) => column,
  );
}

class $$BookRegistryTableTableManager
    extends
        RootTableManager<
          _$RegistryDatabase,
          $BookRegistryTable,
          BookEntry,
          $$BookRegistryTableFilterComposer,
          $$BookRegistryTableOrderingComposer,
          $$BookRegistryTableAnnotationComposer,
          $$BookRegistryTableCreateCompanionBuilder,
          $$BookRegistryTableUpdateCompanionBuilder,
          (
            BookEntry,
            BaseReferences<_$RegistryDatabase, $BookRegistryTable, BookEntry>,
          ),
          BookEntry,
          PrefetchHooks Function()
        > {
  $$BookRegistryTableTableManager(
    _$RegistryDatabase db,
    $BookRegistryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookRegistryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookRegistryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookRegistryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> bookId = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String> displayName = const Value.absent(),
                Value<String> currency = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String> membershipStatus = const Value.absent(),
                Value<bool> readOnly = const Value.absent(),
                Value<int> memberCount = const Value.absent(),
                Value<int?> removedAtMs = const Value.absent(),
                Value<String?> removedByName = const Value.absent(),
                Value<int> membershipUpdatedAtMs = const Value.absent(),
                Value<bool> isDefault = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> openConflictCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookRegistryCompanion(
                bookId: bookId,
                fileName: fileName,
                displayName: displayName,
                currency: currency,
                role: role,
                membershipStatus: membershipStatus,
                readOnly: readOnly,
                memberCount: memberCount,
                removedAtMs: removedAtMs,
                removedByName: removedByName,
                membershipUpdatedAtMs: membershipUpdatedAtMs,
                isDefault: isDefault,
                sortOrder: sortOrder,
                openConflictCount: openConflictCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String bookId,
                required String fileName,
                required String displayName,
                Value<String> currency = const Value.absent(),
                required String role,
                required String membershipStatus,
                Value<bool> readOnly = const Value.absent(),
                Value<int> memberCount = const Value.absent(),
                Value<int?> removedAtMs = const Value.absent(),
                Value<String?> removedByName = const Value.absent(),
                required int membershipUpdatedAtMs,
                Value<bool> isDefault = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> openConflictCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => BookRegistryCompanion.insert(
                bookId: bookId,
                fileName: fileName,
                displayName: displayName,
                currency: currency,
                role: role,
                membershipStatus: membershipStatus,
                readOnly: readOnly,
                memberCount: memberCount,
                removedAtMs: removedAtMs,
                removedByName: removedByName,
                membershipUpdatedAtMs: membershipUpdatedAtMs,
                isDefault: isDefault,
                sortOrder: sortOrder,
                openConflictCount: openConflictCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$BookRegistryTable, BookEntry>(table),
                  BaseReferences<
                    _$RegistryDatabase,
                    $BookRegistryTable,
                    BookEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$BookRegistryTableProcessedTableManager =
    ProcessedTableManager<
      _$RegistryDatabase,
      $BookRegistryTable,
      BookEntry,
      $$BookRegistryTableFilterComposer,
      $$BookRegistryTableOrderingComposer,
      $$BookRegistryTableAnnotationComposer,
      $$BookRegistryTableCreateCompanionBuilder,
      $$BookRegistryTableUpdateCompanionBuilder,
      (
        BookEntry,
        BaseReferences<_$RegistryDatabase, $BookRegistryTable, BookEntry>,
      ),
      BookEntry,
      PrefetchHooks Function()
    >;
typedef $$AccountAuthStatesTableCreateCompanionBuilder =
    AccountAuthStatesCompanion Function({
      required String userId,
      Value<bool> authRequired,
      Value<int?> pausedAtMs,
      Value<int> rowid,
    });
typedef $$AccountAuthStatesTableUpdateCompanionBuilder =
    AccountAuthStatesCompanion Function({
      Value<String> userId,
      Value<bool> authRequired,
      Value<int?> pausedAtMs,
      Value<int> rowid,
    });

class $$AccountAuthStatesTableFilterComposer
    extends Composer<_$RegistryDatabase, $AccountAuthStatesTable> {
  $$AccountAuthStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get authRequired => $composableBuilder(
    column: $table.authRequired,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AccountAuthStatesTableOrderingComposer
    extends Composer<_$RegistryDatabase, $AccountAuthStatesTable> {
  $$AccountAuthStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
    column: $table.userId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get authRequired => $composableBuilder(
    column: $table.authRequired,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AccountAuthStatesTableAnnotationComposer
    extends Composer<_$RegistryDatabase, $AccountAuthStatesTable> {
  $$AccountAuthStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<bool> get authRequired => $composableBuilder(
    column: $table.authRequired,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pausedAtMs => $composableBuilder(
    column: $table.pausedAtMs,
    builder: (column) => column,
  );
}

class $$AccountAuthStatesTableTableManager
    extends
        RootTableManager<
          _$RegistryDatabase,
          $AccountAuthStatesTable,
          AccountAuthState,
          $$AccountAuthStatesTableFilterComposer,
          $$AccountAuthStatesTableOrderingComposer,
          $$AccountAuthStatesTableAnnotationComposer,
          $$AccountAuthStatesTableCreateCompanionBuilder,
          $$AccountAuthStatesTableUpdateCompanionBuilder,
          (
            AccountAuthState,
            BaseReferences<
              _$RegistryDatabase,
              $AccountAuthStatesTable,
              AccountAuthState
            >,
          ),
          AccountAuthState,
          PrefetchHooks Function()
        > {
  $$AccountAuthStatesTableTableManager(
    _$RegistryDatabase db,
    $AccountAuthStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AccountAuthStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AccountAuthStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AccountAuthStatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> userId = const Value.absent(),
                Value<bool> authRequired = const Value.absent(),
                Value<int?> pausedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountAuthStatesCompanion(
                userId: userId,
                authRequired: authRequired,
                pausedAtMs: pausedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String userId,
                Value<bool> authRequired = const Value.absent(),
                Value<int?> pausedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AccountAuthStatesCompanion.insert(
                userId: userId,
                authRequired: authRequired,
                pausedAtMs: pausedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AccountAuthStatesTable, AccountAuthState>(table),
                  BaseReferences<
                    _$RegistryDatabase,
                    $AccountAuthStatesTable,
                    AccountAuthState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AccountAuthStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$RegistryDatabase,
      $AccountAuthStatesTable,
      AccountAuthState,
      $$AccountAuthStatesTableFilterComposer,
      $$AccountAuthStatesTableOrderingComposer,
      $$AccountAuthStatesTableAnnotationComposer,
      $$AccountAuthStatesTableCreateCompanionBuilder,
      $$AccountAuthStatesTableUpdateCompanionBuilder,
      (
        AccountAuthState,
        BaseReferences<
          _$RegistryDatabase,
          $AccountAuthStatesTable,
          AccountAuthState
        >,
      ),
      AccountAuthState,
      PrefetchHooks Function()
    >;

class $RegistryDatabaseManager {
  final _$RegistryDatabase _db;
  $RegistryDatabaseManager(this._db);
  $$BookRegistryTableTableManager get bookRegistry =>
      $$BookRegistryTableTableManager(_db, _db.bookRegistry);
  $$AccountAuthStatesTableTableManager get accountAuthStates =>
      $$AccountAuthStatesTableTableManager(_db, _db.accountAuthStates);
}
