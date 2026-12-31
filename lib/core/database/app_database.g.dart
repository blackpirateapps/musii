// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $UsersTable extends Users with TableInfo<$UsersTable, User> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UsersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _emailMeta = const VerificationMeta('email');
  @override
  late final GeneratedColumn<String> email = GeneratedColumn<String>(
    'email',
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
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _photoUrlMeta = const VerificationMeta(
    'photoUrl',
  );
  @override
  late final GeneratedColumn<String> photoUrl = GeneratedColumn<String>(
    'photo_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    email,
    displayName,
    photoUrl,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'users';
  @override
  VerificationContext validateIntegrity(
    Insertable<User> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('email')) {
      context.handle(
        _emailMeta,
        email.isAcceptableOrUnknown(data['email']!, _emailMeta),
      );
    } else if (isInserting) {
      context.missing(_emailMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
        _displayNameMeta,
        displayName.isAcceptableOrUnknown(
          data['display_name']!,
          _displayNameMeta,
        ),
      );
    }
    if (data.containsKey('photo_url')) {
      context.handle(
        _photoUrlMeta,
        photoUrl.isAcceptableOrUnknown(data['photo_url']!, _photoUrlMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  User map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return User(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      email: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}email'],
      )!,
      displayName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}display_name'],
      ),
      photoUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}photo_url'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $UsersTable createAlias(String alias) {
    return $UsersTable(attachedDatabase, alias);
  }
}

class User extends DataClass implements Insertable<User> {
  final String id;
  final String email;
  final String? displayName;
  final String? photoUrl;
  final DateTime createdAt;
  const User({
    required this.id,
    required this.email,
    this.displayName,
    this.photoUrl,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['email'] = Variable<String>(email);
    if (!nullToAbsent || displayName != null) {
      map['display_name'] = Variable<String>(displayName);
    }
    if (!nullToAbsent || photoUrl != null) {
      map['photo_url'] = Variable<String>(photoUrl);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  UsersCompanion toCompanion(bool nullToAbsent) {
    return UsersCompanion(
      id: Value(id),
      email: Value(email),
      displayName: displayName == null && nullToAbsent
          ? const Value.absent()
          : Value(displayName),
      photoUrl: photoUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(photoUrl),
      createdAt: Value(createdAt),
    );
  }

  factory User.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return User(
      id: serializer.fromJson<String>(json['id']),
      email: serializer.fromJson<String>(json['email']),
      displayName: serializer.fromJson<String?>(json['displayName']),
      photoUrl: serializer.fromJson<String?>(json['photoUrl']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'email': serializer.toJson<String>(email),
      'displayName': serializer.toJson<String?>(displayName),
      'photoUrl': serializer.toJson<String?>(photoUrl),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  User copyWith({
    String? id,
    String? email,
    Value<String?> displayName = const Value.absent(),
    Value<String?> photoUrl = const Value.absent(),
    DateTime? createdAt,
  }) => User(
    id: id ?? this.id,
    email: email ?? this.email,
    displayName: displayName.present ? displayName.value : this.displayName,
    photoUrl: photoUrl.present ? photoUrl.value : this.photoUrl,
    createdAt: createdAt ?? this.createdAt,
  );
  User copyWithCompanion(UsersCompanion data) {
    return User(
      id: data.id.present ? data.id.value : this.id,
      email: data.email.present ? data.email.value : this.email,
      displayName: data.displayName.present
          ? data.displayName.value
          : this.displayName,
      photoUrl: data.photoUrl.present ? data.photoUrl.value : this.photoUrl,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('User(')
          ..write('id: $id, ')
          ..write('email: $email, ')
          ..write('displayName: $displayName, ')
          ..write('photoUrl: $photoUrl, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, email, displayName, photoUrl, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is User &&
          other.id == this.id &&
          other.email == this.email &&
          other.displayName == this.displayName &&
          other.photoUrl == this.photoUrl &&
          other.createdAt == this.createdAt);
}

class UsersCompanion extends UpdateCompanion<User> {
  final Value<String> id;
  final Value<String> email;
  final Value<String?> displayName;
  final Value<String?> photoUrl;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const UsersCompanion({
    this.id = const Value.absent(),
    this.email = const Value.absent(),
    this.displayName = const Value.absent(),
    this.photoUrl = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UsersCompanion.insert({
    required String id,
    required String email,
    this.displayName = const Value.absent(),
    this.photoUrl = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       email = Value(email),
       createdAt = Value(createdAt);
  static Insertable<User> custom({
    Expression<String>? id,
    Expression<String>? email,
    Expression<String>? displayName,
    Expression<String>? photoUrl,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (email != null) 'email': email,
      if (displayName != null) 'display_name': displayName,
      if (photoUrl != null) 'photo_url': photoUrl,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UsersCompanion copyWith({
    Value<String>? id,
    Value<String>? email,
    Value<String?>? displayName,
    Value<String?>? photoUrl,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return UsersCompanion(
      id: id ?? this.id,
      email: email ?? this.email,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (email.present) {
      map['email'] = Variable<String>(email.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (photoUrl.present) {
      map['photo_url'] = Variable<String>(photoUrl.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UsersCompanion(')
          ..write('id: $id, ')
          ..write('email: $email, ')
          ..write('displayName: $displayName, ')
          ..write('photoUrl: $photoUrl, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MusicSourcesTable extends MusicSources
    with TableInfo<$MusicSourcesTable, MusicSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MusicSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
    'type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _accountEmailMeta = const VerificationMeta(
    'accountEmail',
  );
  @override
  late final GeneratedColumn<String> accountEmail = GeneratedColumn<String>(
    'account_email',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rootFolderIdMeta = const VerificationMeta(
    'rootFolderId',
  );
  @override
  late final GeneratedColumn<String> rootFolderId = GeneratedColumn<String>(
    'root_folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rootFolderNameMeta = const VerificationMeta(
    'rootFolderName',
  );
  @override
  late final GeneratedColumn<String> rootFolderName = GeneratedColumn<String>(
    'root_folder_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSyncedAtMeta = const VerificationMeta(
    'lastSyncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
    'last_synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    type,
    accountEmail,
    rootFolderId,
    rootFolderName,
    createdAt,
    lastSyncedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'music_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<MusicSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
        _typeMeta,
        type.isAcceptableOrUnknown(data['type']!, _typeMeta),
      );
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('account_email')) {
      context.handle(
        _accountEmailMeta,
        accountEmail.isAcceptableOrUnknown(
          data['account_email']!,
          _accountEmailMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountEmailMeta);
    }
    if (data.containsKey('root_folder_id')) {
      context.handle(
        _rootFolderIdMeta,
        rootFolderId.isAcceptableOrUnknown(
          data['root_folder_id']!,
          _rootFolderIdMeta,
        ),
      );
    }
    if (data.containsKey('root_folder_name')) {
      context.handle(
        _rootFolderNameMeta,
        rootFolderName.isAcceptableOrUnknown(
          data['root_folder_name']!,
          _rootFolderNameMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
        _lastSyncedAtMeta,
        lastSyncedAt.isAcceptableOrUnknown(
          data['last_synced_at']!,
          _lastSyncedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MusicSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MusicSource(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      accountEmail: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}account_email'],
      )!,
      rootFolderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}root_folder_id'],
      ),
      rootFolderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}root_folder_name'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_synced_at'],
      ),
    );
  }

  @override
  $MusicSourcesTable createAlias(String alias) {
    return $MusicSourcesTable(attachedDatabase, alias);
  }
}

class MusicSource extends DataClass implements Insertable<MusicSource> {
  final String id;
  final String type;
  final String accountEmail;
  final String? rootFolderId;
  final String? rootFolderName;
  final DateTime createdAt;
  final DateTime? lastSyncedAt;
  const MusicSource({
    required this.id,
    required this.type,
    required this.accountEmail,
    this.rootFolderId,
    this.rootFolderName,
    required this.createdAt,
    this.lastSyncedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    map['account_email'] = Variable<String>(accountEmail);
    if (!nullToAbsent || rootFolderId != null) {
      map['root_folder_id'] = Variable<String>(rootFolderId);
    }
    if (!nullToAbsent || rootFolderName != null) {
      map['root_folder_name'] = Variable<String>(rootFolderName);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    }
    return map;
  }

  MusicSourcesCompanion toCompanion(bool nullToAbsent) {
    return MusicSourcesCompanion(
      id: Value(id),
      type: Value(type),
      accountEmail: Value(accountEmail),
      rootFolderId: rootFolderId == null && nullToAbsent
          ? const Value.absent()
          : Value(rootFolderId),
      rootFolderName: rootFolderName == null && nullToAbsent
          ? const Value.absent()
          : Value(rootFolderName),
      createdAt: Value(createdAt),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
    );
  }

  factory MusicSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MusicSource(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      accountEmail: serializer.fromJson<String>(json['accountEmail']),
      rootFolderId: serializer.fromJson<String?>(json['rootFolderId']),
      rootFolderName: serializer.fromJson<String?>(json['rootFolderName']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      lastSyncedAt: serializer.fromJson<DateTime?>(json['lastSyncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'accountEmail': serializer.toJson<String>(accountEmail),
      'rootFolderId': serializer.toJson<String?>(rootFolderId),
      'rootFolderName': serializer.toJson<String?>(rootFolderName),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'lastSyncedAt': serializer.toJson<DateTime?>(lastSyncedAt),
    };
  }

  MusicSource copyWith({
    String? id,
    String? type,
    String? accountEmail,
    Value<String?> rootFolderId = const Value.absent(),
    Value<String?> rootFolderName = const Value.absent(),
    DateTime? createdAt,
    Value<DateTime?> lastSyncedAt = const Value.absent(),
  }) => MusicSource(
    id: id ?? this.id,
    type: type ?? this.type,
    accountEmail: accountEmail ?? this.accountEmail,
    rootFolderId: rootFolderId.present ? rootFolderId.value : this.rootFolderId,
    rootFolderName: rootFolderName.present
        ? rootFolderName.value
        : this.rootFolderName,
    createdAt: createdAt ?? this.createdAt,
    lastSyncedAt: lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
  );
  MusicSource copyWithCompanion(MusicSourcesCompanion data) {
    return MusicSource(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      accountEmail: data.accountEmail.present
          ? data.accountEmail.value
          : this.accountEmail,
      rootFolderId: data.rootFolderId.present
          ? data.rootFolderId.value
          : this.rootFolderId,
      rootFolderName: data.rootFolderName.present
          ? data.rootFolderName.value
          : this.rootFolderName,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MusicSource(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('accountEmail: $accountEmail, ')
          ..write('rootFolderId: $rootFolderId, ')
          ..write('rootFolderName: $rootFolderName, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastSyncedAt: $lastSyncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    type,
    accountEmail,
    rootFolderId,
    rootFolderName,
    createdAt,
    lastSyncedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MusicSource &&
          other.id == this.id &&
          other.type == this.type &&
          other.accountEmail == this.accountEmail &&
          other.rootFolderId == this.rootFolderId &&
          other.rootFolderName == this.rootFolderName &&
          other.createdAt == this.createdAt &&
          other.lastSyncedAt == this.lastSyncedAt);
}

class MusicSourcesCompanion extends UpdateCompanion<MusicSource> {
  final Value<String> id;
  final Value<String> type;
  final Value<String> accountEmail;
  final Value<String?> rootFolderId;
  final Value<String?> rootFolderName;
  final Value<DateTime> createdAt;
  final Value<DateTime?> lastSyncedAt;
  final Value<int> rowid;
  const MusicSourcesCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.accountEmail = const Value.absent(),
    this.rootFolderId = const Value.absent(),
    this.rootFolderName = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MusicSourcesCompanion.insert({
    required String id,
    required String type,
    required String accountEmail,
    this.rootFolderId = const Value.absent(),
    this.rootFolderName = const Value.absent(),
    required DateTime createdAt,
    this.lastSyncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       type = Value(type),
       accountEmail = Value(accountEmail),
       createdAt = Value(createdAt);
  static Insertable<MusicSource> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<String>? accountEmail,
    Expression<String>? rootFolderId,
    Expression<String>? rootFolderName,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? lastSyncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (accountEmail != null) 'account_email': accountEmail,
      if (rootFolderId != null) 'root_folder_id': rootFolderId,
      if (rootFolderName != null) 'root_folder_name': rootFolderName,
      if (createdAt != null) 'created_at': createdAt,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MusicSourcesCompanion copyWith({
    Value<String>? id,
    Value<String>? type,
    Value<String>? accountEmail,
    Value<String?>? rootFolderId,
    Value<String?>? rootFolderName,
    Value<DateTime>? createdAt,
    Value<DateTime?>? lastSyncedAt,
    Value<int>? rowid,
  }) {
    return MusicSourcesCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      accountEmail: accountEmail ?? this.accountEmail,
      rootFolderId: rootFolderId ?? this.rootFolderId,
      rootFolderName: rootFolderName ?? this.rootFolderName,
      createdAt: createdAt ?? this.createdAt,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (accountEmail.present) {
      map['account_email'] = Variable<String>(accountEmail.value);
    }
    if (rootFolderId.present) {
      map['root_folder_id'] = Variable<String>(rootFolderId.value);
    }
    if (rootFolderName.present) {
      map['root_folder_name'] = Variable<String>(rootFolderName.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MusicSourcesCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('accountEmail: $accountEmail, ')
          ..write('rootFolderId: $rootFolderId, ')
          ..write('rootFolderName: $rootFolderName, ')
          ..write('createdAt: $createdAt, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DriveFoldersTable extends DriveFolders
    with TableInfo<$DriveFoldersTable, DriveFolder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DriveFoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _parentFolderIdMeta = const VerificationMeta(
    'parentFolderId',
  );
  @override
  late final GeneratedColumn<String> parentFolderId = GeneratedColumn<String>(
    'parent_folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    folderId,
    name,
    parentFolderId,
    path,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'drive_folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<DriveFolder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('parent_folder_id')) {
      context.handle(
        _parentFolderIdMeta,
        parentFolderId.isAcceptableOrUnknown(
          data['parent_folder_id']!,
          _parentFolderIdMeta,
        ),
      );
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DriveFolder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DriveFolder(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      parentFolderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_folder_id'],
      ),
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
    );
  }

  @override
  $DriveFoldersTable createAlias(String alias) {
    return $DriveFoldersTable(attachedDatabase, alias);
  }
}

class DriveFolder extends DataClass implements Insertable<DriveFolder> {
  final String id;
  final String sourceId;
  final String folderId;
  final String name;
  final String? parentFolderId;
  final String path;
  const DriveFolder({
    required this.id,
    required this.sourceId,
    required this.folderId,
    required this.name,
    this.parentFolderId,
    required this.path,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['folder_id'] = Variable<String>(folderId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || parentFolderId != null) {
      map['parent_folder_id'] = Variable<String>(parentFolderId);
    }
    map['path'] = Variable<String>(path);
    return map;
  }

  DriveFoldersCompanion toCompanion(bool nullToAbsent) {
    return DriveFoldersCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      folderId: Value(folderId),
      name: Value(name),
      parentFolderId: parentFolderId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentFolderId),
      path: Value(path),
    );
  }

  factory DriveFolder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DriveFolder(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      folderId: serializer.fromJson<String>(json['folderId']),
      name: serializer.fromJson<String>(json['name']),
      parentFolderId: serializer.fromJson<String?>(json['parentFolderId']),
      path: serializer.fromJson<String>(json['path']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'folderId': serializer.toJson<String>(folderId),
      'name': serializer.toJson<String>(name),
      'parentFolderId': serializer.toJson<String?>(parentFolderId),
      'path': serializer.toJson<String>(path),
    };
  }

  DriveFolder copyWith({
    String? id,
    String? sourceId,
    String? folderId,
    String? name,
    Value<String?> parentFolderId = const Value.absent(),
    String? path,
  }) => DriveFolder(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    folderId: folderId ?? this.folderId,
    name: name ?? this.name,
    parentFolderId: parentFolderId.present
        ? parentFolderId.value
        : this.parentFolderId,
    path: path ?? this.path,
  );
  DriveFolder copyWithCompanion(DriveFoldersCompanion data) {
    return DriveFolder(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      name: data.name.present ? data.name.value : this.name,
      parentFolderId: data.parentFolderId.present
          ? data.parentFolderId.value
          : this.parentFolderId,
      path: data.path.present ? data.path.value : this.path,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DriveFolder(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('parentFolderId: $parentFolderId, ')
          ..write('path: $path')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, sourceId, folderId, name, parentFolderId, path);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DriveFolder &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.folderId == this.folderId &&
          other.name == this.name &&
          other.parentFolderId == this.parentFolderId &&
          other.path == this.path);
}

class DriveFoldersCompanion extends UpdateCompanion<DriveFolder> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String> folderId;
  final Value<String> name;
  final Value<String?> parentFolderId;
  final Value<String> path;
  final Value<int> rowid;
  const DriveFoldersCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.folderId = const Value.absent(),
    this.name = const Value.absent(),
    this.parentFolderId = const Value.absent(),
    this.path = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DriveFoldersCompanion.insert({
    required String id,
    required String sourceId,
    required String folderId,
    required String name,
    this.parentFolderId = const Value.absent(),
    required String path,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       folderId = Value(folderId),
       name = Value(name),
       path = Value(path);
  static Insertable<DriveFolder> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? folderId,
    Expression<String>? name,
    Expression<String>? parentFolderId,
    Expression<String>? path,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (folderId != null) 'folder_id': folderId,
      if (name != null) 'name': name,
      if (parentFolderId != null) 'parent_folder_id': parentFolderId,
      if (path != null) 'path': path,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DriveFoldersCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String>? folderId,
    Value<String>? name,
    Value<String?>? parentFolderId,
    Value<String>? path,
    Value<int>? rowid,
  }) {
    return DriveFoldersCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      folderId: folderId ?? this.folderId,
      name: name ?? this.name,
      parentFolderId: parentFolderId ?? this.parentFolderId,
      path: path ?? this.path,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (parentFolderId.present) {
      map['parent_folder_id'] = Variable<String>(parentFolderId.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DriveFoldersCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('folderId: $folderId, ')
          ..write('name: $name, ')
          ..write('parentFolderId: $parentFolderId, ')
          ..write('path: $path, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ArtistsTable extends Artists with TableInfo<$ArtistsTable, ArtistRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ArtistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _normalizedNameMeta = const VerificationMeta(
    'normalizedName',
  );
  @override
  late final GeneratedColumn<String> normalizedName = GeneratedColumn<String>(
    'normalized_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artworkPathMeta = const VerificationMeta(
    'artworkPath',
  );
  @override
  late final GeneratedColumn<String> artworkPath = GeneratedColumn<String>(
    'artwork_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _albumCountMeta = const VerificationMeta(
    'albumCount',
  );
  @override
  late final GeneratedColumn<int> albumCount = GeneratedColumn<int>(
    'album_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    normalizedName,
    artworkPath,
    trackCount,
    albumCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'artists';
  @override
  VerificationContext validateIntegrity(
    Insertable<ArtistRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('normalized_name')) {
      context.handle(
        _normalizedNameMeta,
        normalizedName.isAcceptableOrUnknown(
          data['normalized_name']!,
          _normalizedNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_normalizedNameMeta);
    }
    if (data.containsKey('artwork_path')) {
      context.handle(
        _artworkPathMeta,
        artworkPath.isAcceptableOrUnknown(
          data['artwork_path']!,
          _artworkPathMeta,
        ),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    if (data.containsKey('album_count')) {
      context.handle(
        _albumCountMeta,
        albumCount.isAcceptableOrUnknown(data['album_count']!, _albumCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ArtistRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ArtistRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      normalizedName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}normalized_name'],
      )!,
      artworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_path'],
      ),
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      )!,
      albumCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}album_count'],
      )!,
    );
  }

  @override
  $ArtistsTable createAlias(String alias) {
    return $ArtistsTable(attachedDatabase, alias);
  }
}

class ArtistRow extends DataClass implements Insertable<ArtistRow> {
  final String id;
  final String name;
  final String normalizedName;
  final String? artworkPath;
  final int trackCount;
  final int albumCount;
  const ArtistRow({
    required this.id,
    required this.name,
    required this.normalizedName,
    this.artworkPath,
    required this.trackCount,
    required this.albumCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['normalized_name'] = Variable<String>(normalizedName);
    if (!nullToAbsent || artworkPath != null) {
      map['artwork_path'] = Variable<String>(artworkPath);
    }
    map['track_count'] = Variable<int>(trackCount);
    map['album_count'] = Variable<int>(albumCount);
    return map;
  }

  ArtistsCompanion toCompanion(bool nullToAbsent) {
    return ArtistsCompanion(
      id: Value(id),
      name: Value(name),
      normalizedName: Value(normalizedName),
      artworkPath: artworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkPath),
      trackCount: Value(trackCount),
      albumCount: Value(albumCount),
    );
  }

  factory ArtistRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ArtistRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      normalizedName: serializer.fromJson<String>(json['normalizedName']),
      artworkPath: serializer.fromJson<String?>(json['artworkPath']),
      trackCount: serializer.fromJson<int>(json['trackCount']),
      albumCount: serializer.fromJson<int>(json['albumCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'normalizedName': serializer.toJson<String>(normalizedName),
      'artworkPath': serializer.toJson<String?>(artworkPath),
      'trackCount': serializer.toJson<int>(trackCount),
      'albumCount': serializer.toJson<int>(albumCount),
    };
  }

  ArtistRow copyWith({
    String? id,
    String? name,
    String? normalizedName,
    Value<String?> artworkPath = const Value.absent(),
    int? trackCount,
    int? albumCount,
  }) => ArtistRow(
    id: id ?? this.id,
    name: name ?? this.name,
    normalizedName: normalizedName ?? this.normalizedName,
    artworkPath: artworkPath.present ? artworkPath.value : this.artworkPath,
    trackCount: trackCount ?? this.trackCount,
    albumCount: albumCount ?? this.albumCount,
  );
  ArtistRow copyWithCompanion(ArtistsCompanion data) {
    return ArtistRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      normalizedName: data.normalizedName.present
          ? data.normalizedName.value
          : this.normalizedName,
      artworkPath: data.artworkPath.present
          ? data.artworkPath.value
          : this.artworkPath,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
      albumCount: data.albumCount.present
          ? data.albumCount.value
          : this.albumCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ArtistRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('trackCount: $trackCount, ')
          ..write('albumCount: $albumCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    normalizedName,
    artworkPath,
    trackCount,
    albumCount,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ArtistRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.normalizedName == this.normalizedName &&
          other.artworkPath == this.artworkPath &&
          other.trackCount == this.trackCount &&
          other.albumCount == this.albumCount);
}

class ArtistsCompanion extends UpdateCompanion<ArtistRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> normalizedName;
  final Value<String?> artworkPath;
  final Value<int> trackCount;
  final Value<int> albumCount;
  final Value<int> rowid;
  const ArtistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.normalizedName = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.albumCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ArtistsCompanion.insert({
    required String id,
    required String name,
    required String normalizedName,
    this.artworkPath = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.albumCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       normalizedName = Value(normalizedName);
  static Insertable<ArtistRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? normalizedName,
    Expression<String>? artworkPath,
    Expression<int>? trackCount,
    Expression<int>? albumCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (normalizedName != null) 'normalized_name': normalizedName,
      if (artworkPath != null) 'artwork_path': artworkPath,
      if (trackCount != null) 'track_count': trackCount,
      if (albumCount != null) 'album_count': albumCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ArtistsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? normalizedName,
    Value<String?>? artworkPath,
    Value<int>? trackCount,
    Value<int>? albumCount,
    Value<int>? rowid,
  }) {
    return ArtistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      artworkPath: artworkPath ?? this.artworkPath,
      trackCount: trackCount ?? this.trackCount,
      albumCount: albumCount ?? this.albumCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (normalizedName.present) {
      map['normalized_name'] = Variable<String>(normalizedName.value);
    }
    if (artworkPath.present) {
      map['artwork_path'] = Variable<String>(artworkPath.value);
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (albumCount.present) {
      map['album_count'] = Variable<int>(albumCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ArtistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('trackCount: $trackCount, ')
          ..write('albumCount: $albumCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlbumsTable extends Albums with TableInfo<$AlbumsTable, AlbumRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlbumsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumKeyMeta = const VerificationMeta(
    'albumKey',
  );
  @override
  late final GeneratedColumn<String> albumKey = GeneratedColumn<String>(
    'album_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _normalizedTitleMeta = const VerificationMeta(
    'normalizedTitle',
  );
  @override
  late final GeneratedColumn<String> normalizedTitle = GeneratedColumn<String>(
    'normalized_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkPathMeta = const VerificationMeta(
    'artworkPath',
  );
  @override
  late final GeneratedColumn<String> artworkPath = GeneratedColumn<String>(
    'artwork_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _driveArtworkFingerprintMeta =
      const VerificationMeta('driveArtworkFingerprint');
  @override
  late final GeneratedColumn<String> driveArtworkFingerprint =
      GeneratedColumn<String>(
        'drive_artwork_fingerprint',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalDurationMsMeta = const VerificationMeta(
    'totalDurationMs',
  );
  @override
  late final GeneratedColumn<int> totalDurationMs = GeneratedColumn<int>(
    'total_duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    albumKey,
    title,
    normalizedTitle,
    artistId,
    artistName,
    year,
    artworkPath,
    driveArtworkFingerprint,
    trackCount,
    totalDurationMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'albums';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlbumRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('album_key')) {
      context.handle(
        _albumKeyMeta,
        albumKey.isAcceptableOrUnknown(data['album_key']!, _albumKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_albumKeyMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('normalized_title')) {
      context.handle(
        _normalizedTitleMeta,
        normalizedTitle.isAcceptableOrUnknown(
          data['normalized_title']!,
          _normalizedTitleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_normalizedTitleMeta);
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('artwork_path')) {
      context.handle(
        _artworkPathMeta,
        artworkPath.isAcceptableOrUnknown(
          data['artwork_path']!,
          _artworkPathMeta,
        ),
      );
    }
    if (data.containsKey('drive_artwork_fingerprint')) {
      context.handle(
        _driveArtworkFingerprintMeta,
        driveArtworkFingerprint.isAcceptableOrUnknown(
          data['drive_artwork_fingerprint']!,
          _driveArtworkFingerprintMeta,
        ),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    if (data.containsKey('total_duration_ms')) {
      context.handle(
        _totalDurationMsMeta,
        totalDurationMs.isAcceptableOrUnknown(
          data['total_duration_ms']!,
          _totalDurationMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AlbumRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlbumRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      albumKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_key'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      normalizedTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}normalized_title'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      artworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_path'],
      ),
      driveArtworkFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_artwork_fingerprint'],
      ),
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      )!,
      totalDurationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_duration_ms'],
      )!,
    );
  }

  @override
  $AlbumsTable createAlias(String alias) {
    return $AlbumsTable(attachedDatabase, alias);
  }
}

class AlbumRow extends DataClass implements Insertable<AlbumRow> {
  final String id;
  final String albumKey;
  final String title;
  final String normalizedTitle;
  final String? artistId;
  final String? artistName;
  final int? year;
  final String? artworkPath;
  final String? driveArtworkFingerprint;
  final int trackCount;
  final int totalDurationMs;
  const AlbumRow({
    required this.id,
    required this.albumKey,
    required this.title,
    required this.normalizedTitle,
    this.artistId,
    this.artistName,
    this.year,
    this.artworkPath,
    this.driveArtworkFingerprint,
    required this.trackCount,
    required this.totalDurationMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['album_key'] = Variable<String>(albumKey);
    map['title'] = Variable<String>(title);
    map['normalized_title'] = Variable<String>(normalizedTitle);
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artistName != null) {
      map['artist_name'] = Variable<String>(artistName);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    if (!nullToAbsent || artworkPath != null) {
      map['artwork_path'] = Variable<String>(artworkPath);
    }
    if (!nullToAbsent || driveArtworkFingerprint != null) {
      map['drive_artwork_fingerprint'] = Variable<String>(
        driveArtworkFingerprint,
      );
    }
    map['track_count'] = Variable<int>(trackCount);
    map['total_duration_ms'] = Variable<int>(totalDurationMs);
    return map;
  }

  AlbumsCompanion toCompanion(bool nullToAbsent) {
    return AlbumsCompanion(
      id: Value(id),
      albumKey: Value(albumKey),
      title: Value(title),
      normalizedTitle: Value(normalizedTitle),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artistName: artistName == null && nullToAbsent
          ? const Value.absent()
          : Value(artistName),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      artworkPath: artworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkPath),
      driveArtworkFingerprint: driveArtworkFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(driveArtworkFingerprint),
      trackCount: Value(trackCount),
      totalDurationMs: Value(totalDurationMs),
    );
  }

  factory AlbumRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlbumRow(
      id: serializer.fromJson<String>(json['id']),
      albumKey: serializer.fromJson<String>(json['albumKey']),
      title: serializer.fromJson<String>(json['title']),
      normalizedTitle: serializer.fromJson<String>(json['normalizedTitle']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artistName: serializer.fromJson<String?>(json['artistName']),
      year: serializer.fromJson<int?>(json['year']),
      artworkPath: serializer.fromJson<String?>(json['artworkPath']),
      driveArtworkFingerprint: serializer.fromJson<String?>(
        json['driveArtworkFingerprint'],
      ),
      trackCount: serializer.fromJson<int>(json['trackCount']),
      totalDurationMs: serializer.fromJson<int>(json['totalDurationMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'albumKey': serializer.toJson<String>(albumKey),
      'title': serializer.toJson<String>(title),
      'normalizedTitle': serializer.toJson<String>(normalizedTitle),
      'artistId': serializer.toJson<String?>(artistId),
      'artistName': serializer.toJson<String?>(artistName),
      'year': serializer.toJson<int?>(year),
      'artworkPath': serializer.toJson<String?>(artworkPath),
      'driveArtworkFingerprint': serializer.toJson<String?>(
        driveArtworkFingerprint,
      ),
      'trackCount': serializer.toJson<int>(trackCount),
      'totalDurationMs': serializer.toJson<int>(totalDurationMs),
    };
  }

  AlbumRow copyWith({
    String? id,
    String? albumKey,
    String? title,
    String? normalizedTitle,
    Value<String?> artistId = const Value.absent(),
    Value<String?> artistName = const Value.absent(),
    Value<int?> year = const Value.absent(),
    Value<String?> artworkPath = const Value.absent(),
    Value<String?> driveArtworkFingerprint = const Value.absent(),
    int? trackCount,
    int? totalDurationMs,
  }) => AlbumRow(
    id: id ?? this.id,
    albumKey: albumKey ?? this.albumKey,
    title: title ?? this.title,
    normalizedTitle: normalizedTitle ?? this.normalizedTitle,
    artistId: artistId.present ? artistId.value : this.artistId,
    artistName: artistName.present ? artistName.value : this.artistName,
    year: year.present ? year.value : this.year,
    artworkPath: artworkPath.present ? artworkPath.value : this.artworkPath,
    driveArtworkFingerprint: driveArtworkFingerprint.present
        ? driveArtworkFingerprint.value
        : this.driveArtworkFingerprint,
    trackCount: trackCount ?? this.trackCount,
    totalDurationMs: totalDurationMs ?? this.totalDurationMs,
  );
  AlbumRow copyWithCompanion(AlbumsCompanion data) {
    return AlbumRow(
      id: data.id.present ? data.id.value : this.id,
      albumKey: data.albumKey.present ? data.albumKey.value : this.albumKey,
      title: data.title.present ? data.title.value : this.title,
      normalizedTitle: data.normalizedTitle.present
          ? data.normalizedTitle.value
          : this.normalizedTitle,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      year: data.year.present ? data.year.value : this.year,
      artworkPath: data.artworkPath.present
          ? data.artworkPath.value
          : this.artworkPath,
      driveArtworkFingerprint: data.driveArtworkFingerprint.present
          ? data.driveArtworkFingerprint.value
          : this.driveArtworkFingerprint,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
      totalDurationMs: data.totalDurationMs.present
          ? data.totalDurationMs.value
          : this.totalDurationMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlbumRow(')
          ..write('id: $id, ')
          ..write('albumKey: $albumKey, ')
          ..write('title: $title, ')
          ..write('normalizedTitle: $normalizedTitle, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('year: $year, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('driveArtworkFingerprint: $driveArtworkFingerprint, ')
          ..write('trackCount: $trackCount, ')
          ..write('totalDurationMs: $totalDurationMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    albumKey,
    title,
    normalizedTitle,
    artistId,
    artistName,
    year,
    artworkPath,
    driveArtworkFingerprint,
    trackCount,
    totalDurationMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlbumRow &&
          other.id == this.id &&
          other.albumKey == this.albumKey &&
          other.title == this.title &&
          other.normalizedTitle == this.normalizedTitle &&
          other.artistId == this.artistId &&
          other.artistName == this.artistName &&
          other.year == this.year &&
          other.artworkPath == this.artworkPath &&
          other.driveArtworkFingerprint == this.driveArtworkFingerprint &&
          other.trackCount == this.trackCount &&
          other.totalDurationMs == this.totalDurationMs);
}

class AlbumsCompanion extends UpdateCompanion<AlbumRow> {
  final Value<String> id;
  final Value<String> albumKey;
  final Value<String> title;
  final Value<String> normalizedTitle;
  final Value<String?> artistId;
  final Value<String?> artistName;
  final Value<int?> year;
  final Value<String?> artworkPath;
  final Value<String?> driveArtworkFingerprint;
  final Value<int> trackCount;
  final Value<int> totalDurationMs;
  final Value<int> rowid;
  const AlbumsCompanion({
    this.id = const Value.absent(),
    this.albumKey = const Value.absent(),
    this.title = const Value.absent(),
    this.normalizedTitle = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.year = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.driveArtworkFingerprint = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.totalDurationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AlbumsCompanion.insert({
    required String id,
    required String albumKey,
    required String title,
    required String normalizedTitle,
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.year = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.driveArtworkFingerprint = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.totalDurationMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       albumKey = Value(albumKey),
       title = Value(title),
       normalizedTitle = Value(normalizedTitle);
  static Insertable<AlbumRow> custom({
    Expression<String>? id,
    Expression<String>? albumKey,
    Expression<String>? title,
    Expression<String>? normalizedTitle,
    Expression<String>? artistId,
    Expression<String>? artistName,
    Expression<int>? year,
    Expression<String>? artworkPath,
    Expression<String>? driveArtworkFingerprint,
    Expression<int>? trackCount,
    Expression<int>? totalDurationMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (albumKey != null) 'album_key': albumKey,
      if (title != null) 'title': title,
      if (normalizedTitle != null) 'normalized_title': normalizedTitle,
      if (artistId != null) 'artist_id': artistId,
      if (artistName != null) 'artist_name': artistName,
      if (year != null) 'year': year,
      if (artworkPath != null) 'artwork_path': artworkPath,
      if (driveArtworkFingerprint != null)
        'drive_artwork_fingerprint': driveArtworkFingerprint,
      if (trackCount != null) 'track_count': trackCount,
      if (totalDurationMs != null) 'total_duration_ms': totalDurationMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AlbumsCompanion copyWith({
    Value<String>? id,
    Value<String>? albumKey,
    Value<String>? title,
    Value<String>? normalizedTitle,
    Value<String?>? artistId,
    Value<String?>? artistName,
    Value<int?>? year,
    Value<String?>? artworkPath,
    Value<String?>? driveArtworkFingerprint,
    Value<int>? trackCount,
    Value<int>? totalDurationMs,
    Value<int>? rowid,
  }) {
    return AlbumsCompanion(
      id: id ?? this.id,
      albumKey: albumKey ?? this.albumKey,
      title: title ?? this.title,
      normalizedTitle: normalizedTitle ?? this.normalizedTitle,
      artistId: artistId ?? this.artistId,
      artistName: artistName ?? this.artistName,
      year: year ?? this.year,
      artworkPath: artworkPath ?? this.artworkPath,
      driveArtworkFingerprint:
          driveArtworkFingerprint ?? this.driveArtworkFingerprint,
      trackCount: trackCount ?? this.trackCount,
      totalDurationMs: totalDurationMs ?? this.totalDurationMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (albumKey.present) {
      map['album_key'] = Variable<String>(albumKey.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (normalizedTitle.present) {
      map['normalized_title'] = Variable<String>(normalizedTitle.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (artworkPath.present) {
      map['artwork_path'] = Variable<String>(artworkPath.value);
    }
    if (driveArtworkFingerprint.present) {
      map['drive_artwork_fingerprint'] = Variable<String>(
        driveArtworkFingerprint.value,
      );
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (totalDurationMs.present) {
      map['total_duration_ms'] = Variable<int>(totalDurationMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlbumsCompanion(')
          ..write('id: $id, ')
          ..write('albumKey: $albumKey, ')
          ..write('title: $title, ')
          ..write('normalizedTitle: $normalizedTitle, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('year: $year, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('driveArtworkFingerprint: $driveArtworkFingerprint, ')
          ..write('trackCount: $trackCount, ')
          ..write('totalDurationMs: $totalDurationMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GenresTable extends Genres with TableInfo<$GenresTable, GenreRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GenresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _normalizedNameMeta = const VerificationMeta(
    'normalizedName',
  );
  @override
  late final GeneratedColumn<String> normalizedName = GeneratedColumn<String>(
    'normalized_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, normalizedName];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'genres';
  @override
  VerificationContext validateIntegrity(
    Insertable<GenreRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('normalized_name')) {
      context.handle(
        _normalizedNameMeta,
        normalizedName.isAcceptableOrUnknown(
          data['normalized_name']!,
          _normalizedNameMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_normalizedNameMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GenreRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GenreRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      normalizedName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}normalized_name'],
      )!,
    );
  }

  @override
  $GenresTable createAlias(String alias) {
    return $GenresTable(attachedDatabase, alias);
  }
}

class GenreRow extends DataClass implements Insertable<GenreRow> {
  final String id;
  final String name;
  final String normalizedName;
  const GenreRow({
    required this.id,
    required this.name,
    required this.normalizedName,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['normalized_name'] = Variable<String>(normalizedName);
    return map;
  }

  GenresCompanion toCompanion(bool nullToAbsent) {
    return GenresCompanion(
      id: Value(id),
      name: Value(name),
      normalizedName: Value(normalizedName),
    );
  }

  factory GenreRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GenreRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      normalizedName: serializer.fromJson<String>(json['normalizedName']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'normalizedName': serializer.toJson<String>(normalizedName),
    };
  }

  GenreRow copyWith({String? id, String? name, String? normalizedName}) =>
      GenreRow(
        id: id ?? this.id,
        name: name ?? this.name,
        normalizedName: normalizedName ?? this.normalizedName,
      );
  GenreRow copyWithCompanion(GenresCompanion data) {
    return GenreRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      normalizedName: data.normalizedName.present
          ? data.normalizedName.value
          : this.normalizedName,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GenreRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, normalizedName);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GenreRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.normalizedName == this.normalizedName);
}

class GenresCompanion extends UpdateCompanion<GenreRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> normalizedName;
  final Value<int> rowid;
  const GenresCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.normalizedName = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GenresCompanion.insert({
    required String id,
    required String name,
    required String normalizedName,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       normalizedName = Value(normalizedName);
  static Insertable<GenreRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? normalizedName,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (normalizedName != null) 'normalized_name': normalizedName,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GenresCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? normalizedName,
    Value<int>? rowid,
  }) {
    return GenresCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      normalizedName: normalizedName ?? this.normalizedName,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (normalizedName.present) {
      map['normalized_name'] = Variable<String>(normalizedName.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GenresCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('normalizedName: $normalizedName, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TracksTable extends Tracks with TableInfo<$TracksTable, TrackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _driveFileIdMeta = const VerificationMeta(
    'driveFileId',
  );
  @override
  late final GeneratedColumn<String> driveFileId = GeneratedColumn<String>(
    'drive_file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _youtubeVideoIdMeta = const VerificationMeta(
    'youtubeVideoId',
  );
  @override
  late final GeneratedColumn<String> youtubeVideoId = GeneratedColumn<String>(
    'youtube_video_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _normalizedTitleMeta = const VerificationMeta(
    'normalizedTitle',
  );
  @override
  late final GeneratedColumn<String> normalizedTitle = GeneratedColumn<String>(
    'normalized_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumNameMeta = const VerificationMeta(
    'albumName',
  );
  @override
  late final GeneratedColumn<String> albumName = GeneratedColumn<String>(
    'album_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumArtistMeta = const VerificationMeta(
    'albumArtist',
  );
  @override
  late final GeneratedColumn<String> albumArtist = GeneratedColumn<String>(
    'album_artist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _genreMeta = const VerificationMeta('genre');
  @override
  late final GeneratedColumn<String> genre = GeneratedColumn<String>(
    'genre',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackNumberMeta = const VerificationMeta(
    'trackNumber',
  );
  @override
  late final GeneratedColumn<int> trackNumber = GeneratedColumn<int>(
    'track_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _discNumberMeta = const VerificationMeta(
    'discNumber',
  );
  @override
  late final GeneratedColumn<int> discNumber = GeneratedColumn<int>(
    'disc_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bitrateMeta = const VerificationMeta(
    'bitrate',
  );
  @override
  late final GeneratedColumn<int> bitrate = GeneratedColumn<int>(
    'bitrate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sampleRateMeta = const VerificationMeta(
    'sampleRate',
  );
  @override
  late final GeneratedColumn<int> sampleRate = GeneratedColumn<int>(
    'sample_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bitDepthMeta = const VerificationMeta(
    'bitDepth',
  );
  @override
  late final GeneratedColumn<int> bitDepth = GeneratedColumn<int>(
    'bit_depth',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelsMeta = const VerificationMeta(
    'channels',
  );
  @override
  late final GeneratedColumn<int> channels = GeneratedColumn<int>(
    'channels',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileSizeMeta = const VerificationMeta(
    'fileSize',
  );
  @override
  late final GeneratedColumn<int> fileSize = GeneratedColumn<int>(
    'file_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _driveModifiedAtMeta = const VerificationMeta(
    'driveModifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> driveModifiedAt =
      GeneratedColumn<DateTime>(
        'drive_modified_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _driveMd5ChecksumMeta = const VerificationMeta(
    'driveMd5Checksum',
  );
  @override
  late final GeneratedColumn<String> driveMd5Checksum = GeneratedColumn<String>(
    'drive_md5_checksum',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkPathMeta = const VerificationMeta(
    'artworkPath',
  );
  @override
  late final GeneratedColumn<String> artworkPath = GeneratedColumn<String>(
    'artwork_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _embeddedArtworkPathMeta =
      const VerificationMeta('embeddedArtworkPath');
  @override
  late final GeneratedColumn<String> embeddedArtworkPath =
      GeneratedColumn<String>(
        'embedded_artwork_path',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _sidecarFingerprintMeta =
      const VerificationMeta('sidecarFingerprint');
  @override
  late final GeneratedColumn<String> sidecarFingerprint =
      GeneratedColumn<String>(
        'sidecar_fingerprint',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _isCachedMeta = const VerificationMeta(
    'isCached',
  );
  @override
  late final GeneratedColumn<bool> isCached = GeneratedColumn<bool>(
    'is_cached',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_cached" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isPinnedOfflineMeta = const VerificationMeta(
    'isPinnedOffline',
  );
  @override
  late final GeneratedColumn<bool> isPinnedOffline = GeneratedColumn<bool>(
    'is_pinned_offline',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned_offline" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _rawMetadataJsonMeta = const VerificationMeta(
    'rawMetadataJson',
  );
  @override
  late final GeneratedColumn<String> rawMetadataJson = GeneratedColumn<String>(
    'raw_metadata_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    driveFileId,
    youtubeVideoId,
    artworkUrl,
    sourceId,
    title,
    normalizedTitle,
    artistId,
    artistName,
    albumId,
    albumName,
    albumArtist,
    genre,
    trackNumber,
    discNumber,
    year,
    durationMs,
    bitrate,
    sampleRate,
    bitDepth,
    channels,
    format,
    fileSize,
    mimeType,
    driveModifiedAt,
    driveMd5Checksum,
    localPath,
    artworkPath,
    embeddedArtworkPath,
    sidecarFingerprint,
    isCached,
    isPinnedOffline,
    rawMetadataJson,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('drive_file_id')) {
      context.handle(
        _driveFileIdMeta,
        driveFileId.isAcceptableOrUnknown(
          data['drive_file_id']!,
          _driveFileIdMeta,
        ),
      );
    }
    if (data.containsKey('youtube_video_id')) {
      context.handle(
        _youtubeVideoIdMeta,
        youtubeVideoId.isAcceptableOrUnknown(
          data['youtube_video_id']!,
          _youtubeVideoIdMeta,
        ),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('normalized_title')) {
      context.handle(
        _normalizedTitleMeta,
        normalizedTitle.isAcceptableOrUnknown(
          data['normalized_title']!,
          _normalizedTitleMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_normalizedTitleMeta);
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('album_name')) {
      context.handle(
        _albumNameMeta,
        albumName.isAcceptableOrUnknown(data['album_name']!, _albumNameMeta),
      );
    }
    if (data.containsKey('album_artist')) {
      context.handle(
        _albumArtistMeta,
        albumArtist.isAcceptableOrUnknown(
          data['album_artist']!,
          _albumArtistMeta,
        ),
      );
    }
    if (data.containsKey('genre')) {
      context.handle(
        _genreMeta,
        genre.isAcceptableOrUnknown(data['genre']!, _genreMeta),
      );
    }
    if (data.containsKey('track_number')) {
      context.handle(
        _trackNumberMeta,
        trackNumber.isAcceptableOrUnknown(
          data['track_number']!,
          _trackNumberMeta,
        ),
      );
    }
    if (data.containsKey('disc_number')) {
      context.handle(
        _discNumberMeta,
        discNumber.isAcceptableOrUnknown(data['disc_number']!, _discNumberMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('bitrate')) {
      context.handle(
        _bitrateMeta,
        bitrate.isAcceptableOrUnknown(data['bitrate']!, _bitrateMeta),
      );
    }
    if (data.containsKey('sample_rate')) {
      context.handle(
        _sampleRateMeta,
        sampleRate.isAcceptableOrUnknown(data['sample_rate']!, _sampleRateMeta),
      );
    }
    if (data.containsKey('bit_depth')) {
      context.handle(
        _bitDepthMeta,
        bitDepth.isAcceptableOrUnknown(data['bit_depth']!, _bitDepthMeta),
      );
    }
    if (data.containsKey('channels')) {
      context.handle(
        _channelsMeta,
        channels.isAcceptableOrUnknown(data['channels']!, _channelsMeta),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    }
    if (data.containsKey('file_size')) {
      context.handle(
        _fileSizeMeta,
        fileSize.isAcceptableOrUnknown(data['file_size']!, _fileSizeMeta),
      );
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('drive_modified_at')) {
      context.handle(
        _driveModifiedAtMeta,
        driveModifiedAt.isAcceptableOrUnknown(
          data['drive_modified_at']!,
          _driveModifiedAtMeta,
        ),
      );
    }
    if (data.containsKey('drive_md5_checksum')) {
      context.handle(
        _driveMd5ChecksumMeta,
        driveMd5Checksum.isAcceptableOrUnknown(
          data['drive_md5_checksum']!,
          _driveMd5ChecksumMeta,
        ),
      );
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('artwork_path')) {
      context.handle(
        _artworkPathMeta,
        artworkPath.isAcceptableOrUnknown(
          data['artwork_path']!,
          _artworkPathMeta,
        ),
      );
    }
    if (data.containsKey('embedded_artwork_path')) {
      context.handle(
        _embeddedArtworkPathMeta,
        embeddedArtworkPath.isAcceptableOrUnknown(
          data['embedded_artwork_path']!,
          _embeddedArtworkPathMeta,
        ),
      );
    }
    if (data.containsKey('sidecar_fingerprint')) {
      context.handle(
        _sidecarFingerprintMeta,
        sidecarFingerprint.isAcceptableOrUnknown(
          data['sidecar_fingerprint']!,
          _sidecarFingerprintMeta,
        ),
      );
    }
    if (data.containsKey('is_cached')) {
      context.handle(
        _isCachedMeta,
        isCached.isAcceptableOrUnknown(data['is_cached']!, _isCachedMeta),
      );
    }
    if (data.containsKey('is_pinned_offline')) {
      context.handle(
        _isPinnedOfflineMeta,
        isPinnedOffline.isAcceptableOrUnknown(
          data['is_pinned_offline']!,
          _isPinnedOfflineMeta,
        ),
      );
    }
    if (data.containsKey('raw_metadata_json')) {
      context.handle(
        _rawMetadataJsonMeta,
        rawMetadataJson.isAcceptableOrUnknown(
          data['raw_metadata_json']!,
          _rawMetadataJsonMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TrackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      driveFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_file_id'],
      ),
      youtubeVideoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}youtube_video_id'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      normalizedTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}normalized_title'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      albumName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_name'],
      ),
      albumArtist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_artist'],
      ),
      genre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genre'],
      ),
      trackNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_number'],
      ),
      discNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}disc_number'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      bitrate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bitrate'],
      ),
      sampleRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_rate'],
      ),
      bitDepth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bit_depth'],
      ),
      channels: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}channels'],
      ),
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      ),
      fileSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      ),
      driveModifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}drive_modified_at'],
      ),
      driveMd5Checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_md5_checksum'],
      ),
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      ),
      artworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_path'],
      ),
      embeddedArtworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}embedded_artwork_path'],
      ),
      sidecarFingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sidecar_fingerprint'],
      ),
      isCached: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_cached'],
      )!,
      isPinnedOffline: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned_offline'],
      )!,
      rawMetadataJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_metadata_json'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $TracksTable createAlias(String alias) {
    return $TracksTable(attachedDatabase, alias);
  }
}

class TrackRow extends DataClass implements Insertable<TrackRow> {
  final String id;
  final String? driveFileId;
  final String? youtubeVideoId;
  final String? artworkUrl;
  final String sourceId;
  final String title;
  final String normalizedTitle;
  final String? artistId;
  final String? artistName;
  final String? albumId;
  final String? albumName;
  final String? albumArtist;
  final String? genre;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final int durationMs;
  final int? bitrate;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final String? format;
  final int fileSize;
  final String? mimeType;
  final DateTime? driveModifiedAt;
  final String? driveMd5Checksum;
  final String? localPath;
  final String? artworkPath;
  final String? embeddedArtworkPath;
  final String? sidecarFingerprint;
  final bool isCached;
  final bool isPinnedOffline;
  final String? rawMetadataJson;
  final DateTime createdAt;
  final DateTime updatedAt;
  const TrackRow({
    required this.id,
    this.driveFileId,
    this.youtubeVideoId,
    this.artworkUrl,
    required this.sourceId,
    required this.title,
    required this.normalizedTitle,
    this.artistId,
    this.artistName,
    this.albumId,
    this.albumName,
    this.albumArtist,
    this.genre,
    this.trackNumber,
    this.discNumber,
    this.year,
    required this.durationMs,
    this.bitrate,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.format,
    required this.fileSize,
    this.mimeType,
    this.driveModifiedAt,
    this.driveMd5Checksum,
    this.localPath,
    this.artworkPath,
    this.embeddedArtworkPath,
    this.sidecarFingerprint,
    required this.isCached,
    required this.isPinnedOffline,
    this.rawMetadataJson,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || driveFileId != null) {
      map['drive_file_id'] = Variable<String>(driveFileId);
    }
    if (!nullToAbsent || youtubeVideoId != null) {
      map['youtube_video_id'] = Variable<String>(youtubeVideoId);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['source_id'] = Variable<String>(sourceId);
    map['title'] = Variable<String>(title);
    map['normalized_title'] = Variable<String>(normalizedTitle);
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artistName != null) {
      map['artist_name'] = Variable<String>(artistName);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || albumName != null) {
      map['album_name'] = Variable<String>(albumName);
    }
    if (!nullToAbsent || albumArtist != null) {
      map['album_artist'] = Variable<String>(albumArtist);
    }
    if (!nullToAbsent || genre != null) {
      map['genre'] = Variable<String>(genre);
    }
    if (!nullToAbsent || trackNumber != null) {
      map['track_number'] = Variable<int>(trackNumber);
    }
    if (!nullToAbsent || discNumber != null) {
      map['disc_number'] = Variable<int>(discNumber);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    if (!nullToAbsent || bitrate != null) {
      map['bitrate'] = Variable<int>(bitrate);
    }
    if (!nullToAbsent || sampleRate != null) {
      map['sample_rate'] = Variable<int>(sampleRate);
    }
    if (!nullToAbsent || bitDepth != null) {
      map['bit_depth'] = Variable<int>(bitDepth);
    }
    if (!nullToAbsent || channels != null) {
      map['channels'] = Variable<int>(channels);
    }
    if (!nullToAbsent || format != null) {
      map['format'] = Variable<String>(format);
    }
    map['file_size'] = Variable<int>(fileSize);
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    if (!nullToAbsent || driveModifiedAt != null) {
      map['drive_modified_at'] = Variable<DateTime>(driveModifiedAt);
    }
    if (!nullToAbsent || driveMd5Checksum != null) {
      map['drive_md5_checksum'] = Variable<String>(driveMd5Checksum);
    }
    if (!nullToAbsent || localPath != null) {
      map['local_path'] = Variable<String>(localPath);
    }
    if (!nullToAbsent || artworkPath != null) {
      map['artwork_path'] = Variable<String>(artworkPath);
    }
    if (!nullToAbsent || embeddedArtworkPath != null) {
      map['embedded_artwork_path'] = Variable<String>(embeddedArtworkPath);
    }
    if (!nullToAbsent || sidecarFingerprint != null) {
      map['sidecar_fingerprint'] = Variable<String>(sidecarFingerprint);
    }
    map['is_cached'] = Variable<bool>(isCached);
    map['is_pinned_offline'] = Variable<bool>(isPinnedOffline);
    if (!nullToAbsent || rawMetadataJson != null) {
      map['raw_metadata_json'] = Variable<String>(rawMetadataJson);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  TracksCompanion toCompanion(bool nullToAbsent) {
    return TracksCompanion(
      id: Value(id),
      driveFileId: driveFileId == null && nullToAbsent
          ? const Value.absent()
          : Value(driveFileId),
      youtubeVideoId: youtubeVideoId == null && nullToAbsent
          ? const Value.absent()
          : Value(youtubeVideoId),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      sourceId: Value(sourceId),
      title: Value(title),
      normalizedTitle: Value(normalizedTitle),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artistName: artistName == null && nullToAbsent
          ? const Value.absent()
          : Value(artistName),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      albumName: albumName == null && nullToAbsent
          ? const Value.absent()
          : Value(albumName),
      albumArtist: albumArtist == null && nullToAbsent
          ? const Value.absent()
          : Value(albumArtist),
      genre: genre == null && nullToAbsent
          ? const Value.absent()
          : Value(genre),
      trackNumber: trackNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(trackNumber),
      discNumber: discNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(discNumber),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      durationMs: Value(durationMs),
      bitrate: bitrate == null && nullToAbsent
          ? const Value.absent()
          : Value(bitrate),
      sampleRate: sampleRate == null && nullToAbsent
          ? const Value.absent()
          : Value(sampleRate),
      bitDepth: bitDepth == null && nullToAbsent
          ? const Value.absent()
          : Value(bitDepth),
      channels: channels == null && nullToAbsent
          ? const Value.absent()
          : Value(channels),
      format: format == null && nullToAbsent
          ? const Value.absent()
          : Value(format),
      fileSize: Value(fileSize),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      driveModifiedAt: driveModifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(driveModifiedAt),
      driveMd5Checksum: driveMd5Checksum == null && nullToAbsent
          ? const Value.absent()
          : Value(driveMd5Checksum),
      localPath: localPath == null && nullToAbsent
          ? const Value.absent()
          : Value(localPath),
      artworkPath: artworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkPath),
      embeddedArtworkPath: embeddedArtworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(embeddedArtworkPath),
      sidecarFingerprint: sidecarFingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(sidecarFingerprint),
      isCached: Value(isCached),
      isPinnedOffline: Value(isPinnedOffline),
      rawMetadataJson: rawMetadataJson == null && nullToAbsent
          ? const Value.absent()
          : Value(rawMetadataJson),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory TrackRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackRow(
      id: serializer.fromJson<String>(json['id']),
      driveFileId: serializer.fromJson<String?>(json['driveFileId']),
      youtubeVideoId: serializer.fromJson<String?>(json['youtubeVideoId']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      title: serializer.fromJson<String>(json['title']),
      normalizedTitle: serializer.fromJson<String>(json['normalizedTitle']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artistName: serializer.fromJson<String?>(json['artistName']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      albumName: serializer.fromJson<String?>(json['albumName']),
      albumArtist: serializer.fromJson<String?>(json['albumArtist']),
      genre: serializer.fromJson<String?>(json['genre']),
      trackNumber: serializer.fromJson<int?>(json['trackNumber']),
      discNumber: serializer.fromJson<int?>(json['discNumber']),
      year: serializer.fromJson<int?>(json['year']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      bitrate: serializer.fromJson<int?>(json['bitrate']),
      sampleRate: serializer.fromJson<int?>(json['sampleRate']),
      bitDepth: serializer.fromJson<int?>(json['bitDepth']),
      channels: serializer.fromJson<int?>(json['channels']),
      format: serializer.fromJson<String?>(json['format']),
      fileSize: serializer.fromJson<int>(json['fileSize']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      driveModifiedAt: serializer.fromJson<DateTime?>(json['driveModifiedAt']),
      driveMd5Checksum: serializer.fromJson<String?>(json['driveMd5Checksum']),
      localPath: serializer.fromJson<String?>(json['localPath']),
      artworkPath: serializer.fromJson<String?>(json['artworkPath']),
      embeddedArtworkPath: serializer.fromJson<String?>(
        json['embeddedArtworkPath'],
      ),
      sidecarFingerprint: serializer.fromJson<String?>(
        json['sidecarFingerprint'],
      ),
      isCached: serializer.fromJson<bool>(json['isCached']),
      isPinnedOffline: serializer.fromJson<bool>(json['isPinnedOffline']),
      rawMetadataJson: serializer.fromJson<String?>(json['rawMetadataJson']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'driveFileId': serializer.toJson<String?>(driveFileId),
      'youtubeVideoId': serializer.toJson<String?>(youtubeVideoId),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'sourceId': serializer.toJson<String>(sourceId),
      'title': serializer.toJson<String>(title),
      'normalizedTitle': serializer.toJson<String>(normalizedTitle),
      'artistId': serializer.toJson<String?>(artistId),
      'artistName': serializer.toJson<String?>(artistName),
      'albumId': serializer.toJson<String?>(albumId),
      'albumName': serializer.toJson<String?>(albumName),
      'albumArtist': serializer.toJson<String?>(albumArtist),
      'genre': serializer.toJson<String?>(genre),
      'trackNumber': serializer.toJson<int?>(trackNumber),
      'discNumber': serializer.toJson<int?>(discNumber),
      'year': serializer.toJson<int?>(year),
      'durationMs': serializer.toJson<int>(durationMs),
      'bitrate': serializer.toJson<int?>(bitrate),
      'sampleRate': serializer.toJson<int?>(sampleRate),
      'bitDepth': serializer.toJson<int?>(bitDepth),
      'channels': serializer.toJson<int?>(channels),
      'format': serializer.toJson<String?>(format),
      'fileSize': serializer.toJson<int>(fileSize),
      'mimeType': serializer.toJson<String?>(mimeType),
      'driveModifiedAt': serializer.toJson<DateTime?>(driveModifiedAt),
      'driveMd5Checksum': serializer.toJson<String?>(driveMd5Checksum),
      'localPath': serializer.toJson<String?>(localPath),
      'artworkPath': serializer.toJson<String?>(artworkPath),
      'embeddedArtworkPath': serializer.toJson<String?>(embeddedArtworkPath),
      'sidecarFingerprint': serializer.toJson<String?>(sidecarFingerprint),
      'isCached': serializer.toJson<bool>(isCached),
      'isPinnedOffline': serializer.toJson<bool>(isPinnedOffline),
      'rawMetadataJson': serializer.toJson<String?>(rawMetadataJson),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  TrackRow copyWith({
    String? id,
    Value<String?> driveFileId = const Value.absent(),
    Value<String?> youtubeVideoId = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    String? sourceId,
    String? title,
    String? normalizedTitle,
    Value<String?> artistId = const Value.absent(),
    Value<String?> artistName = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<String?> albumName = const Value.absent(),
    Value<String?> albumArtist = const Value.absent(),
    Value<String?> genre = const Value.absent(),
    Value<int?> trackNumber = const Value.absent(),
    Value<int?> discNumber = const Value.absent(),
    Value<int?> year = const Value.absent(),
    int? durationMs,
    Value<int?> bitrate = const Value.absent(),
    Value<int?> sampleRate = const Value.absent(),
    Value<int?> bitDepth = const Value.absent(),
    Value<int?> channels = const Value.absent(),
    Value<String?> format = const Value.absent(),
    int? fileSize,
    Value<String?> mimeType = const Value.absent(),
    Value<DateTime?> driveModifiedAt = const Value.absent(),
    Value<String?> driveMd5Checksum = const Value.absent(),
    Value<String?> localPath = const Value.absent(),
    Value<String?> artworkPath = const Value.absent(),
    Value<String?> embeddedArtworkPath = const Value.absent(),
    Value<String?> sidecarFingerprint = const Value.absent(),
    bool? isCached,
    bool? isPinnedOffline,
    Value<String?> rawMetadataJson = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => TrackRow(
    id: id ?? this.id,
    driveFileId: driveFileId.present ? driveFileId.value : this.driveFileId,
    youtubeVideoId: youtubeVideoId.present
        ? youtubeVideoId.value
        : this.youtubeVideoId,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    sourceId: sourceId ?? this.sourceId,
    title: title ?? this.title,
    normalizedTitle: normalizedTitle ?? this.normalizedTitle,
    artistId: artistId.present ? artistId.value : this.artistId,
    artistName: artistName.present ? artistName.value : this.artistName,
    albumId: albumId.present ? albumId.value : this.albumId,
    albumName: albumName.present ? albumName.value : this.albumName,
    albumArtist: albumArtist.present ? albumArtist.value : this.albumArtist,
    genre: genre.present ? genre.value : this.genre,
    trackNumber: trackNumber.present ? trackNumber.value : this.trackNumber,
    discNumber: discNumber.present ? discNumber.value : this.discNumber,
    year: year.present ? year.value : this.year,
    durationMs: durationMs ?? this.durationMs,
    bitrate: bitrate.present ? bitrate.value : this.bitrate,
    sampleRate: sampleRate.present ? sampleRate.value : this.sampleRate,
    bitDepth: bitDepth.present ? bitDepth.value : this.bitDepth,
    channels: channels.present ? channels.value : this.channels,
    format: format.present ? format.value : this.format,
    fileSize: fileSize ?? this.fileSize,
    mimeType: mimeType.present ? mimeType.value : this.mimeType,
    driveModifiedAt: driveModifiedAt.present
        ? driveModifiedAt.value
        : this.driveModifiedAt,
    driveMd5Checksum: driveMd5Checksum.present
        ? driveMd5Checksum.value
        : this.driveMd5Checksum,
    localPath: localPath.present ? localPath.value : this.localPath,
    artworkPath: artworkPath.present ? artworkPath.value : this.artworkPath,
    embeddedArtworkPath: embeddedArtworkPath.present
        ? embeddedArtworkPath.value
        : this.embeddedArtworkPath,
    sidecarFingerprint: sidecarFingerprint.present
        ? sidecarFingerprint.value
        : this.sidecarFingerprint,
    isCached: isCached ?? this.isCached,
    isPinnedOffline: isPinnedOffline ?? this.isPinnedOffline,
    rawMetadataJson: rawMetadataJson.present
        ? rawMetadataJson.value
        : this.rawMetadataJson,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  TrackRow copyWithCompanion(TracksCompanion data) {
    return TrackRow(
      id: data.id.present ? data.id.value : this.id,
      driveFileId: data.driveFileId.present
          ? data.driveFileId.value
          : this.driveFileId,
      youtubeVideoId: data.youtubeVideoId.present
          ? data.youtubeVideoId.value
          : this.youtubeVideoId,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      title: data.title.present ? data.title.value : this.title,
      normalizedTitle: data.normalizedTitle.present
          ? data.normalizedTitle.value
          : this.normalizedTitle,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      albumName: data.albumName.present ? data.albumName.value : this.albumName,
      albumArtist: data.albumArtist.present
          ? data.albumArtist.value
          : this.albumArtist,
      genre: data.genre.present ? data.genre.value : this.genre,
      trackNumber: data.trackNumber.present
          ? data.trackNumber.value
          : this.trackNumber,
      discNumber: data.discNumber.present
          ? data.discNumber.value
          : this.discNumber,
      year: data.year.present ? data.year.value : this.year,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      bitrate: data.bitrate.present ? data.bitrate.value : this.bitrate,
      sampleRate: data.sampleRate.present
          ? data.sampleRate.value
          : this.sampleRate,
      bitDepth: data.bitDepth.present ? data.bitDepth.value : this.bitDepth,
      channels: data.channels.present ? data.channels.value : this.channels,
      format: data.format.present ? data.format.value : this.format,
      fileSize: data.fileSize.present ? data.fileSize.value : this.fileSize,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      driveModifiedAt: data.driveModifiedAt.present
          ? data.driveModifiedAt.value
          : this.driveModifiedAt,
      driveMd5Checksum: data.driveMd5Checksum.present
          ? data.driveMd5Checksum.value
          : this.driveMd5Checksum,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      artworkPath: data.artworkPath.present
          ? data.artworkPath.value
          : this.artworkPath,
      embeddedArtworkPath: data.embeddedArtworkPath.present
          ? data.embeddedArtworkPath.value
          : this.embeddedArtworkPath,
      sidecarFingerprint: data.sidecarFingerprint.present
          ? data.sidecarFingerprint.value
          : this.sidecarFingerprint,
      isCached: data.isCached.present ? data.isCached.value : this.isCached,
      isPinnedOffline: data.isPinnedOffline.present
          ? data.isPinnedOffline.value
          : this.isPinnedOffline,
      rawMetadataJson: data.rawMetadataJson.present
          ? data.rawMetadataJson.value
          : this.rawMetadataJson,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackRow(')
          ..write('id: $id, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('youtubeVideoId: $youtubeVideoId, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('sourceId: $sourceId, ')
          ..write('title: $title, ')
          ..write('normalizedTitle: $normalizedTitle, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('albumId: $albumId, ')
          ..write('albumName: $albumName, ')
          ..write('albumArtist: $albumArtist, ')
          ..write('genre: $genre, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('year: $year, ')
          ..write('durationMs: $durationMs, ')
          ..write('bitrate: $bitrate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('bitDepth: $bitDepth, ')
          ..write('channels: $channels, ')
          ..write('format: $format, ')
          ..write('fileSize: $fileSize, ')
          ..write('mimeType: $mimeType, ')
          ..write('driveModifiedAt: $driveModifiedAt, ')
          ..write('driveMd5Checksum: $driveMd5Checksum, ')
          ..write('localPath: $localPath, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('embeddedArtworkPath: $embeddedArtworkPath, ')
          ..write('sidecarFingerprint: $sidecarFingerprint, ')
          ..write('isCached: $isCached, ')
          ..write('isPinnedOffline: $isPinnedOffline, ')
          ..write('rawMetadataJson: $rawMetadataJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    driveFileId,
    youtubeVideoId,
    artworkUrl,
    sourceId,
    title,
    normalizedTitle,
    artistId,
    artistName,
    albumId,
    albumName,
    albumArtist,
    genre,
    trackNumber,
    discNumber,
    year,
    durationMs,
    bitrate,
    sampleRate,
    bitDepth,
    channels,
    format,
    fileSize,
    mimeType,
    driveModifiedAt,
    driveMd5Checksum,
    localPath,
    artworkPath,
    embeddedArtworkPath,
    sidecarFingerprint,
    isCached,
    isPinnedOffline,
    rawMetadataJson,
    createdAt,
    updatedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackRow &&
          other.id == this.id &&
          other.driveFileId == this.driveFileId &&
          other.youtubeVideoId == this.youtubeVideoId &&
          other.artworkUrl == this.artworkUrl &&
          other.sourceId == this.sourceId &&
          other.title == this.title &&
          other.normalizedTitle == this.normalizedTitle &&
          other.artistId == this.artistId &&
          other.artistName == this.artistName &&
          other.albumId == this.albumId &&
          other.albumName == this.albumName &&
          other.albumArtist == this.albumArtist &&
          other.genre == this.genre &&
          other.trackNumber == this.trackNumber &&
          other.discNumber == this.discNumber &&
          other.year == this.year &&
          other.durationMs == this.durationMs &&
          other.bitrate == this.bitrate &&
          other.sampleRate == this.sampleRate &&
          other.bitDepth == this.bitDepth &&
          other.channels == this.channels &&
          other.format == this.format &&
          other.fileSize == this.fileSize &&
          other.mimeType == this.mimeType &&
          other.driveModifiedAt == this.driveModifiedAt &&
          other.driveMd5Checksum == this.driveMd5Checksum &&
          other.localPath == this.localPath &&
          other.artworkPath == this.artworkPath &&
          other.embeddedArtworkPath == this.embeddedArtworkPath &&
          other.sidecarFingerprint == this.sidecarFingerprint &&
          other.isCached == this.isCached &&
          other.isPinnedOffline == this.isPinnedOffline &&
          other.rawMetadataJson == this.rawMetadataJson &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class TracksCompanion extends UpdateCompanion<TrackRow> {
  final Value<String> id;
  final Value<String?> driveFileId;
  final Value<String?> youtubeVideoId;
  final Value<String?> artworkUrl;
  final Value<String> sourceId;
  final Value<String> title;
  final Value<String> normalizedTitle;
  final Value<String?> artistId;
  final Value<String?> artistName;
  final Value<String?> albumId;
  final Value<String?> albumName;
  final Value<String?> albumArtist;
  final Value<String?> genre;
  final Value<int?> trackNumber;
  final Value<int?> discNumber;
  final Value<int?> year;
  final Value<int> durationMs;
  final Value<int?> bitrate;
  final Value<int?> sampleRate;
  final Value<int?> bitDepth;
  final Value<int?> channels;
  final Value<String?> format;
  final Value<int> fileSize;
  final Value<String?> mimeType;
  final Value<DateTime?> driveModifiedAt;
  final Value<String?> driveMd5Checksum;
  final Value<String?> localPath;
  final Value<String?> artworkPath;
  final Value<String?> embeddedArtworkPath;
  final Value<String?> sidecarFingerprint;
  final Value<bool> isCached;
  final Value<bool> isPinnedOffline;
  final Value<String?> rawMetadataJson;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const TracksCompanion({
    this.id = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.youtubeVideoId = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.title = const Value.absent(),
    this.normalizedTitle = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumId = const Value.absent(),
    this.albumName = const Value.absent(),
    this.albumArtist = const Value.absent(),
    this.genre = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.year = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.bitDepth = const Value.absent(),
    this.channels = const Value.absent(),
    this.format = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.driveModifiedAt = const Value.absent(),
    this.driveMd5Checksum = const Value.absent(),
    this.localPath = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.embeddedArtworkPath = const Value.absent(),
    this.sidecarFingerprint = const Value.absent(),
    this.isCached = const Value.absent(),
    this.isPinnedOffline = const Value.absent(),
    this.rawMetadataJson = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TracksCompanion.insert({
    required String id,
    this.driveFileId = const Value.absent(),
    this.youtubeVideoId = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    required String sourceId,
    required String title,
    required String normalizedTitle,
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumId = const Value.absent(),
    this.albumName = const Value.absent(),
    this.albumArtist = const Value.absent(),
    this.genre = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.year = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.bitDepth = const Value.absent(),
    this.channels = const Value.absent(),
    this.format = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.driveModifiedAt = const Value.absent(),
    this.driveMd5Checksum = const Value.absent(),
    this.localPath = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.embeddedArtworkPath = const Value.absent(),
    this.sidecarFingerprint = const Value.absent(),
    this.isCached = const Value.absent(),
    this.isPinnedOffline = const Value.absent(),
    this.rawMetadataJson = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       title = Value(title),
       normalizedTitle = Value(normalizedTitle),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<TrackRow> custom({
    Expression<String>? id,
    Expression<String>? driveFileId,
    Expression<String>? youtubeVideoId,
    Expression<String>? artworkUrl,
    Expression<String>? sourceId,
    Expression<String>? title,
    Expression<String>? normalizedTitle,
    Expression<String>? artistId,
    Expression<String>? artistName,
    Expression<String>? albumId,
    Expression<String>? albumName,
    Expression<String>? albumArtist,
    Expression<String>? genre,
    Expression<int>? trackNumber,
    Expression<int>? discNumber,
    Expression<int>? year,
    Expression<int>? durationMs,
    Expression<int>? bitrate,
    Expression<int>? sampleRate,
    Expression<int>? bitDepth,
    Expression<int>? channels,
    Expression<String>? format,
    Expression<int>? fileSize,
    Expression<String>? mimeType,
    Expression<DateTime>? driveModifiedAt,
    Expression<String>? driveMd5Checksum,
    Expression<String>? localPath,
    Expression<String>? artworkPath,
    Expression<String>? embeddedArtworkPath,
    Expression<String>? sidecarFingerprint,
    Expression<bool>? isCached,
    Expression<bool>? isPinnedOffline,
    Expression<String>? rawMetadataJson,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (driveFileId != null) 'drive_file_id': driveFileId,
      if (youtubeVideoId != null) 'youtube_video_id': youtubeVideoId,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (sourceId != null) 'source_id': sourceId,
      if (title != null) 'title': title,
      if (normalizedTitle != null) 'normalized_title': normalizedTitle,
      if (artistId != null) 'artist_id': artistId,
      if (artistName != null) 'artist_name': artistName,
      if (albumId != null) 'album_id': albumId,
      if (albumName != null) 'album_name': albumName,
      if (albumArtist != null) 'album_artist': albumArtist,
      if (genre != null) 'genre': genre,
      if (trackNumber != null) 'track_number': trackNumber,
      if (discNumber != null) 'disc_number': discNumber,
      if (year != null) 'year': year,
      if (durationMs != null) 'duration_ms': durationMs,
      if (bitrate != null) 'bitrate': bitrate,
      if (sampleRate != null) 'sample_rate': sampleRate,
      if (bitDepth != null) 'bit_depth': bitDepth,
      if (channels != null) 'channels': channels,
      if (format != null) 'format': format,
      if (fileSize != null) 'file_size': fileSize,
      if (mimeType != null) 'mime_type': mimeType,
      if (driveModifiedAt != null) 'drive_modified_at': driveModifiedAt,
      if (driveMd5Checksum != null) 'drive_md5_checksum': driveMd5Checksum,
      if (localPath != null) 'local_path': localPath,
      if (artworkPath != null) 'artwork_path': artworkPath,
      if (embeddedArtworkPath != null)
        'embedded_artwork_path': embeddedArtworkPath,
      if (sidecarFingerprint != null) 'sidecar_fingerprint': sidecarFingerprint,
      if (isCached != null) 'is_cached': isCached,
      if (isPinnedOffline != null) 'is_pinned_offline': isPinnedOffline,
      if (rawMetadataJson != null) 'raw_metadata_json': rawMetadataJson,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TracksCompanion copyWith({
    Value<String>? id,
    Value<String?>? driveFileId,
    Value<String?>? youtubeVideoId,
    Value<String?>? artworkUrl,
    Value<String>? sourceId,
    Value<String>? title,
    Value<String>? normalizedTitle,
    Value<String?>? artistId,
    Value<String?>? artistName,
    Value<String?>? albumId,
    Value<String?>? albumName,
    Value<String?>? albumArtist,
    Value<String?>? genre,
    Value<int?>? trackNumber,
    Value<int?>? discNumber,
    Value<int?>? year,
    Value<int>? durationMs,
    Value<int?>? bitrate,
    Value<int?>? sampleRate,
    Value<int?>? bitDepth,
    Value<int?>? channels,
    Value<String?>? format,
    Value<int>? fileSize,
    Value<String?>? mimeType,
    Value<DateTime?>? driveModifiedAt,
    Value<String?>? driveMd5Checksum,
    Value<String?>? localPath,
    Value<String?>? artworkPath,
    Value<String?>? embeddedArtworkPath,
    Value<String?>? sidecarFingerprint,
    Value<bool>? isCached,
    Value<bool>? isPinnedOffline,
    Value<String?>? rawMetadataJson,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return TracksCompanion(
      id: id ?? this.id,
      driveFileId: driveFileId ?? this.driveFileId,
      youtubeVideoId: youtubeVideoId ?? this.youtubeVideoId,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      sourceId: sourceId ?? this.sourceId,
      title: title ?? this.title,
      normalizedTitle: normalizedTitle ?? this.normalizedTitle,
      artistId: artistId ?? this.artistId,
      artistName: artistName ?? this.artistName,
      albumId: albumId ?? this.albumId,
      albumName: albumName ?? this.albumName,
      albumArtist: albumArtist ?? this.albumArtist,
      genre: genre ?? this.genre,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      year: year ?? this.year,
      durationMs: durationMs ?? this.durationMs,
      bitrate: bitrate ?? this.bitrate,
      sampleRate: sampleRate ?? this.sampleRate,
      bitDepth: bitDepth ?? this.bitDepth,
      channels: channels ?? this.channels,
      format: format ?? this.format,
      fileSize: fileSize ?? this.fileSize,
      mimeType: mimeType ?? this.mimeType,
      driveModifiedAt: driveModifiedAt ?? this.driveModifiedAt,
      driveMd5Checksum: driveMd5Checksum ?? this.driveMd5Checksum,
      localPath: localPath ?? this.localPath,
      artworkPath: artworkPath ?? this.artworkPath,
      embeddedArtworkPath: embeddedArtworkPath ?? this.embeddedArtworkPath,
      sidecarFingerprint: sidecarFingerprint ?? this.sidecarFingerprint,
      isCached: isCached ?? this.isCached,
      isPinnedOffline: isPinnedOffline ?? this.isPinnedOffline,
      rawMetadataJson: rawMetadataJson ?? this.rawMetadataJson,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (driveFileId.present) {
      map['drive_file_id'] = Variable<String>(driveFileId.value);
    }
    if (youtubeVideoId.present) {
      map['youtube_video_id'] = Variable<String>(youtubeVideoId.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (normalizedTitle.present) {
      map['normalized_title'] = Variable<String>(normalizedTitle.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (albumName.present) {
      map['album_name'] = Variable<String>(albumName.value);
    }
    if (albumArtist.present) {
      map['album_artist'] = Variable<String>(albumArtist.value);
    }
    if (genre.present) {
      map['genre'] = Variable<String>(genre.value);
    }
    if (trackNumber.present) {
      map['track_number'] = Variable<int>(trackNumber.value);
    }
    if (discNumber.present) {
      map['disc_number'] = Variable<int>(discNumber.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (bitrate.present) {
      map['bitrate'] = Variable<int>(bitrate.value);
    }
    if (sampleRate.present) {
      map['sample_rate'] = Variable<int>(sampleRate.value);
    }
    if (bitDepth.present) {
      map['bit_depth'] = Variable<int>(bitDepth.value);
    }
    if (channels.present) {
      map['channels'] = Variable<int>(channels.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (fileSize.present) {
      map['file_size'] = Variable<int>(fileSize.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (driveModifiedAt.present) {
      map['drive_modified_at'] = Variable<DateTime>(driveModifiedAt.value);
    }
    if (driveMd5Checksum.present) {
      map['drive_md5_checksum'] = Variable<String>(driveMd5Checksum.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (artworkPath.present) {
      map['artwork_path'] = Variable<String>(artworkPath.value);
    }
    if (embeddedArtworkPath.present) {
      map['embedded_artwork_path'] = Variable<String>(
        embeddedArtworkPath.value,
      );
    }
    if (sidecarFingerprint.present) {
      map['sidecar_fingerprint'] = Variable<String>(sidecarFingerprint.value);
    }
    if (isCached.present) {
      map['is_cached'] = Variable<bool>(isCached.value);
    }
    if (isPinnedOffline.present) {
      map['is_pinned_offline'] = Variable<bool>(isPinnedOffline.value);
    }
    if (rawMetadataJson.present) {
      map['raw_metadata_json'] = Variable<String>(rawMetadataJson.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TracksCompanion(')
          ..write('id: $id, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('youtubeVideoId: $youtubeVideoId, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('sourceId: $sourceId, ')
          ..write('title: $title, ')
          ..write('normalizedTitle: $normalizedTitle, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('albumId: $albumId, ')
          ..write('albumName: $albumName, ')
          ..write('albumArtist: $albumArtist, ')
          ..write('genre: $genre, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('year: $year, ')
          ..write('durationMs: $durationMs, ')
          ..write('bitrate: $bitrate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('bitDepth: $bitDepth, ')
          ..write('channels: $channels, ')
          ..write('format: $format, ')
          ..write('fileSize: $fileSize, ')
          ..write('mimeType: $mimeType, ')
          ..write('driveModifiedAt: $driveModifiedAt, ')
          ..write('driveMd5Checksum: $driveMd5Checksum, ')
          ..write('localPath: $localPath, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('embeddedArtworkPath: $embeddedArtworkPath, ')
          ..write('sidecarFingerprint: $sidecarFingerprint, ')
          ..write('isCached: $isCached, ')
          ..write('isPinnedOffline: $isPinnedOffline, ')
          ..write('rawMetadataJson: $rawMetadataJson, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TrackSourcesTable extends TrackSources
    with TableInfo<$TrackSourcesTable, TrackSource> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TrackSourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tracks (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [sourceId, trackId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'track_sources';
  @override
  VerificationContext validateIntegrity(
    Insertable<TrackSource> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {sourceId, trackId};
  @override
  TrackSource map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TrackSource(
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
    );
  }

  @override
  $TrackSourcesTable createAlias(String alias) {
    return $TrackSourcesTable(attachedDatabase, alias);
  }
}

class TrackSource extends DataClass implements Insertable<TrackSource> {
  final String sourceId;
  final String trackId;
  const TrackSource({required this.sourceId, required this.trackId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source_id'] = Variable<String>(sourceId);
    map['track_id'] = Variable<String>(trackId);
    return map;
  }

  TrackSourcesCompanion toCompanion(bool nullToAbsent) {
    return TrackSourcesCompanion(
      sourceId: Value(sourceId),
      trackId: Value(trackId),
    );
  }

  factory TrackSource.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TrackSource(
      sourceId: serializer.fromJson<String>(json['sourceId']),
      trackId: serializer.fromJson<String>(json['trackId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'sourceId': serializer.toJson<String>(sourceId),
      'trackId': serializer.toJson<String>(trackId),
    };
  }

  TrackSource copyWith({String? sourceId, String? trackId}) => TrackSource(
    sourceId: sourceId ?? this.sourceId,
    trackId: trackId ?? this.trackId,
  );
  TrackSource copyWithCompanion(TrackSourcesCompanion data) {
    return TrackSource(
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TrackSource(')
          ..write('sourceId: $sourceId, ')
          ..write('trackId: $trackId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(sourceId, trackId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TrackSource &&
          other.sourceId == this.sourceId &&
          other.trackId == this.trackId);
}

class TrackSourcesCompanion extends UpdateCompanion<TrackSource> {
  final Value<String> sourceId;
  final Value<String> trackId;
  final Value<int> rowid;
  const TrackSourcesCompanion({
    this.sourceId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TrackSourcesCompanion.insert({
    required String sourceId,
    required String trackId,
    this.rowid = const Value.absent(),
  }) : sourceId = Value(sourceId),
       trackId = Value(trackId);
  static Insertable<TrackSource> custom({
    Expression<String>? sourceId,
    Expression<String>? trackId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (sourceId != null) 'source_id': sourceId,
      if (trackId != null) 'track_id': trackId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TrackSourcesCompanion copyWith({
    Value<String>? sourceId,
    Value<String>? trackId,
    Value<int>? rowid,
  }) {
    return TrackSourcesCompanion(
      sourceId: sourceId ?? this.sourceId,
      trackId: trackId ?? this.trackId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TrackSourcesCompanion(')
          ..write('sourceId: $sourceId, ')
          ..write('trackId: $trackId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistsTable extends Playlists
    with TableInfo<$PlaylistsTable, PlaylistRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkPathMeta = const VerificationMeta(
    'artworkPath',
  );
  @override
  late final GeneratedColumn<String> artworkPath = GeneratedColumn<String>(
    'artwork_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _youtubePlaylistIdMeta = const VerificationMeta(
    'youtubePlaylistId',
  );
  @override
  late final GeneratedColumn<String> youtubePlaylistId =
      GeneratedColumn<String>(
        'youtube_playlist_id',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    description,
    artworkPath,
    youtubePlaylistId,
    trackCount,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaylistRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('artwork_path')) {
      context.handle(
        _artworkPathMeta,
        artworkPath.isAcceptableOrUnknown(
          data['artwork_path']!,
          _artworkPathMeta,
        ),
      );
    }
    if (data.containsKey('youtube_playlist_id')) {
      context.handle(
        _youtubePlaylistIdMeta,
        youtubePlaylistId.isAcceptableOrUnknown(
          data['youtube_playlist_id']!,
          _youtubePlaylistIdMeta,
        ),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlaylistRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaylistRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      artworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_path'],
      ),
      youtubePlaylistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}youtube_playlist_id'],
      ),
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlaylistsTable createAlias(String alias) {
    return $PlaylistsTable(attachedDatabase, alias);
  }
}

class PlaylistRow extends DataClass implements Insertable<PlaylistRow> {
  final String id;
  final String name;
  final String? description;
  final String? artworkPath;
  final String? youtubePlaylistId;
  final int trackCount;
  final DateTime createdAt;
  final DateTime updatedAt;
  const PlaylistRow({
    required this.id,
    required this.name,
    this.description,
    this.artworkPath,
    this.youtubePlaylistId,
    required this.trackCount,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || artworkPath != null) {
      map['artwork_path'] = Variable<String>(artworkPath);
    }
    if (!nullToAbsent || youtubePlaylistId != null) {
      map['youtube_playlist_id'] = Variable<String>(youtubePlaylistId);
    }
    map['track_count'] = Variable<int>(trackCount);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PlaylistsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistsCompanion(
      id: Value(id),
      name: Value(name),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      artworkPath: artworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkPath),
      youtubePlaylistId: youtubePlaylistId == null && nullToAbsent
          ? const Value.absent()
          : Value(youtubePlaylistId),
      trackCount: Value(trackCount),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory PlaylistRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaylistRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String?>(json['description']),
      artworkPath: serializer.fromJson<String?>(json['artworkPath']),
      youtubePlaylistId: serializer.fromJson<String?>(
        json['youtubePlaylistId'],
      ),
      trackCount: serializer.fromJson<int>(json['trackCount']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String?>(description),
      'artworkPath': serializer.toJson<String?>(artworkPath),
      'youtubePlaylistId': serializer.toJson<String?>(youtubePlaylistId),
      'trackCount': serializer.toJson<int>(trackCount),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PlaylistRow copyWith({
    String? id,
    String? name,
    Value<String?> description = const Value.absent(),
    Value<String?> artworkPath = const Value.absent(),
    Value<String?> youtubePlaylistId = const Value.absent(),
    int? trackCount,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => PlaylistRow(
    id: id ?? this.id,
    name: name ?? this.name,
    description: description.present ? description.value : this.description,
    artworkPath: artworkPath.present ? artworkPath.value : this.artworkPath,
    youtubePlaylistId: youtubePlaylistId.present
        ? youtubePlaylistId.value
        : this.youtubePlaylistId,
    trackCount: trackCount ?? this.trackCount,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PlaylistRow copyWithCompanion(PlaylistsCompanion data) {
    return PlaylistRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      description: data.description.present
          ? data.description.value
          : this.description,
      artworkPath: data.artworkPath.present
          ? data.artworkPath.value
          : this.artworkPath,
      youtubePlaylistId: data.youtubePlaylistId.present
          ? data.youtubePlaylistId.value
          : this.youtubePlaylistId,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('youtubePlaylistId: $youtubePlaylistId, ')
          ..write('trackCount: $trackCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    artworkPath,
    youtubePlaylistId,
    trackCount,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.description == this.description &&
          other.artworkPath == this.artworkPath &&
          other.youtubePlaylistId == this.youtubePlaylistId &&
          other.trackCount == this.trackCount &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class PlaylistsCompanion extends UpdateCompanion<PlaylistRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String?> description;
  final Value<String?> artworkPath;
  final Value<String?> youtubePlaylistId;
  final Value<int> trackCount;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PlaylistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.youtubePlaylistId = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistsCompanion.insert({
    required String id,
    required String name,
    this.description = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.youtubePlaylistId = const Value.absent(),
    this.trackCount = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<PlaylistRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? description,
    Expression<String>? artworkPath,
    Expression<String>? youtubePlaylistId,
    Expression<int>? trackCount,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (artworkPath != null) 'artwork_path': artworkPath,
      if (youtubePlaylistId != null) 'youtube_playlist_id': youtubePlaylistId,
      if (trackCount != null) 'track_count': trackCount,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String?>? description,
    Value<String?>? artworkPath,
    Value<String?>? youtubePlaylistId,
    Value<int>? trackCount,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PlaylistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      artworkPath: artworkPath ?? this.artworkPath,
      youtubePlaylistId: youtubePlaylistId ?? this.youtubePlaylistId,
      trackCount: trackCount ?? this.trackCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (artworkPath.present) {
      map['artwork_path'] = Variable<String>(artworkPath.value);
    }
    if (youtubePlaylistId.present) {
      map['youtube_playlist_id'] = Variable<String>(youtubePlaylistId.value);
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('youtubePlaylistId: $youtubePlaylistId, ')
          ..write('trackCount: $trackCount, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistTracksTable extends PlaylistTracks
    with TableInfo<$PlaylistTracksTable, PlaylistTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    playlistId,
    trackId,
    sortOrder,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaylistTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlaylistTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaylistTrack(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $PlaylistTracksTable createAlias(String alias) {
    return $PlaylistTracksTable(attachedDatabase, alias);
  }
}

class PlaylistTrack extends DataClass implements Insertable<PlaylistTrack> {
  final String id;
  final String playlistId;
  final String trackId;
  final int sortOrder;
  final DateTime addedAt;
  const PlaylistTrack({
    required this.id,
    required this.playlistId,
    required this.trackId,
    required this.sortOrder,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['playlist_id'] = Variable<String>(playlistId);
    map['track_id'] = Variable<String>(trackId);
    map['sort_order'] = Variable<int>(sortOrder);
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  PlaylistTracksCompanion toCompanion(bool nullToAbsent) {
    return PlaylistTracksCompanion(
      id: Value(id),
      playlistId: Value(playlistId),
      trackId: Value(trackId),
      sortOrder: Value(sortOrder),
      addedAt: Value(addedAt),
    );
  }

  factory PlaylistTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaylistTrack(
      id: serializer.fromJson<String>(json['id']),
      playlistId: serializer.fromJson<String>(json['playlistId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'playlistId': serializer.toJson<String>(playlistId),
      'trackId': serializer.toJson<String>(trackId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  PlaylistTrack copyWith({
    String? id,
    String? playlistId,
    String? trackId,
    int? sortOrder,
    DateTime? addedAt,
  }) => PlaylistTrack(
    id: id ?? this.id,
    playlistId: playlistId ?? this.playlistId,
    trackId: trackId ?? this.trackId,
    sortOrder: sortOrder ?? this.sortOrder,
    addedAt: addedAt ?? this.addedAt,
  );
  PlaylistTrack copyWithCompanion(PlaylistTracksCompanion data) {
    return PlaylistTrack(
      id: data.id.present ? data.id.value : this.id,
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistTrack(')
          ..write('id: $id, ')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, playlistId, trackId, sortOrder, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaylistTrack &&
          other.id == this.id &&
          other.playlistId == this.playlistId &&
          other.trackId == this.trackId &&
          other.sortOrder == this.sortOrder &&
          other.addedAt == this.addedAt);
}

class PlaylistTracksCompanion extends UpdateCompanion<PlaylistTrack> {
  final Value<String> id;
  final Value<String> playlistId;
  final Value<String> trackId;
  final Value<int> sortOrder;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const PlaylistTracksCompanion({
    this.id = const Value.absent(),
    this.playlistId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistTracksCompanion.insert({
    required String id,
    required String playlistId,
    required String trackId,
    required int sortOrder,
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       playlistId = Value(playlistId),
       trackId = Value(trackId),
       sortOrder = Value(sortOrder),
       addedAt = Value(addedAt);
  static Insertable<PlaylistTrack> custom({
    Expression<String>? id,
    Expression<String>? playlistId,
    Expression<String>? trackId,
    Expression<int>? sortOrder,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (playlistId != null) 'playlist_id': playlistId,
      if (trackId != null) 'track_id': trackId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistTracksCompanion copyWith({
    Value<String>? id,
    Value<String>? playlistId,
    Value<String>? trackId,
    Value<int>? sortOrder,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return PlaylistTracksCompanion(
      id: id ?? this.id,
      playlistId: playlistId ?? this.playlistId,
      trackId: trackId ?? this.trackId,
      sortOrder: sortOrder ?? this.sortOrder,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistTracksCompanion(')
          ..write('id: $id, ')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FavoritesTable extends Favorites
    with TableInfo<$FavoritesTable, Favorite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, trackId, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorites';
  @override
  VerificationContext validateIntegrity(
    Insertable<Favorite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Favorite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Favorite(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $FavoritesTable createAlias(String alias) {
    return $FavoritesTable(attachedDatabase, alias);
  }
}

class Favorite extends DataClass implements Insertable<Favorite> {
  final String id;
  final String trackId;
  final DateTime addedAt;
  const Favorite({
    required this.id,
    required this.trackId,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  FavoritesCompanion toCompanion(bool nullToAbsent) {
    return FavoritesCompanion(
      id: Value(id),
      trackId: Value(trackId),
      addedAt: Value(addedAt),
    );
  }

  factory Favorite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Favorite(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  Favorite copyWith({String? id, String? trackId, DateTime? addedAt}) =>
      Favorite(
        id: id ?? this.id,
        trackId: trackId ?? this.trackId,
        addedAt: addedAt ?? this.addedAt,
      );
  Favorite copyWithCompanion(FavoritesCompanion data) {
    return Favorite(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Favorite(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, trackId, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Favorite &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.addedAt == this.addedAt);
}

class FavoritesCompanion extends UpdateCompanion<Favorite> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const FavoritesCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FavoritesCompanion.insert({
    required String id,
    required String trackId,
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       addedAt = Value(addedAt);
  static Insertable<Favorite> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FavoritesCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return FavoritesCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoritesCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlbumFavoritesTable extends AlbumFavorites
    with TableInfo<$AlbumFavoritesTable, AlbumFavoriteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlbumFavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _browseIdMeta = const VerificationMeta(
    'browseId',
  );
  @override
  late final GeneratedColumn<String> browseId = GeneratedColumn<String>(
    'browse_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkPathMeta = const VerificationMeta(
    'artworkPath',
  );
  @override
  late final GeneratedColumn<String> artworkPath = GeneratedColumn<String>(
    'artwork_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    source,
    albumId,
    browseId,
    title,
    artist,
    year,
    artworkPath,
    artworkUrl,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'album_favorites';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlbumFavoriteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    } else if (isInserting) {
      context.missing(_albumIdMeta);
    }
    if (data.containsKey('browse_id')) {
      context.handle(
        _browseIdMeta,
        browseId.isAcceptableOrUnknown(data['browse_id']!, _browseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_browseIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('artwork_path')) {
      context.handle(
        _artworkPathMeta,
        artworkPath.isAcceptableOrUnknown(
          data['artwork_path']!,
          _artworkPathMeta,
        ),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {source, albumId};
  @override
  AlbumFavoriteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlbumFavoriteRow(
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      )!,
      browseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}browse_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      artworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_path'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $AlbumFavoritesTable createAlias(String alias) {
    return $AlbumFavoritesTable(attachedDatabase, alias);
  }
}

class AlbumFavoriteRow extends DataClass
    implements Insertable<AlbumFavoriteRow> {
  final String source;
  final String albumId;
  final String browseId;
  final String title;
  final String? artist;
  final int? year;
  final String? artworkPath;
  final String? artworkUrl;
  final DateTime addedAt;
  const AlbumFavoriteRow({
    required this.source,
    required this.albumId,
    required this.browseId,
    required this.title,
    this.artist,
    this.year,
    this.artworkPath,
    this.artworkUrl,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['source'] = Variable<String>(source);
    map['album_id'] = Variable<String>(albumId);
    map['browse_id'] = Variable<String>(browseId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || artist != null) {
      map['artist'] = Variable<String>(artist);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    if (!nullToAbsent || artworkPath != null) {
      map['artwork_path'] = Variable<String>(artworkPath);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  AlbumFavoritesCompanion toCompanion(bool nullToAbsent) {
    return AlbumFavoritesCompanion(
      source: Value(source),
      albumId: Value(albumId),
      browseId: Value(browseId),
      title: Value(title),
      artist: artist == null && nullToAbsent
          ? const Value.absent()
          : Value(artist),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      artworkPath: artworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkPath),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      addedAt: Value(addedAt),
    );
  }

  factory AlbumFavoriteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlbumFavoriteRow(
      source: serializer.fromJson<String>(json['source']),
      albumId: serializer.fromJson<String>(json['albumId']),
      browseId: serializer.fromJson<String>(json['browseId']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String?>(json['artist']),
      year: serializer.fromJson<int?>(json['year']),
      artworkPath: serializer.fromJson<String?>(json['artworkPath']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'source': serializer.toJson<String>(source),
      'albumId': serializer.toJson<String>(albumId),
      'browseId': serializer.toJson<String>(browseId),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String?>(artist),
      'year': serializer.toJson<int?>(year),
      'artworkPath': serializer.toJson<String?>(artworkPath),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  AlbumFavoriteRow copyWith({
    String? source,
    String? albumId,
    String? browseId,
    String? title,
    Value<String?> artist = const Value.absent(),
    Value<int?> year = const Value.absent(),
    Value<String?> artworkPath = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    DateTime? addedAt,
  }) => AlbumFavoriteRow(
    source: source ?? this.source,
    albumId: albumId ?? this.albumId,
    browseId: browseId ?? this.browseId,
    title: title ?? this.title,
    artist: artist.present ? artist.value : this.artist,
    year: year.present ? year.value : this.year,
    artworkPath: artworkPath.present ? artworkPath.value : this.artworkPath,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    addedAt: addedAt ?? this.addedAt,
  );
  AlbumFavoriteRow copyWithCompanion(AlbumFavoritesCompanion data) {
    return AlbumFavoriteRow(
      source: data.source.present ? data.source.value : this.source,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      browseId: data.browseId.present ? data.browseId.value : this.browseId,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      year: data.year.present ? data.year.value : this.year,
      artworkPath: data.artworkPath.present
          ? data.artworkPath.value
          : this.artworkPath,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlbumFavoriteRow(')
          ..write('source: $source, ')
          ..write('albumId: $albumId, ')
          ..write('browseId: $browseId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('year: $year, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    source,
    albumId,
    browseId,
    title,
    artist,
    year,
    artworkPath,
    artworkUrl,
    addedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlbumFavoriteRow &&
          other.source == this.source &&
          other.albumId == this.albumId &&
          other.browseId == this.browseId &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.year == this.year &&
          other.artworkPath == this.artworkPath &&
          other.artworkUrl == this.artworkUrl &&
          other.addedAt == this.addedAt);
}

class AlbumFavoritesCompanion extends UpdateCompanion<AlbumFavoriteRow> {
  final Value<String> source;
  final Value<String> albumId;
  final Value<String> browseId;
  final Value<String> title;
  final Value<String?> artist;
  final Value<int?> year;
  final Value<String?> artworkPath;
  final Value<String?> artworkUrl;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const AlbumFavoritesCompanion({
    this.source = const Value.absent(),
    this.albumId = const Value.absent(),
    this.browseId = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.year = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AlbumFavoritesCompanion.insert({
    required String source,
    required String albumId,
    required String browseId,
    required String title,
    this.artist = const Value.absent(),
    this.year = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : source = Value(source),
       albumId = Value(albumId),
       browseId = Value(browseId),
       title = Value(title),
       addedAt = Value(addedAt);
  static Insertable<AlbumFavoriteRow> custom({
    Expression<String>? source,
    Expression<String>? albumId,
    Expression<String>? browseId,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<int>? year,
    Expression<String>? artworkPath,
    Expression<String>? artworkUrl,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (source != null) 'source': source,
      if (albumId != null) 'album_id': albumId,
      if (browseId != null) 'browse_id': browseId,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (year != null) 'year': year,
      if (artworkPath != null) 'artwork_path': artworkPath,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AlbumFavoritesCompanion copyWith({
    Value<String>? source,
    Value<String>? albumId,
    Value<String>? browseId,
    Value<String>? title,
    Value<String?>? artist,
    Value<int?>? year,
    Value<String?>? artworkPath,
    Value<String?>? artworkUrl,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return AlbumFavoritesCompanion(
      source: source ?? this.source,
      albumId: albumId ?? this.albumId,
      browseId: browseId ?? this.browseId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      year: year ?? this.year,
      artworkPath: artworkPath ?? this.artworkPath,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (browseId.present) {
      map['browse_id'] = Variable<String>(browseId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (artworkPath.present) {
      map['artwork_path'] = Variable<String>(artworkPath.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlbumFavoritesCompanion(')
          ..write('source: $source, ')
          ..write('albumId: $albumId, ')
          ..write('browseId: $browseId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('year: $year, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $YouTubeLibraryCollectionsTable extends YouTubeLibraryCollections
    with TableInfo<$YouTubeLibraryCollectionsTable, YouTubeLibraryCollection> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $YouTubeLibraryCollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoryMeta = const VerificationMeta(
    'category',
  );
  @override
  late final GeneratedColumn<String> category = GeneratedColumn<String>(
    'category',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _browseIdMeta = const VerificationMeta(
    'browseId',
  );
  @override
  late final GeneratedColumn<String> browseId = GeneratedColumn<String>(
    'browse_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumPlaylistIdMeta = const VerificationMeta(
    'albumPlaylistId',
  );
  @override
  late final GeneratedColumn<String> albumPlaylistId = GeneratedColumn<String>(
    'album_playlist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subtitleMeta = const VerificationMeta(
    'subtitle',
  );
  @override
  late final GeneratedColumn<String> subtitle = GeneratedColumn<String>(
    'subtitle',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    category,
    browseId,
    albumPlaylistId,
    title,
    subtitle,
    artworkUrl,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'you_tube_library_collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<YouTubeLibraryCollection> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('category')) {
      context.handle(
        _categoryMeta,
        category.isAcceptableOrUnknown(data['category']!, _categoryMeta),
      );
    } else if (isInserting) {
      context.missing(_categoryMeta);
    }
    if (data.containsKey('browse_id')) {
      context.handle(
        _browseIdMeta,
        browseId.isAcceptableOrUnknown(data['browse_id']!, _browseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_browseIdMeta);
    }
    if (data.containsKey('album_playlist_id')) {
      context.handle(
        _albumPlaylistIdMeta,
        albumPlaylistId.isAcceptableOrUnknown(
          data['album_playlist_id']!,
          _albumPlaylistIdMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('subtitle')) {
      context.handle(
        _subtitleMeta,
        subtitle.isAcceptableOrUnknown(data['subtitle']!, _subtitleMeta),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {category, browseId};
  @override
  YouTubeLibraryCollection map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return YouTubeLibraryCollection(
      category: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}category'],
      )!,
      browseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}browse_id'],
      )!,
      albumPlaylistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_playlist_id'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      subtitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $YouTubeLibraryCollectionsTable createAlias(String alias) {
    return $YouTubeLibraryCollectionsTable(attachedDatabase, alias);
  }
}

class YouTubeLibraryCollection extends DataClass
    implements Insertable<YouTubeLibraryCollection> {
  final String category;
  final String browseId;
  final String? albumPlaylistId;
  final String title;
  final String? subtitle;
  final String? artworkUrl;
  final DateTime addedAt;
  const YouTubeLibraryCollection({
    required this.category,
    required this.browseId,
    this.albumPlaylistId,
    required this.title,
    this.subtitle,
    this.artworkUrl,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['category'] = Variable<String>(category);
    map['browse_id'] = Variable<String>(browseId);
    if (!nullToAbsent || albumPlaylistId != null) {
      map['album_playlist_id'] = Variable<String>(albumPlaylistId);
    }
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || subtitle != null) {
      map['subtitle'] = Variable<String>(subtitle);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  YouTubeLibraryCollectionsCompanion toCompanion(bool nullToAbsent) {
    return YouTubeLibraryCollectionsCompanion(
      category: Value(category),
      browseId: Value(browseId),
      albumPlaylistId: albumPlaylistId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumPlaylistId),
      title: Value(title),
      subtitle: subtitle == null && nullToAbsent
          ? const Value.absent()
          : Value(subtitle),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      addedAt: Value(addedAt),
    );
  }

  factory YouTubeLibraryCollection.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return YouTubeLibraryCollection(
      category: serializer.fromJson<String>(json['category']),
      browseId: serializer.fromJson<String>(json['browseId']),
      albumPlaylistId: serializer.fromJson<String?>(json['albumPlaylistId']),
      title: serializer.fromJson<String>(json['title']),
      subtitle: serializer.fromJson<String?>(json['subtitle']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'category': serializer.toJson<String>(category),
      'browseId': serializer.toJson<String>(browseId),
      'albumPlaylistId': serializer.toJson<String?>(albumPlaylistId),
      'title': serializer.toJson<String>(title),
      'subtitle': serializer.toJson<String?>(subtitle),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  YouTubeLibraryCollection copyWith({
    String? category,
    String? browseId,
    Value<String?> albumPlaylistId = const Value.absent(),
    String? title,
    Value<String?> subtitle = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    DateTime? addedAt,
  }) => YouTubeLibraryCollection(
    category: category ?? this.category,
    browseId: browseId ?? this.browseId,
    albumPlaylistId: albumPlaylistId.present
        ? albumPlaylistId.value
        : this.albumPlaylistId,
    title: title ?? this.title,
    subtitle: subtitle.present ? subtitle.value : this.subtitle,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    addedAt: addedAt ?? this.addedAt,
  );
  YouTubeLibraryCollection copyWithCompanion(
    YouTubeLibraryCollectionsCompanion data,
  ) {
    return YouTubeLibraryCollection(
      category: data.category.present ? data.category.value : this.category,
      browseId: data.browseId.present ? data.browseId.value : this.browseId,
      albumPlaylistId: data.albumPlaylistId.present
          ? data.albumPlaylistId.value
          : this.albumPlaylistId,
      title: data.title.present ? data.title.value : this.title,
      subtitle: data.subtitle.present ? data.subtitle.value : this.subtitle,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('YouTubeLibraryCollection(')
          ..write('category: $category, ')
          ..write('browseId: $browseId, ')
          ..write('albumPlaylistId: $albumPlaylistId, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    category,
    browseId,
    albumPlaylistId,
    title,
    subtitle,
    artworkUrl,
    addedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is YouTubeLibraryCollection &&
          other.category == this.category &&
          other.browseId == this.browseId &&
          other.albumPlaylistId == this.albumPlaylistId &&
          other.title == this.title &&
          other.subtitle == this.subtitle &&
          other.artworkUrl == this.artworkUrl &&
          other.addedAt == this.addedAt);
}

class YouTubeLibraryCollectionsCompanion
    extends UpdateCompanion<YouTubeLibraryCollection> {
  final Value<String> category;
  final Value<String> browseId;
  final Value<String?> albumPlaylistId;
  final Value<String> title;
  final Value<String?> subtitle;
  final Value<String?> artworkUrl;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const YouTubeLibraryCollectionsCompanion({
    this.category = const Value.absent(),
    this.browseId = const Value.absent(),
    this.albumPlaylistId = const Value.absent(),
    this.title = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  YouTubeLibraryCollectionsCompanion.insert({
    required String category,
    required String browseId,
    this.albumPlaylistId = const Value.absent(),
    required String title,
    this.subtitle = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : category = Value(category),
       browseId = Value(browseId),
       title = Value(title),
       addedAt = Value(addedAt);
  static Insertable<YouTubeLibraryCollection> custom({
    Expression<String>? category,
    Expression<String>? browseId,
    Expression<String>? albumPlaylistId,
    Expression<String>? title,
    Expression<String>? subtitle,
    Expression<String>? artworkUrl,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (category != null) 'category': category,
      if (browseId != null) 'browse_id': browseId,
      if (albumPlaylistId != null) 'album_playlist_id': albumPlaylistId,
      if (title != null) 'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  YouTubeLibraryCollectionsCompanion copyWith({
    Value<String>? category,
    Value<String>? browseId,
    Value<String?>? albumPlaylistId,
    Value<String>? title,
    Value<String?>? subtitle,
    Value<String?>? artworkUrl,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return YouTubeLibraryCollectionsCompanion(
      category: category ?? this.category,
      browseId: browseId ?? this.browseId,
      albumPlaylistId: albumPlaylistId ?? this.albumPlaylistId,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (category.present) {
      map['category'] = Variable<String>(category.value);
    }
    if (browseId.present) {
      map['browse_id'] = Variable<String>(browseId.value);
    }
    if (albumPlaylistId.present) {
      map['album_playlist_id'] = Variable<String>(albumPlaylistId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (subtitle.present) {
      map['subtitle'] = Variable<String>(subtitle.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('YouTubeLibraryCollectionsCompanion(')
          ..write('category: $category, ')
          ..write('browseId: $browseId, ')
          ..write('albumPlaylistId: $albumPlaylistId, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecentlyPlayedTable extends RecentlyPlayed
    with TableInfo<$RecentlyPlayedTable, RecentlyPlayedData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecentlyPlayedTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedAtMeta = const VerificationMeta(
    'playedAt',
  );
  @override
  late final GeneratedColumn<DateTime> playedAt = GeneratedColumn<DateTime>(
    'played_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playbackDurationMsMeta =
      const VerificationMeta('playbackDurationMs');
  @override
  late final GeneratedColumn<int> playbackDurationMs = GeneratedColumn<int>(
    'playback_duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    playedAt,
    playbackDurationMs,
    completed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recently_played';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecentlyPlayedData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('played_at')) {
      context.handle(
        _playedAtMeta,
        playedAt.isAcceptableOrUnknown(data['played_at']!, _playedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_playedAtMeta);
    }
    if (data.containsKey('playback_duration_ms')) {
      context.handle(
        _playbackDurationMsMeta,
        playbackDurationMs.isAcceptableOrUnknown(
          data['playback_duration_ms']!,
          _playbackDurationMsMeta,
        ),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RecentlyPlayedData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecentlyPlayedData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      playedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}played_at'],
      )!,
      playbackDurationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}playback_duration_ms'],
      )!,
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
    );
  }

  @override
  $RecentlyPlayedTable createAlias(String alias) {
    return $RecentlyPlayedTable(attachedDatabase, alias);
  }
}

class RecentlyPlayedData extends DataClass
    implements Insertable<RecentlyPlayedData> {
  final String id;
  final String trackId;
  final DateTime playedAt;
  final int playbackDurationMs;
  final bool completed;
  const RecentlyPlayedData({
    required this.id,
    required this.trackId,
    required this.playedAt,
    required this.playbackDurationMs,
    required this.completed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['played_at'] = Variable<DateTime>(playedAt);
    map['playback_duration_ms'] = Variable<int>(playbackDurationMs);
    map['completed'] = Variable<bool>(completed);
    return map;
  }

  RecentlyPlayedCompanion toCompanion(bool nullToAbsent) {
    return RecentlyPlayedCompanion(
      id: Value(id),
      trackId: Value(trackId),
      playedAt: Value(playedAt),
      playbackDurationMs: Value(playbackDurationMs),
      completed: Value(completed),
    );
  }

  factory RecentlyPlayedData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecentlyPlayedData(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      playedAt: serializer.fromJson<DateTime>(json['playedAt']),
      playbackDurationMs: serializer.fromJson<int>(json['playbackDurationMs']),
      completed: serializer.fromJson<bool>(json['completed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'playedAt': serializer.toJson<DateTime>(playedAt),
      'playbackDurationMs': serializer.toJson<int>(playbackDurationMs),
      'completed': serializer.toJson<bool>(completed),
    };
  }

  RecentlyPlayedData copyWith({
    String? id,
    String? trackId,
    DateTime? playedAt,
    int? playbackDurationMs,
    bool? completed,
  }) => RecentlyPlayedData(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    playedAt: playedAt ?? this.playedAt,
    playbackDurationMs: playbackDurationMs ?? this.playbackDurationMs,
    completed: completed ?? this.completed,
  );
  RecentlyPlayedData copyWithCompanion(RecentlyPlayedCompanion data) {
    return RecentlyPlayedData(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      playedAt: data.playedAt.present ? data.playedAt.value : this.playedAt,
      playbackDurationMs: data.playbackDurationMs.present
          ? data.playbackDurationMs.value
          : this.playbackDurationMs,
      completed: data.completed.present ? data.completed.value : this.completed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecentlyPlayedData(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('playedAt: $playedAt, ')
          ..write('playbackDurationMs: $playbackDurationMs, ')
          ..write('completed: $completed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, trackId, playedAt, playbackDurationMs, completed);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecentlyPlayedData &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.playedAt == this.playedAt &&
          other.playbackDurationMs == this.playbackDurationMs &&
          other.completed == this.completed);
}

class RecentlyPlayedCompanion extends UpdateCompanion<RecentlyPlayedData> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<DateTime> playedAt;
  final Value<int> playbackDurationMs;
  final Value<bool> completed;
  final Value<int> rowid;
  const RecentlyPlayedCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.playedAt = const Value.absent(),
    this.playbackDurationMs = const Value.absent(),
    this.completed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecentlyPlayedCompanion.insert({
    required String id,
    required String trackId,
    required DateTime playedAt,
    this.playbackDurationMs = const Value.absent(),
    this.completed = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       playedAt = Value(playedAt);
  static Insertable<RecentlyPlayedData> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<DateTime>? playedAt,
    Expression<int>? playbackDurationMs,
    Expression<bool>? completed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (playedAt != null) 'played_at': playedAt,
      if (playbackDurationMs != null)
        'playback_duration_ms': playbackDurationMs,
      if (completed != null) 'completed': completed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecentlyPlayedCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<DateTime>? playedAt,
    Value<int>? playbackDurationMs,
    Value<bool>? completed,
    Value<int>? rowid,
  }) {
    return RecentlyPlayedCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      playedAt: playedAt ?? this.playedAt,
      playbackDurationMs: playbackDurationMs ?? this.playbackDurationMs,
      completed: completed ?? this.completed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (playedAt.present) {
      map['played_at'] = Variable<DateTime>(playedAt.value);
    }
    if (playbackDurationMs.present) {
      map['playback_duration_ms'] = Variable<int>(playbackDurationMs.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecentlyPlayedCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('playedAt: $playedAt, ')
          ..write('playbackDurationMs: $playbackDurationMs, ')
          ..write('completed: $completed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaybackQueueTable extends PlaybackQueue
    with TableInfo<$PlaybackQueueTable, PlaybackQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaybackQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, trackId, sortOrder, addedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playback_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaybackQueueData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlaybackQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaybackQueueData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $PlaybackQueueTable createAlias(String alias) {
    return $PlaybackQueueTable(attachedDatabase, alias);
  }
}

class PlaybackQueueData extends DataClass
    implements Insertable<PlaybackQueueData> {
  final String id;
  final String trackId;
  final int sortOrder;
  final DateTime addedAt;
  const PlaybackQueueData({
    required this.id,
    required this.trackId,
    required this.sortOrder,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['sort_order'] = Variable<int>(sortOrder);
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  PlaybackQueueCompanion toCompanion(bool nullToAbsent) {
    return PlaybackQueueCompanion(
      id: Value(id),
      trackId: Value(trackId),
      sortOrder: Value(sortOrder),
      addedAt: Value(addedAt),
    );
  }

  factory PlaybackQueueData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaybackQueueData(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  PlaybackQueueData copyWith({
    String? id,
    String? trackId,
    int? sortOrder,
    DateTime? addedAt,
  }) => PlaybackQueueData(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    sortOrder: sortOrder ?? this.sortOrder,
    addedAt: addedAt ?? this.addedAt,
  );
  PlaybackQueueData copyWithCompanion(PlaybackQueueCompanion data) {
    return PlaybackQueueData(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackQueueData(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, trackId, sortOrder, addedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaybackQueueData &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.sortOrder == this.sortOrder &&
          other.addedAt == this.addedAt);
}

class PlaybackQueueCompanion extends UpdateCompanion<PlaybackQueueData> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<int> sortOrder;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const PlaybackQueueCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaybackQueueCompanion.insert({
    required String id,
    required String trackId,
    required int sortOrder,
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       sortOrder = Value(sortOrder),
       addedAt = Value(addedAt);
  static Insertable<PlaybackQueueData> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<int>? sortOrder,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaybackQueueCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<int>? sortOrder,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return PlaybackQueueCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      sortOrder: sortOrder ?? this.sortOrder,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackQueueCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CacheEntriesTable extends CacheEntries
    with TableInfo<$CacheEntriesTable, CacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CacheEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _driveFileIdMeta = const VerificationMeta(
    'driveFileId',
  );
  @override
  late final GeneratedColumn<String> driveFileId = GeneratedColumn<String>(
    'drive_file_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileSizeMeta = const VerificationMeta(
    'fileSize',
  );
  @override
  late final GeneratedColumn<int> fileSize = GeneratedColumn<int>(
    'file_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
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
  static const VerificationMeta _isPinnedOfflineMeta = const VerificationMeta(
    'isPinnedOffline',
  );
  @override
  late final GeneratedColumn<bool> isPinnedOffline = GeneratedColumn<bool>(
    'is_pinned_offline',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_pinned_offline" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _downloadedAtMeta = const VerificationMeta(
    'downloadedAt',
  );
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
    'downloaded_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastAccessedAtMeta = const VerificationMeta(
    'lastAccessedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastAccessedAt =
      GeneratedColumn<DateTime>(
        'last_accessed_at',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _checksumMeta = const VerificationMeta(
    'checksum',
  );
  @override
  late final GeneratedColumn<String> checksum = GeneratedColumn<String>(
    'checksum',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _driveVersionMeta = const VerificationMeta(
    'driveVersion',
  );
  @override
  late final GeneratedColumn<String> driveVersion = GeneratedColumn<String>(
    'drive_version',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    driveFileId,
    localPath,
    fileSize,
    state,
    isPinnedOffline,
    downloadedAt,
    lastAccessedAt,
    checksum,
    driveVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cache_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<CacheEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('drive_file_id')) {
      context.handle(
        _driveFileIdMeta,
        driveFileId.isAcceptableOrUnknown(
          data['drive_file_id']!,
          _driveFileIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_driveFileIdMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    } else if (isInserting) {
      context.missing(_localPathMeta);
    }
    if (data.containsKey('file_size')) {
      context.handle(
        _fileSizeMeta,
        fileSize.isAcceptableOrUnknown(data['file_size']!, _fileSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_fileSizeMeta);
    }
    if (data.containsKey('state')) {
      context.handle(
        _stateMeta,
        state.isAcceptableOrUnknown(data['state']!, _stateMeta),
      );
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('is_pinned_offline')) {
      context.handle(
        _isPinnedOfflineMeta,
        isPinnedOffline.isAcceptableOrUnknown(
          data['is_pinned_offline']!,
          _isPinnedOfflineMeta,
        ),
      );
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
        _downloadedAtMeta,
        downloadedAt.isAcceptableOrUnknown(
          data['downloaded_at']!,
          _downloadedAtMeta,
        ),
      );
    }
    if (data.containsKey('last_accessed_at')) {
      context.handle(
        _lastAccessedAtMeta,
        lastAccessedAt.isAcceptableOrUnknown(
          data['last_accessed_at']!,
          _lastAccessedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_lastAccessedAtMeta);
    }
    if (data.containsKey('checksum')) {
      context.handle(
        _checksumMeta,
        checksum.isAcceptableOrUnknown(data['checksum']!, _checksumMeta),
      );
    }
    if (data.containsKey('drive_version')) {
      context.handle(
        _driveVersionMeta,
        driveVersion.isAcceptableOrUnknown(
          data['drive_version']!,
          _driveVersionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CacheEntry(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      driveFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_file_id'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
      fileSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size'],
      )!,
      state: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}state'],
      )!,
      isPinnedOffline: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_pinned_offline'],
      )!,
      downloadedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}downloaded_at'],
      ),
      lastAccessedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_accessed_at'],
      )!,
      checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}checksum'],
      ),
      driveVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_version'],
      ),
    );
  }

  @override
  $CacheEntriesTable createAlias(String alias) {
    return $CacheEntriesTable(attachedDatabase, alias);
  }
}

class CacheEntry extends DataClass implements Insertable<CacheEntry> {
  final String id;
  final String trackId;
  final String driveFileId;
  final String localPath;
  final int fileSize;
  final String state;
  final bool isPinnedOffline;
  final DateTime? downloadedAt;
  final DateTime lastAccessedAt;
  final String? checksum;
  final String? driveVersion;
  const CacheEntry({
    required this.id,
    required this.trackId,
    required this.driveFileId,
    required this.localPath,
    required this.fileSize,
    required this.state,
    required this.isPinnedOffline,
    this.downloadedAt,
    required this.lastAccessedAt,
    this.checksum,
    this.driveVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['drive_file_id'] = Variable<String>(driveFileId);
    map['local_path'] = Variable<String>(localPath);
    map['file_size'] = Variable<int>(fileSize);
    map['state'] = Variable<String>(state);
    map['is_pinned_offline'] = Variable<bool>(isPinnedOffline);
    if (!nullToAbsent || downloadedAt != null) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    }
    map['last_accessed_at'] = Variable<DateTime>(lastAccessedAt);
    if (!nullToAbsent || checksum != null) {
      map['checksum'] = Variable<String>(checksum);
    }
    if (!nullToAbsent || driveVersion != null) {
      map['drive_version'] = Variable<String>(driveVersion);
    }
    return map;
  }

  CacheEntriesCompanion toCompanion(bool nullToAbsent) {
    return CacheEntriesCompanion(
      id: Value(id),
      trackId: Value(trackId),
      driveFileId: Value(driveFileId),
      localPath: Value(localPath),
      fileSize: Value(fileSize),
      state: Value(state),
      isPinnedOffline: Value(isPinnedOffline),
      downloadedAt: downloadedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(downloadedAt),
      lastAccessedAt: Value(lastAccessedAt),
      checksum: checksum == null && nullToAbsent
          ? const Value.absent()
          : Value(checksum),
      driveVersion: driveVersion == null && nullToAbsent
          ? const Value.absent()
          : Value(driveVersion),
    );
  }

  factory CacheEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CacheEntry(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      driveFileId: serializer.fromJson<String>(json['driveFileId']),
      localPath: serializer.fromJson<String>(json['localPath']),
      fileSize: serializer.fromJson<int>(json['fileSize']),
      state: serializer.fromJson<String>(json['state']),
      isPinnedOffline: serializer.fromJson<bool>(json['isPinnedOffline']),
      downloadedAt: serializer.fromJson<DateTime?>(json['downloadedAt']),
      lastAccessedAt: serializer.fromJson<DateTime>(json['lastAccessedAt']),
      checksum: serializer.fromJson<String?>(json['checksum']),
      driveVersion: serializer.fromJson<String?>(json['driveVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'driveFileId': serializer.toJson<String>(driveFileId),
      'localPath': serializer.toJson<String>(localPath),
      'fileSize': serializer.toJson<int>(fileSize),
      'state': serializer.toJson<String>(state),
      'isPinnedOffline': serializer.toJson<bool>(isPinnedOffline),
      'downloadedAt': serializer.toJson<DateTime?>(downloadedAt),
      'lastAccessedAt': serializer.toJson<DateTime>(lastAccessedAt),
      'checksum': serializer.toJson<String?>(checksum),
      'driveVersion': serializer.toJson<String?>(driveVersion),
    };
  }

  CacheEntry copyWith({
    String? id,
    String? trackId,
    String? driveFileId,
    String? localPath,
    int? fileSize,
    String? state,
    bool? isPinnedOffline,
    Value<DateTime?> downloadedAt = const Value.absent(),
    DateTime? lastAccessedAt,
    Value<String?> checksum = const Value.absent(),
    Value<String?> driveVersion = const Value.absent(),
  }) => CacheEntry(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    driveFileId: driveFileId ?? this.driveFileId,
    localPath: localPath ?? this.localPath,
    fileSize: fileSize ?? this.fileSize,
    state: state ?? this.state,
    isPinnedOffline: isPinnedOffline ?? this.isPinnedOffline,
    downloadedAt: downloadedAt.present ? downloadedAt.value : this.downloadedAt,
    lastAccessedAt: lastAccessedAt ?? this.lastAccessedAt,
    checksum: checksum.present ? checksum.value : this.checksum,
    driveVersion: driveVersion.present ? driveVersion.value : this.driveVersion,
  );
  CacheEntry copyWithCompanion(CacheEntriesCompanion data) {
    return CacheEntry(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      driveFileId: data.driveFileId.present
          ? data.driveFileId.value
          : this.driveFileId,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      fileSize: data.fileSize.present ? data.fileSize.value : this.fileSize,
      state: data.state.present ? data.state.value : this.state,
      isPinnedOffline: data.isPinnedOffline.present
          ? data.isPinnedOffline.value
          : this.isPinnedOffline,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
      lastAccessedAt: data.lastAccessedAt.present
          ? data.lastAccessedAt.value
          : this.lastAccessedAt,
      checksum: data.checksum.present ? data.checksum.value : this.checksum,
      driveVersion: data.driveVersion.present
          ? data.driveVersion.value
          : this.driveVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CacheEntry(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('localPath: $localPath, ')
          ..write('fileSize: $fileSize, ')
          ..write('state: $state, ')
          ..write('isPinnedOffline: $isPinnedOffline, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('lastAccessedAt: $lastAccessedAt, ')
          ..write('checksum: $checksum, ')
          ..write('driveVersion: $driveVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    driveFileId,
    localPath,
    fileSize,
    state,
    isPinnedOffline,
    downloadedAt,
    lastAccessedAt,
    checksum,
    driveVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CacheEntry &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.driveFileId == this.driveFileId &&
          other.localPath == this.localPath &&
          other.fileSize == this.fileSize &&
          other.state == this.state &&
          other.isPinnedOffline == this.isPinnedOffline &&
          other.downloadedAt == this.downloadedAt &&
          other.lastAccessedAt == this.lastAccessedAt &&
          other.checksum == this.checksum &&
          other.driveVersion == this.driveVersion);
}

class CacheEntriesCompanion extends UpdateCompanion<CacheEntry> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<String> driveFileId;
  final Value<String> localPath;
  final Value<int> fileSize;
  final Value<String> state;
  final Value<bool> isPinnedOffline;
  final Value<DateTime?> downloadedAt;
  final Value<DateTime> lastAccessedAt;
  final Value<String?> checksum;
  final Value<String?> driveVersion;
  final Value<int> rowid;
  const CacheEntriesCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.localPath = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.state = const Value.absent(),
    this.isPinnedOffline = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.lastAccessedAt = const Value.absent(),
    this.checksum = const Value.absent(),
    this.driveVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CacheEntriesCompanion.insert({
    required String id,
    required String trackId,
    required String driveFileId,
    required String localPath,
    required int fileSize,
    required String state,
    this.isPinnedOffline = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    required DateTime lastAccessedAt,
    this.checksum = const Value.absent(),
    this.driveVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       driveFileId = Value(driveFileId),
       localPath = Value(localPath),
       fileSize = Value(fileSize),
       state = Value(state),
       lastAccessedAt = Value(lastAccessedAt);
  static Insertable<CacheEntry> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<String>? driveFileId,
    Expression<String>? localPath,
    Expression<int>? fileSize,
    Expression<String>? state,
    Expression<bool>? isPinnedOffline,
    Expression<DateTime>? downloadedAt,
    Expression<DateTime>? lastAccessedAt,
    Expression<String>? checksum,
    Expression<String>? driveVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (driveFileId != null) 'drive_file_id': driveFileId,
      if (localPath != null) 'local_path': localPath,
      if (fileSize != null) 'file_size': fileSize,
      if (state != null) 'state': state,
      if (isPinnedOffline != null) 'is_pinned_offline': isPinnedOffline,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (lastAccessedAt != null) 'last_accessed_at': lastAccessedAt,
      if (checksum != null) 'checksum': checksum,
      if (driveVersion != null) 'drive_version': driveVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CacheEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<String>? driveFileId,
    Value<String>? localPath,
    Value<int>? fileSize,
    Value<String>? state,
    Value<bool>? isPinnedOffline,
    Value<DateTime?>? downloadedAt,
    Value<DateTime>? lastAccessedAt,
    Value<String?>? checksum,
    Value<String?>? driveVersion,
    Value<int>? rowid,
  }) {
    return CacheEntriesCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      driveFileId: driveFileId ?? this.driveFileId,
      localPath: localPath ?? this.localPath,
      fileSize: fileSize ?? this.fileSize,
      state: state ?? this.state,
      isPinnedOffline: isPinnedOffline ?? this.isPinnedOffline,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      lastAccessedAt: lastAccessedAt ?? this.lastAccessedAt,
      checksum: checksum ?? this.checksum,
      driveVersion: driveVersion ?? this.driveVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (driveFileId.present) {
      map['drive_file_id'] = Variable<String>(driveFileId.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (fileSize.present) {
      map['file_size'] = Variable<int>(fileSize.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (isPinnedOffline.present) {
      map['is_pinned_offline'] = Variable<bool>(isPinnedOffline.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    if (lastAccessedAt.present) {
      map['last_accessed_at'] = Variable<DateTime>(lastAccessedAt.value);
    }
    if (checksum.present) {
      map['checksum'] = Variable<String>(checksum.value);
    }
    if (driveVersion.present) {
      map['drive_version'] = Variable<String>(driveVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CacheEntriesCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('localPath: $localPath, ')
          ..write('fileSize: $fileSize, ')
          ..write('state: $state, ')
          ..write('isPinnedOffline: $isPinnedOffline, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('lastAccessedAt: $lastAccessedAt, ')
          ..write('checksum: $checksum, ')
          ..write('driveVersion: $driveVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadedCollectionsTable extends DownloadedCollections
    with TableInfo<$DownloadedCollectionsTable, DownloadedCollectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadedCollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isAlbumMeta = const VerificationMeta(
    'isAlbum',
  );
  @override
  late final GeneratedColumn<bool> isAlbum = GeneratedColumn<bool>(
    'is_album',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_album" IN (0, 1))',
    ),
  );
  static const VerificationMeta _albumSourceMeta = const VerificationMeta(
    'albumSource',
  );
  @override
  late final GeneratedColumn<String> albumSource = GeneratedColumn<String>(
    'album_source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumBrowseIdMeta = const VerificationMeta(
    'albumBrowseId',
  );
  @override
  late final GeneratedColumn<String> albumBrowseId = GeneratedColumn<String>(
    'album_browse_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkPathMeta = const VerificationMeta(
    'artworkPath',
  );
  @override
  late final GeneratedColumn<String> artworkPath = GeneratedColumn<String>(
    'artwork_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artworkUrlMeta = const VerificationMeta(
    'artworkUrl',
  );
  @override
  late final GeneratedColumn<String> artworkUrl = GeneratedColumn<String>(
    'artwork_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackIdsJsonMeta = const VerificationMeta(
    'trackIdsJson',
  );
  @override
  late final GeneratedColumn<String> trackIdsJson = GeneratedColumn<String>(
    'track_ids_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    title,
    isAlbum,
    albumSource,
    albumId,
    albumBrowseId,
    artist,
    year,
    artworkPath,
    artworkUrl,
    trackIdsJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloaded_collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadedCollectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('is_album')) {
      context.handle(
        _isAlbumMeta,
        isAlbum.isAcceptableOrUnknown(data['is_album']!, _isAlbumMeta),
      );
    } else if (isInserting) {
      context.missing(_isAlbumMeta);
    }
    if (data.containsKey('album_source')) {
      context.handle(
        _albumSourceMeta,
        albumSource.isAcceptableOrUnknown(
          data['album_source']!,
          _albumSourceMeta,
        ),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('album_browse_id')) {
      context.handle(
        _albumBrowseIdMeta,
        albumBrowseId.isAcceptableOrUnknown(
          data['album_browse_id']!,
          _albumBrowseIdMeta,
        ),
      );
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('artwork_path')) {
      context.handle(
        _artworkPathMeta,
        artworkPath.isAcceptableOrUnknown(
          data['artwork_path']!,
          _artworkPathMeta,
        ),
      );
    }
    if (data.containsKey('artwork_url')) {
      context.handle(
        _artworkUrlMeta,
        artworkUrl.isAcceptableOrUnknown(data['artwork_url']!, _artworkUrlMeta),
      );
    }
    if (data.containsKey('track_ids_json')) {
      context.handle(
        _trackIdsJsonMeta,
        trackIdsJson.isAcceptableOrUnknown(
          data['track_ids_json']!,
          _trackIdsJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_trackIdsJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DownloadedCollectionRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadedCollectionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      isAlbum: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_album'],
      )!,
      albumSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_source'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      albumBrowseId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_browse_id'],
      ),
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      artworkPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_path'],
      ),
      artworkUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_url'],
      ),
      trackIdsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_ids_json'],
      )!,
    );
  }

  @override
  $DownloadedCollectionsTable createAlias(String alias) {
    return $DownloadedCollectionsTable(attachedDatabase, alias);
  }
}

class DownloadedCollectionRow extends DataClass
    implements Insertable<DownloadedCollectionRow> {
  final String id;
  final String title;
  final bool isAlbum;
  final String? albumSource;
  final String? albumId;
  final String? albumBrowseId;
  final String? artist;
  final int? year;
  final String? artworkPath;
  final String? artworkUrl;
  final String trackIdsJson;
  const DownloadedCollectionRow({
    required this.id,
    required this.title,
    required this.isAlbum,
    this.albumSource,
    this.albumId,
    this.albumBrowseId,
    this.artist,
    this.year,
    this.artworkPath,
    this.artworkUrl,
    required this.trackIdsJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['title'] = Variable<String>(title);
    map['is_album'] = Variable<bool>(isAlbum);
    if (!nullToAbsent || albumSource != null) {
      map['album_source'] = Variable<String>(albumSource);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || albumBrowseId != null) {
      map['album_browse_id'] = Variable<String>(albumBrowseId);
    }
    if (!nullToAbsent || artist != null) {
      map['artist'] = Variable<String>(artist);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    if (!nullToAbsent || artworkPath != null) {
      map['artwork_path'] = Variable<String>(artworkPath);
    }
    if (!nullToAbsent || artworkUrl != null) {
      map['artwork_url'] = Variable<String>(artworkUrl);
    }
    map['track_ids_json'] = Variable<String>(trackIdsJson);
    return map;
  }

  DownloadedCollectionsCompanion toCompanion(bool nullToAbsent) {
    return DownloadedCollectionsCompanion(
      id: Value(id),
      title: Value(title),
      isAlbum: Value(isAlbum),
      albumSource: albumSource == null && nullToAbsent
          ? const Value.absent()
          : Value(albumSource),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      albumBrowseId: albumBrowseId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumBrowseId),
      artist: artist == null && nullToAbsent
          ? const Value.absent()
          : Value(artist),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      artworkPath: artworkPath == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkPath),
      artworkUrl: artworkUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(artworkUrl),
      trackIdsJson: Value(trackIdsJson),
    );
  }

  factory DownloadedCollectionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadedCollectionRow(
      id: serializer.fromJson<String>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      isAlbum: serializer.fromJson<bool>(json['isAlbum']),
      albumSource: serializer.fromJson<String?>(json['albumSource']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      albumBrowseId: serializer.fromJson<String?>(json['albumBrowseId']),
      artist: serializer.fromJson<String?>(json['artist']),
      year: serializer.fromJson<int?>(json['year']),
      artworkPath: serializer.fromJson<String?>(json['artworkPath']),
      artworkUrl: serializer.fromJson<String?>(json['artworkUrl']),
      trackIdsJson: serializer.fromJson<String>(json['trackIdsJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'title': serializer.toJson<String>(title),
      'isAlbum': serializer.toJson<bool>(isAlbum),
      'albumSource': serializer.toJson<String?>(albumSource),
      'albumId': serializer.toJson<String?>(albumId),
      'albumBrowseId': serializer.toJson<String?>(albumBrowseId),
      'artist': serializer.toJson<String?>(artist),
      'year': serializer.toJson<int?>(year),
      'artworkPath': serializer.toJson<String?>(artworkPath),
      'artworkUrl': serializer.toJson<String?>(artworkUrl),
      'trackIdsJson': serializer.toJson<String>(trackIdsJson),
    };
  }

  DownloadedCollectionRow copyWith({
    String? id,
    String? title,
    bool? isAlbum,
    Value<String?> albumSource = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<String?> albumBrowseId = const Value.absent(),
    Value<String?> artist = const Value.absent(),
    Value<int?> year = const Value.absent(),
    Value<String?> artworkPath = const Value.absent(),
    Value<String?> artworkUrl = const Value.absent(),
    String? trackIdsJson,
  }) => DownloadedCollectionRow(
    id: id ?? this.id,
    title: title ?? this.title,
    isAlbum: isAlbum ?? this.isAlbum,
    albumSource: albumSource.present ? albumSource.value : this.albumSource,
    albumId: albumId.present ? albumId.value : this.albumId,
    albumBrowseId: albumBrowseId.present
        ? albumBrowseId.value
        : this.albumBrowseId,
    artist: artist.present ? artist.value : this.artist,
    year: year.present ? year.value : this.year,
    artworkPath: artworkPath.present ? artworkPath.value : this.artworkPath,
    artworkUrl: artworkUrl.present ? artworkUrl.value : this.artworkUrl,
    trackIdsJson: trackIdsJson ?? this.trackIdsJson,
  );
  DownloadedCollectionRow copyWithCompanion(
    DownloadedCollectionsCompanion data,
  ) {
    return DownloadedCollectionRow(
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      isAlbum: data.isAlbum.present ? data.isAlbum.value : this.isAlbum,
      albumSource: data.albumSource.present
          ? data.albumSource.value
          : this.albumSource,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      albumBrowseId: data.albumBrowseId.present
          ? data.albumBrowseId.value
          : this.albumBrowseId,
      artist: data.artist.present ? data.artist.value : this.artist,
      year: data.year.present ? data.year.value : this.year,
      artworkPath: data.artworkPath.present
          ? data.artworkPath.value
          : this.artworkPath,
      artworkUrl: data.artworkUrl.present
          ? data.artworkUrl.value
          : this.artworkUrl,
      trackIdsJson: data.trackIdsJson.present
          ? data.trackIdsJson.value
          : this.trackIdsJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadedCollectionRow(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('isAlbum: $isAlbum, ')
          ..write('albumSource: $albumSource, ')
          ..write('albumId: $albumId, ')
          ..write('albumBrowseId: $albumBrowseId, ')
          ..write('artist: $artist, ')
          ..write('year: $year, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('trackIdsJson: $trackIdsJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    isAlbum,
    albumSource,
    albumId,
    albumBrowseId,
    artist,
    year,
    artworkPath,
    artworkUrl,
    trackIdsJson,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadedCollectionRow &&
          other.id == this.id &&
          other.title == this.title &&
          other.isAlbum == this.isAlbum &&
          other.albumSource == this.albumSource &&
          other.albumId == this.albumId &&
          other.albumBrowseId == this.albumBrowseId &&
          other.artist == this.artist &&
          other.year == this.year &&
          other.artworkPath == this.artworkPath &&
          other.artworkUrl == this.artworkUrl &&
          other.trackIdsJson == this.trackIdsJson);
}

class DownloadedCollectionsCompanion
    extends UpdateCompanion<DownloadedCollectionRow> {
  final Value<String> id;
  final Value<String> title;
  final Value<bool> isAlbum;
  final Value<String?> albumSource;
  final Value<String?> albumId;
  final Value<String?> albumBrowseId;
  final Value<String?> artist;
  final Value<int?> year;
  final Value<String?> artworkPath;
  final Value<String?> artworkUrl;
  final Value<String> trackIdsJson;
  final Value<int> rowid;
  const DownloadedCollectionsCompanion({
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.isAlbum = const Value.absent(),
    this.albumSource = const Value.absent(),
    this.albumId = const Value.absent(),
    this.albumBrowseId = const Value.absent(),
    this.artist = const Value.absent(),
    this.year = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    this.trackIdsJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadedCollectionsCompanion.insert({
    required String id,
    required String title,
    required bool isAlbum,
    this.albumSource = const Value.absent(),
    this.albumId = const Value.absent(),
    this.albumBrowseId = const Value.absent(),
    this.artist = const Value.absent(),
    this.year = const Value.absent(),
    this.artworkPath = const Value.absent(),
    this.artworkUrl = const Value.absent(),
    required String trackIdsJson,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       title = Value(title),
       isAlbum = Value(isAlbum),
       trackIdsJson = Value(trackIdsJson);
  static Insertable<DownloadedCollectionRow> custom({
    Expression<String>? id,
    Expression<String>? title,
    Expression<bool>? isAlbum,
    Expression<String>? albumSource,
    Expression<String>? albumId,
    Expression<String>? albumBrowseId,
    Expression<String>? artist,
    Expression<int>? year,
    Expression<String>? artworkPath,
    Expression<String>? artworkUrl,
    Expression<String>? trackIdsJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (isAlbum != null) 'is_album': isAlbum,
      if (albumSource != null) 'album_source': albumSource,
      if (albumId != null) 'album_id': albumId,
      if (albumBrowseId != null) 'album_browse_id': albumBrowseId,
      if (artist != null) 'artist': artist,
      if (year != null) 'year': year,
      if (artworkPath != null) 'artwork_path': artworkPath,
      if (artworkUrl != null) 'artwork_url': artworkUrl,
      if (trackIdsJson != null) 'track_ids_json': trackIdsJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadedCollectionsCompanion copyWith({
    Value<String>? id,
    Value<String>? title,
    Value<bool>? isAlbum,
    Value<String?>? albumSource,
    Value<String?>? albumId,
    Value<String?>? albumBrowseId,
    Value<String?>? artist,
    Value<int?>? year,
    Value<String?>? artworkPath,
    Value<String?>? artworkUrl,
    Value<String>? trackIdsJson,
    Value<int>? rowid,
  }) {
    return DownloadedCollectionsCompanion(
      id: id ?? this.id,
      title: title ?? this.title,
      isAlbum: isAlbum ?? this.isAlbum,
      albumSource: albumSource ?? this.albumSource,
      albumId: albumId ?? this.albumId,
      albumBrowseId: albumBrowseId ?? this.albumBrowseId,
      artist: artist ?? this.artist,
      year: year ?? this.year,
      artworkPath: artworkPath ?? this.artworkPath,
      artworkUrl: artworkUrl ?? this.artworkUrl,
      trackIdsJson: trackIdsJson ?? this.trackIdsJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (isAlbum.present) {
      map['is_album'] = Variable<bool>(isAlbum.value);
    }
    if (albumSource.present) {
      map['album_source'] = Variable<String>(albumSource.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (albumBrowseId.present) {
      map['album_browse_id'] = Variable<String>(albumBrowseId.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (artworkPath.present) {
      map['artwork_path'] = Variable<String>(artworkPath.value);
    }
    if (artworkUrl.present) {
      map['artwork_url'] = Variable<String>(artworkUrl.value);
    }
    if (trackIdsJson.present) {
      map['track_ids_json'] = Variable<String>(trackIdsJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadedCollectionsCompanion(')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('isAlbum: $isAlbum, ')
          ..write('albumSource: $albumSource, ')
          ..write('albumId: $albumId, ')
          ..write('albumBrowseId: $albumBrowseId, ')
          ..write('artist: $artist, ')
          ..write('year: $year, ')
          ..write('artworkPath: $artworkPath, ')
          ..write('artworkUrl: $artworkUrl, ')
          ..write('trackIdsJson: $trackIdsJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncRunsTable extends SyncRuns
    with TableInfo<$SyncRunsTable, SyncRunRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncRunsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceIdMeta = const VerificationMeta(
    'sourceId',
  );
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
    'source_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rootFolderIdMeta = const VerificationMeta(
    'rootFolderId',
  );
  @override
  late final GeneratedColumn<String> rootFolderId = GeneratedColumn<String>(
    'root_folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rootFolderNameMeta = const VerificationMeta(
    'rootFolderName',
  );
  @override
  late final GeneratedColumn<String> rootFolderName = GeneratedColumn<String>(
    'root_folder_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastCheckpointAtMeta = const VerificationMeta(
    'lastCheckpointAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastCheckpointAt =
      GeneratedColumn<DateTime>(
        'last_checkpoint_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _phaseMeta = const VerificationMeta('phase');
  @override
  late final GeneratedColumn<String> phase = GeneratedColumn<String>(
    'phase',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentFileMeta = const VerificationMeta(
    'currentFile',
  );
  @override
  late final GeneratedColumn<String> currentFile = GeneratedColumn<String>(
    'current_file',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _progressPercentMeta = const VerificationMeta(
    'progressPercent',
  );
  @override
  late final GeneratedColumn<double> progressPercent = GeneratedColumn<double>(
    'progress_percent',
    aliasedName,
    false,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
    defaultValue: const Constant(0.0),
  );
  static const VerificationMeta _filesDiscoveredMeta = const VerificationMeta(
    'filesDiscovered',
  );
  @override
  late final GeneratedColumn<int> filesDiscovered = GeneratedColumn<int>(
    'files_discovered',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _filesProcessedMeta = const VerificationMeta(
    'filesProcessed',
  );
  @override
  late final GeneratedColumn<int> filesProcessed = GeneratedColumn<int>(
    'files_processed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _filesAddedMeta = const VerificationMeta(
    'filesAdded',
  );
  @override
  late final GeneratedColumn<int> filesAdded = GeneratedColumn<int>(
    'files_added',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _filesUpdatedMeta = const VerificationMeta(
    'filesUpdated',
  );
  @override
  late final GeneratedColumn<int> filesUpdated = GeneratedColumn<int>(
    'files_updated',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _filesRemovedMeta = const VerificationMeta(
    'filesRemoved',
  );
  @override
  late final GeneratedColumn<int> filesRemoved = GeneratedColumn<int>(
    'files_removed',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _errorsCountMeta = const VerificationMeta(
    'errorsCount',
  );
  @override
  late final GeneratedColumn<int> errorsCount = GeneratedColumn<int>(
    'errors_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _forceSyncMeta = const VerificationMeta(
    'forceSync',
  );
  @override
  late final GeneratedColumn<bool> forceSync = GeneratedColumn<bool>(
    'force_sync',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("force_sync" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _discoveryCompletedMeta =
      const VerificationMeta('discoveryCompleted');
  @override
  late final GeneratedColumn<bool> discoveryCompleted = GeneratedColumn<bool>(
    'discovery_completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("discovery_completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _pendingFoldersJsonMeta =
      const VerificationMeta('pendingFoldersJson');
  @override
  late final GeneratedColumn<String> pendingFoldersJson =
      GeneratedColumn<String>(
        'pending_folders_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _visitedFoldersJsonMeta =
      const VerificationMeta('visitedFoldersJson');
  @override
  late final GeneratedColumn<String> visitedFoldersJson =
      GeneratedColumn<String>(
        'visited_folders_json',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceId,
    rootFolderId,
    rootFolderName,
    startedAt,
    updatedAt,
    lastCheckpointAt,
    completedAt,
    status,
    phase,
    currentFile,
    errorMessage,
    progressPercent,
    filesDiscovered,
    filesProcessed,
    filesAdded,
    filesUpdated,
    filesRemoved,
    errorsCount,
    forceSync,
    discoveryCompleted,
    pendingFoldersJson,
    visitedFoldersJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_runs';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncRunRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(
        _sourceIdMeta,
        sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('root_folder_id')) {
      context.handle(
        _rootFolderIdMeta,
        rootFolderId.isAcceptableOrUnknown(
          data['root_folder_id']!,
          _rootFolderIdMeta,
        ),
      );
    }
    if (data.containsKey('root_folder_name')) {
      context.handle(
        _rootFolderNameMeta,
        rootFolderName.isAcceptableOrUnknown(
          data['root_folder_name']!,
          _rootFolderNameMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    if (data.containsKey('last_checkpoint_at')) {
      context.handle(
        _lastCheckpointAtMeta,
        lastCheckpointAt.isAcceptableOrUnknown(
          data['last_checkpoint_at']!,
          _lastCheckpointAtMeta,
        ),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('phase')) {
      context.handle(
        _phaseMeta,
        phase.isAcceptableOrUnknown(data['phase']!, _phaseMeta),
      );
    }
    if (data.containsKey('current_file')) {
      context.handle(
        _currentFileMeta,
        currentFile.isAcceptableOrUnknown(
          data['current_file']!,
          _currentFileMeta,
        ),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('progress_percent')) {
      context.handle(
        _progressPercentMeta,
        progressPercent.isAcceptableOrUnknown(
          data['progress_percent']!,
          _progressPercentMeta,
        ),
      );
    }
    if (data.containsKey('files_discovered')) {
      context.handle(
        _filesDiscoveredMeta,
        filesDiscovered.isAcceptableOrUnknown(
          data['files_discovered']!,
          _filesDiscoveredMeta,
        ),
      );
    }
    if (data.containsKey('files_processed')) {
      context.handle(
        _filesProcessedMeta,
        filesProcessed.isAcceptableOrUnknown(
          data['files_processed']!,
          _filesProcessedMeta,
        ),
      );
    }
    if (data.containsKey('files_added')) {
      context.handle(
        _filesAddedMeta,
        filesAdded.isAcceptableOrUnknown(data['files_added']!, _filesAddedMeta),
      );
    }
    if (data.containsKey('files_updated')) {
      context.handle(
        _filesUpdatedMeta,
        filesUpdated.isAcceptableOrUnknown(
          data['files_updated']!,
          _filesUpdatedMeta,
        ),
      );
    }
    if (data.containsKey('files_removed')) {
      context.handle(
        _filesRemovedMeta,
        filesRemoved.isAcceptableOrUnknown(
          data['files_removed']!,
          _filesRemovedMeta,
        ),
      );
    }
    if (data.containsKey('errors_count')) {
      context.handle(
        _errorsCountMeta,
        errorsCount.isAcceptableOrUnknown(
          data['errors_count']!,
          _errorsCountMeta,
        ),
      );
    }
    if (data.containsKey('force_sync')) {
      context.handle(
        _forceSyncMeta,
        forceSync.isAcceptableOrUnknown(data['force_sync']!, _forceSyncMeta),
      );
    }
    if (data.containsKey('discovery_completed')) {
      context.handle(
        _discoveryCompletedMeta,
        discoveryCompleted.isAcceptableOrUnknown(
          data['discovery_completed']!,
          _discoveryCompletedMeta,
        ),
      );
    }
    if (data.containsKey('pending_folders_json')) {
      context.handle(
        _pendingFoldersJsonMeta,
        pendingFoldersJson.isAcceptableOrUnknown(
          data['pending_folders_json']!,
          _pendingFoldersJsonMeta,
        ),
      );
    }
    if (data.containsKey('visited_folders_json')) {
      context.handle(
        _visitedFoldersJsonMeta,
        visitedFoldersJson.isAcceptableOrUnknown(
          data['visited_folders_json']!,
          _visitedFoldersJsonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncRunRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncRunRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_id'],
      )!,
      rootFolderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}root_folder_id'],
      ),
      rootFolderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}root_folder_name'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      ),
      lastCheckpointAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_checkpoint_at'],
      ),
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      phase: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}phase'],
      ),
      currentFile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_file'],
      ),
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      progressPercent: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}progress_percent'],
      )!,
      filesDiscovered: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}files_discovered'],
      )!,
      filesProcessed: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}files_processed'],
      )!,
      filesAdded: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}files_added'],
      )!,
      filesUpdated: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}files_updated'],
      )!,
      filesRemoved: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}files_removed'],
      )!,
      errorsCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}errors_count'],
      )!,
      forceSync: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}force_sync'],
      )!,
      discoveryCompleted: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}discovery_completed'],
      )!,
      pendingFoldersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pending_folders_json'],
      ),
      visitedFoldersJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}visited_folders_json'],
      ),
    );
  }

  @override
  $SyncRunsTable createAlias(String alias) {
    return $SyncRunsTable(attachedDatabase, alias);
  }
}

class SyncRunRow extends DataClass implements Insertable<SyncRunRow> {
  final String id;
  final String sourceId;
  final String? rootFolderId;
  final String? rootFolderName;
  final DateTime startedAt;
  final DateTime? updatedAt;
  final DateTime? lastCheckpointAt;
  final DateTime? completedAt;
  final String status;
  final String? phase;
  final String? currentFile;
  final String? errorMessage;
  final double progressPercent;
  final int filesDiscovered;
  final int filesProcessed;
  final int filesAdded;
  final int filesUpdated;
  final int filesRemoved;
  final int errorsCount;
  final bool forceSync;
  final bool discoveryCompleted;
  final String? pendingFoldersJson;
  final String? visitedFoldersJson;
  const SyncRunRow({
    required this.id,
    required this.sourceId,
    this.rootFolderId,
    this.rootFolderName,
    required this.startedAt,
    this.updatedAt,
    this.lastCheckpointAt,
    this.completedAt,
    required this.status,
    this.phase,
    this.currentFile,
    this.errorMessage,
    required this.progressPercent,
    required this.filesDiscovered,
    required this.filesProcessed,
    required this.filesAdded,
    required this.filesUpdated,
    required this.filesRemoved,
    required this.errorsCount,
    required this.forceSync,
    required this.discoveryCompleted,
    this.pendingFoldersJson,
    this.visitedFoldersJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_id'] = Variable<String>(sourceId);
    if (!nullToAbsent || rootFolderId != null) {
      map['root_folder_id'] = Variable<String>(rootFolderId);
    }
    if (!nullToAbsent || rootFolderName != null) {
      map['root_folder_name'] = Variable<String>(rootFolderName);
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || updatedAt != null) {
      map['updated_at'] = Variable<DateTime>(updatedAt);
    }
    if (!nullToAbsent || lastCheckpointAt != null) {
      map['last_checkpoint_at'] = Variable<DateTime>(lastCheckpointAt);
    }
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || phase != null) {
      map['phase'] = Variable<String>(phase);
    }
    if (!nullToAbsent || currentFile != null) {
      map['current_file'] = Variable<String>(currentFile);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['progress_percent'] = Variable<double>(progressPercent);
    map['files_discovered'] = Variable<int>(filesDiscovered);
    map['files_processed'] = Variable<int>(filesProcessed);
    map['files_added'] = Variable<int>(filesAdded);
    map['files_updated'] = Variable<int>(filesUpdated);
    map['files_removed'] = Variable<int>(filesRemoved);
    map['errors_count'] = Variable<int>(errorsCount);
    map['force_sync'] = Variable<bool>(forceSync);
    map['discovery_completed'] = Variable<bool>(discoveryCompleted);
    if (!nullToAbsent || pendingFoldersJson != null) {
      map['pending_folders_json'] = Variable<String>(pendingFoldersJson);
    }
    if (!nullToAbsent || visitedFoldersJson != null) {
      map['visited_folders_json'] = Variable<String>(visitedFoldersJson);
    }
    return map;
  }

  SyncRunsCompanion toCompanion(bool nullToAbsent) {
    return SyncRunsCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      rootFolderId: rootFolderId == null && nullToAbsent
          ? const Value.absent()
          : Value(rootFolderId),
      rootFolderName: rootFolderName == null && nullToAbsent
          ? const Value.absent()
          : Value(rootFolderName),
      startedAt: Value(startedAt),
      updatedAt: updatedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(updatedAt),
      lastCheckpointAt: lastCheckpointAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastCheckpointAt),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
      status: Value(status),
      phase: phase == null && nullToAbsent
          ? const Value.absent()
          : Value(phase),
      currentFile: currentFile == null && nullToAbsent
          ? const Value.absent()
          : Value(currentFile),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      progressPercent: Value(progressPercent),
      filesDiscovered: Value(filesDiscovered),
      filesProcessed: Value(filesProcessed),
      filesAdded: Value(filesAdded),
      filesUpdated: Value(filesUpdated),
      filesRemoved: Value(filesRemoved),
      errorsCount: Value(errorsCount),
      forceSync: Value(forceSync),
      discoveryCompleted: Value(discoveryCompleted),
      pendingFoldersJson: pendingFoldersJson == null && nullToAbsent
          ? const Value.absent()
          : Value(pendingFoldersJson),
      visitedFoldersJson: visitedFoldersJson == null && nullToAbsent
          ? const Value.absent()
          : Value(visitedFoldersJson),
    );
  }

  factory SyncRunRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncRunRow(
      id: serializer.fromJson<String>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      rootFolderId: serializer.fromJson<String?>(json['rootFolderId']),
      rootFolderName: serializer.fromJson<String?>(json['rootFolderName']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      updatedAt: serializer.fromJson<DateTime?>(json['updatedAt']),
      lastCheckpointAt: serializer.fromJson<DateTime?>(
        json['lastCheckpointAt'],
      ),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
      status: serializer.fromJson<String>(json['status']),
      phase: serializer.fromJson<String?>(json['phase']),
      currentFile: serializer.fromJson<String?>(json['currentFile']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      progressPercent: serializer.fromJson<double>(json['progressPercent']),
      filesDiscovered: serializer.fromJson<int>(json['filesDiscovered']),
      filesProcessed: serializer.fromJson<int>(json['filesProcessed']),
      filesAdded: serializer.fromJson<int>(json['filesAdded']),
      filesUpdated: serializer.fromJson<int>(json['filesUpdated']),
      filesRemoved: serializer.fromJson<int>(json['filesRemoved']),
      errorsCount: serializer.fromJson<int>(json['errorsCount']),
      forceSync: serializer.fromJson<bool>(json['forceSync']),
      discoveryCompleted: serializer.fromJson<bool>(json['discoveryCompleted']),
      pendingFoldersJson: serializer.fromJson<String?>(
        json['pendingFoldersJson'],
      ),
      visitedFoldersJson: serializer.fromJson<String?>(
        json['visitedFoldersJson'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'rootFolderId': serializer.toJson<String?>(rootFolderId),
      'rootFolderName': serializer.toJson<String?>(rootFolderName),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'updatedAt': serializer.toJson<DateTime?>(updatedAt),
      'lastCheckpointAt': serializer.toJson<DateTime?>(lastCheckpointAt),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
      'status': serializer.toJson<String>(status),
      'phase': serializer.toJson<String?>(phase),
      'currentFile': serializer.toJson<String?>(currentFile),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'progressPercent': serializer.toJson<double>(progressPercent),
      'filesDiscovered': serializer.toJson<int>(filesDiscovered),
      'filesProcessed': serializer.toJson<int>(filesProcessed),
      'filesAdded': serializer.toJson<int>(filesAdded),
      'filesUpdated': serializer.toJson<int>(filesUpdated),
      'filesRemoved': serializer.toJson<int>(filesRemoved),
      'errorsCount': serializer.toJson<int>(errorsCount),
      'forceSync': serializer.toJson<bool>(forceSync),
      'discoveryCompleted': serializer.toJson<bool>(discoveryCompleted),
      'pendingFoldersJson': serializer.toJson<String?>(pendingFoldersJson),
      'visitedFoldersJson': serializer.toJson<String?>(visitedFoldersJson),
    };
  }

  SyncRunRow copyWith({
    String? id,
    String? sourceId,
    Value<String?> rootFolderId = const Value.absent(),
    Value<String?> rootFolderName = const Value.absent(),
    DateTime? startedAt,
    Value<DateTime?> updatedAt = const Value.absent(),
    Value<DateTime?> lastCheckpointAt = const Value.absent(),
    Value<DateTime?> completedAt = const Value.absent(),
    String? status,
    Value<String?> phase = const Value.absent(),
    Value<String?> currentFile = const Value.absent(),
    Value<String?> errorMessage = const Value.absent(),
    double? progressPercent,
    int? filesDiscovered,
    int? filesProcessed,
    int? filesAdded,
    int? filesUpdated,
    int? filesRemoved,
    int? errorsCount,
    bool? forceSync,
    bool? discoveryCompleted,
    Value<String?> pendingFoldersJson = const Value.absent(),
    Value<String?> visitedFoldersJson = const Value.absent(),
  }) => SyncRunRow(
    id: id ?? this.id,
    sourceId: sourceId ?? this.sourceId,
    rootFolderId: rootFolderId.present ? rootFolderId.value : this.rootFolderId,
    rootFolderName: rootFolderName.present
        ? rootFolderName.value
        : this.rootFolderName,
    startedAt: startedAt ?? this.startedAt,
    updatedAt: updatedAt.present ? updatedAt.value : this.updatedAt,
    lastCheckpointAt: lastCheckpointAt.present
        ? lastCheckpointAt.value
        : this.lastCheckpointAt,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
    status: status ?? this.status,
    phase: phase.present ? phase.value : this.phase,
    currentFile: currentFile.present ? currentFile.value : this.currentFile,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    progressPercent: progressPercent ?? this.progressPercent,
    filesDiscovered: filesDiscovered ?? this.filesDiscovered,
    filesProcessed: filesProcessed ?? this.filesProcessed,
    filesAdded: filesAdded ?? this.filesAdded,
    filesUpdated: filesUpdated ?? this.filesUpdated,
    filesRemoved: filesRemoved ?? this.filesRemoved,
    errorsCount: errorsCount ?? this.errorsCount,
    forceSync: forceSync ?? this.forceSync,
    discoveryCompleted: discoveryCompleted ?? this.discoveryCompleted,
    pendingFoldersJson: pendingFoldersJson.present
        ? pendingFoldersJson.value
        : this.pendingFoldersJson,
    visitedFoldersJson: visitedFoldersJson.present
        ? visitedFoldersJson.value
        : this.visitedFoldersJson,
  );
  SyncRunRow copyWithCompanion(SyncRunsCompanion data) {
    return SyncRunRow(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      rootFolderId: data.rootFolderId.present
          ? data.rootFolderId.value
          : this.rootFolderId,
      rootFolderName: data.rootFolderName.present
          ? data.rootFolderName.value
          : this.rootFolderName,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      lastCheckpointAt: data.lastCheckpointAt.present
          ? data.lastCheckpointAt.value
          : this.lastCheckpointAt,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
      status: data.status.present ? data.status.value : this.status,
      phase: data.phase.present ? data.phase.value : this.phase,
      currentFile: data.currentFile.present
          ? data.currentFile.value
          : this.currentFile,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      progressPercent: data.progressPercent.present
          ? data.progressPercent.value
          : this.progressPercent,
      filesDiscovered: data.filesDiscovered.present
          ? data.filesDiscovered.value
          : this.filesDiscovered,
      filesProcessed: data.filesProcessed.present
          ? data.filesProcessed.value
          : this.filesProcessed,
      filesAdded: data.filesAdded.present
          ? data.filesAdded.value
          : this.filesAdded,
      filesUpdated: data.filesUpdated.present
          ? data.filesUpdated.value
          : this.filesUpdated,
      filesRemoved: data.filesRemoved.present
          ? data.filesRemoved.value
          : this.filesRemoved,
      errorsCount: data.errorsCount.present
          ? data.errorsCount.value
          : this.errorsCount,
      forceSync: data.forceSync.present ? data.forceSync.value : this.forceSync,
      discoveryCompleted: data.discoveryCompleted.present
          ? data.discoveryCompleted.value
          : this.discoveryCompleted,
      pendingFoldersJson: data.pendingFoldersJson.present
          ? data.pendingFoldersJson.value
          : this.pendingFoldersJson,
      visitedFoldersJson: data.visitedFoldersJson.present
          ? data.visitedFoldersJson.value
          : this.visitedFoldersJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncRunRow(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('rootFolderId: $rootFolderId, ')
          ..write('rootFolderName: $rootFolderName, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('lastCheckpointAt: $lastCheckpointAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('status: $status, ')
          ..write('phase: $phase, ')
          ..write('currentFile: $currentFile, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('progressPercent: $progressPercent, ')
          ..write('filesDiscovered: $filesDiscovered, ')
          ..write('filesProcessed: $filesProcessed, ')
          ..write('filesAdded: $filesAdded, ')
          ..write('filesUpdated: $filesUpdated, ')
          ..write('filesRemoved: $filesRemoved, ')
          ..write('errorsCount: $errorsCount, ')
          ..write('forceSync: $forceSync, ')
          ..write('discoveryCompleted: $discoveryCompleted, ')
          ..write('pendingFoldersJson: $pendingFoldersJson, ')
          ..write('visitedFoldersJson: $visitedFoldersJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    sourceId,
    rootFolderId,
    rootFolderName,
    startedAt,
    updatedAt,
    lastCheckpointAt,
    completedAt,
    status,
    phase,
    currentFile,
    errorMessage,
    progressPercent,
    filesDiscovered,
    filesProcessed,
    filesAdded,
    filesUpdated,
    filesRemoved,
    errorsCount,
    forceSync,
    discoveryCompleted,
    pendingFoldersJson,
    visitedFoldersJson,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncRunRow &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.rootFolderId == this.rootFolderId &&
          other.rootFolderName == this.rootFolderName &&
          other.startedAt == this.startedAt &&
          other.updatedAt == this.updatedAt &&
          other.lastCheckpointAt == this.lastCheckpointAt &&
          other.completedAt == this.completedAt &&
          other.status == this.status &&
          other.phase == this.phase &&
          other.currentFile == this.currentFile &&
          other.errorMessage == this.errorMessage &&
          other.progressPercent == this.progressPercent &&
          other.filesDiscovered == this.filesDiscovered &&
          other.filesProcessed == this.filesProcessed &&
          other.filesAdded == this.filesAdded &&
          other.filesUpdated == this.filesUpdated &&
          other.filesRemoved == this.filesRemoved &&
          other.errorsCount == this.errorsCount &&
          other.forceSync == this.forceSync &&
          other.discoveryCompleted == this.discoveryCompleted &&
          other.pendingFoldersJson == this.pendingFoldersJson &&
          other.visitedFoldersJson == this.visitedFoldersJson);
}

class SyncRunsCompanion extends UpdateCompanion<SyncRunRow> {
  final Value<String> id;
  final Value<String> sourceId;
  final Value<String?> rootFolderId;
  final Value<String?> rootFolderName;
  final Value<DateTime> startedAt;
  final Value<DateTime?> updatedAt;
  final Value<DateTime?> lastCheckpointAt;
  final Value<DateTime?> completedAt;
  final Value<String> status;
  final Value<String?> phase;
  final Value<String?> currentFile;
  final Value<String?> errorMessage;
  final Value<double> progressPercent;
  final Value<int> filesDiscovered;
  final Value<int> filesProcessed;
  final Value<int> filesAdded;
  final Value<int> filesUpdated;
  final Value<int> filesRemoved;
  final Value<int> errorsCount;
  final Value<bool> forceSync;
  final Value<bool> discoveryCompleted;
  final Value<String?> pendingFoldersJson;
  final Value<String?> visitedFoldersJson;
  final Value<int> rowid;
  const SyncRunsCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.rootFolderId = const Value.absent(),
    this.rootFolderName = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.lastCheckpointAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.status = const Value.absent(),
    this.phase = const Value.absent(),
    this.currentFile = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.progressPercent = const Value.absent(),
    this.filesDiscovered = const Value.absent(),
    this.filesProcessed = const Value.absent(),
    this.filesAdded = const Value.absent(),
    this.filesUpdated = const Value.absent(),
    this.filesRemoved = const Value.absent(),
    this.errorsCount = const Value.absent(),
    this.forceSync = const Value.absent(),
    this.discoveryCompleted = const Value.absent(),
    this.pendingFoldersJson = const Value.absent(),
    this.visitedFoldersJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncRunsCompanion.insert({
    required String id,
    required String sourceId,
    this.rootFolderId = const Value.absent(),
    this.rootFolderName = const Value.absent(),
    required DateTime startedAt,
    this.updatedAt = const Value.absent(),
    this.lastCheckpointAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    required String status,
    this.phase = const Value.absent(),
    this.currentFile = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.progressPercent = const Value.absent(),
    this.filesDiscovered = const Value.absent(),
    this.filesProcessed = const Value.absent(),
    this.filesAdded = const Value.absent(),
    this.filesUpdated = const Value.absent(),
    this.filesRemoved = const Value.absent(),
    this.errorsCount = const Value.absent(),
    this.forceSync = const Value.absent(),
    this.discoveryCompleted = const Value.absent(),
    this.pendingFoldersJson = const Value.absent(),
    this.visitedFoldersJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceId = Value(sourceId),
       startedAt = Value(startedAt),
       status = Value(status);
  static Insertable<SyncRunRow> custom({
    Expression<String>? id,
    Expression<String>? sourceId,
    Expression<String>? rootFolderId,
    Expression<String>? rootFolderName,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? updatedAt,
    Expression<DateTime>? lastCheckpointAt,
    Expression<DateTime>? completedAt,
    Expression<String>? status,
    Expression<String>? phase,
    Expression<String>? currentFile,
    Expression<String>? errorMessage,
    Expression<double>? progressPercent,
    Expression<int>? filesDiscovered,
    Expression<int>? filesProcessed,
    Expression<int>? filesAdded,
    Expression<int>? filesUpdated,
    Expression<int>? filesRemoved,
    Expression<int>? errorsCount,
    Expression<bool>? forceSync,
    Expression<bool>? discoveryCompleted,
    Expression<String>? pendingFoldersJson,
    Expression<String>? visitedFoldersJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (rootFolderId != null) 'root_folder_id': rootFolderId,
      if (rootFolderName != null) 'root_folder_name': rootFolderName,
      if (startedAt != null) 'started_at': startedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (lastCheckpointAt != null) 'last_checkpoint_at': lastCheckpointAt,
      if (completedAt != null) 'completed_at': completedAt,
      if (status != null) 'status': status,
      if (phase != null) 'phase': phase,
      if (currentFile != null) 'current_file': currentFile,
      if (errorMessage != null) 'error_message': errorMessage,
      if (progressPercent != null) 'progress_percent': progressPercent,
      if (filesDiscovered != null) 'files_discovered': filesDiscovered,
      if (filesProcessed != null) 'files_processed': filesProcessed,
      if (filesAdded != null) 'files_added': filesAdded,
      if (filesUpdated != null) 'files_updated': filesUpdated,
      if (filesRemoved != null) 'files_removed': filesRemoved,
      if (errorsCount != null) 'errors_count': errorsCount,
      if (forceSync != null) 'force_sync': forceSync,
      if (discoveryCompleted != null) 'discovery_completed': discoveryCompleted,
      if (pendingFoldersJson != null)
        'pending_folders_json': pendingFoldersJson,
      if (visitedFoldersJson != null)
        'visited_folders_json': visitedFoldersJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncRunsCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceId,
    Value<String?>? rootFolderId,
    Value<String?>? rootFolderName,
    Value<DateTime>? startedAt,
    Value<DateTime?>? updatedAt,
    Value<DateTime?>? lastCheckpointAt,
    Value<DateTime?>? completedAt,
    Value<String>? status,
    Value<String?>? phase,
    Value<String?>? currentFile,
    Value<String?>? errorMessage,
    Value<double>? progressPercent,
    Value<int>? filesDiscovered,
    Value<int>? filesProcessed,
    Value<int>? filesAdded,
    Value<int>? filesUpdated,
    Value<int>? filesRemoved,
    Value<int>? errorsCount,
    Value<bool>? forceSync,
    Value<bool>? discoveryCompleted,
    Value<String?>? pendingFoldersJson,
    Value<String?>? visitedFoldersJson,
    Value<int>? rowid,
  }) {
    return SyncRunsCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      rootFolderId: rootFolderId ?? this.rootFolderId,
      rootFolderName: rootFolderName ?? this.rootFolderName,
      startedAt: startedAt ?? this.startedAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastCheckpointAt: lastCheckpointAt ?? this.lastCheckpointAt,
      completedAt: completedAt ?? this.completedAt,
      status: status ?? this.status,
      phase: phase ?? this.phase,
      currentFile: currentFile ?? this.currentFile,
      errorMessage: errorMessage ?? this.errorMessage,
      progressPercent: progressPercent ?? this.progressPercent,
      filesDiscovered: filesDiscovered ?? this.filesDiscovered,
      filesProcessed: filesProcessed ?? this.filesProcessed,
      filesAdded: filesAdded ?? this.filesAdded,
      filesUpdated: filesUpdated ?? this.filesUpdated,
      filesRemoved: filesRemoved ?? this.filesRemoved,
      errorsCount: errorsCount ?? this.errorsCount,
      forceSync: forceSync ?? this.forceSync,
      discoveryCompleted: discoveryCompleted ?? this.discoveryCompleted,
      pendingFoldersJson: pendingFoldersJson ?? this.pendingFoldersJson,
      visitedFoldersJson: visitedFoldersJson ?? this.visitedFoldersJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (rootFolderId.present) {
      map['root_folder_id'] = Variable<String>(rootFolderId.value);
    }
    if (rootFolderName.present) {
      map['root_folder_name'] = Variable<String>(rootFolderName.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (lastCheckpointAt.present) {
      map['last_checkpoint_at'] = Variable<DateTime>(lastCheckpointAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (phase.present) {
      map['phase'] = Variable<String>(phase.value);
    }
    if (currentFile.present) {
      map['current_file'] = Variable<String>(currentFile.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (progressPercent.present) {
      map['progress_percent'] = Variable<double>(progressPercent.value);
    }
    if (filesDiscovered.present) {
      map['files_discovered'] = Variable<int>(filesDiscovered.value);
    }
    if (filesProcessed.present) {
      map['files_processed'] = Variable<int>(filesProcessed.value);
    }
    if (filesAdded.present) {
      map['files_added'] = Variable<int>(filesAdded.value);
    }
    if (filesUpdated.present) {
      map['files_updated'] = Variable<int>(filesUpdated.value);
    }
    if (filesRemoved.present) {
      map['files_removed'] = Variable<int>(filesRemoved.value);
    }
    if (errorsCount.present) {
      map['errors_count'] = Variable<int>(errorsCount.value);
    }
    if (forceSync.present) {
      map['force_sync'] = Variable<bool>(forceSync.value);
    }
    if (discoveryCompleted.present) {
      map['discovery_completed'] = Variable<bool>(discoveryCompleted.value);
    }
    if (pendingFoldersJson.present) {
      map['pending_folders_json'] = Variable<String>(pendingFoldersJson.value);
    }
    if (visitedFoldersJson.present) {
      map['visited_folders_json'] = Variable<String>(visitedFoldersJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncRunsCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('rootFolderId: $rootFolderId, ')
          ..write('rootFolderName: $rootFolderName, ')
          ..write('startedAt: $startedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('lastCheckpointAt: $lastCheckpointAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('status: $status, ')
          ..write('phase: $phase, ')
          ..write('currentFile: $currentFile, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('progressPercent: $progressPercent, ')
          ..write('filesDiscovered: $filesDiscovered, ')
          ..write('filesProcessed: $filesProcessed, ')
          ..write('filesAdded: $filesAdded, ')
          ..write('filesUpdated: $filesUpdated, ')
          ..write('filesRemoved: $filesRemoved, ')
          ..write('errorsCount: $errorsCount, ')
          ..write('forceSync: $forceSync, ')
          ..write('discoveryCompleted: $discoveryCompleted, ')
          ..write('pendingFoldersJson: $pendingFoldersJson, ')
          ..write('visitedFoldersJson: $visitedFoldersJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DiscoveredFilesTable extends DiscoveredFiles
    with TableInfo<$DiscoveredFilesTable, DiscoveredFileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DiscoveredFilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncRunIdMeta = const VerificationMeta(
    'syncRunId',
  );
  @override
  late final GeneratedColumn<String> syncRunId = GeneratedColumn<String>(
    'sync_run_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _driveFileIdMeta = const VerificationMeta(
    'driveFileId',
  );
  @override
  late final GeneratedColumn<String> driveFileId = GeneratedColumn<String>(
    'drive_file_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _modifiedTimeMeta = const VerificationMeta(
    'modifiedTime',
  );
  @override
  late final GeneratedColumn<DateTime> modifiedTime = GeneratedColumn<DateTime>(
    'modified_time',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _md5ChecksumMeta = const VerificationMeta(
    'md5Checksum',
  );
  @override
  late final GeneratedColumn<String> md5Checksum = GeneratedColumn<String>(
    'md5_checksum',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _parentFolderIdMeta = const VerificationMeta(
    'parentFolderId',
  );
  @override
  late final GeneratedColumn<String> parentFolderId = GeneratedColumn<String>(
    'parent_folder_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isLrcMeta = const VerificationMeta('isLrc');
  @override
  late final GeneratedColumn<bool> isLrc = GeneratedColumn<bool>(
    'is_lrc',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_lrc" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isProcessedMeta = const VerificationMeta(
    'isProcessed',
  );
  @override
  late final GeneratedColumn<bool> isProcessed = GeneratedColumn<bool>(
    'is_processed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_processed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _processStatusMeta = const VerificationMeta(
    'processStatus',
  );
  @override
  late final GeneratedColumn<String> processStatus = GeneratedColumn<String>(
    'process_status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _processedAtMeta = const VerificationMeta(
    'processedAt',
  );
  @override
  late final GeneratedColumn<DateTime> processedAt = GeneratedColumn<DateTime>(
    'processed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncRunId,
    driveFileId,
    name,
    mimeType,
    size,
    modifiedTime,
    md5Checksum,
    parentFolderId,
    isLrc,
    isProcessed,
    processStatus,
    processedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'discovered_files';
  @override
  VerificationContext validateIntegrity(
    Insertable<DiscoveredFileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sync_run_id')) {
      context.handle(
        _syncRunIdMeta,
        syncRunId.isAcceptableOrUnknown(data['sync_run_id']!, _syncRunIdMeta),
      );
    } else if (isInserting) {
      context.missing(_syncRunIdMeta);
    }
    if (data.containsKey('drive_file_id')) {
      context.handle(
        _driveFileIdMeta,
        driveFileId.isAcceptableOrUnknown(
          data['drive_file_id']!,
          _driveFileIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_driveFileIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_mimeTypeMeta);
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('modified_time')) {
      context.handle(
        _modifiedTimeMeta,
        modifiedTime.isAcceptableOrUnknown(
          data['modified_time']!,
          _modifiedTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_modifiedTimeMeta);
    }
    if (data.containsKey('md5_checksum')) {
      context.handle(
        _md5ChecksumMeta,
        md5Checksum.isAcceptableOrUnknown(
          data['md5_checksum']!,
          _md5ChecksumMeta,
        ),
      );
    }
    if (data.containsKey('parent_folder_id')) {
      context.handle(
        _parentFolderIdMeta,
        parentFolderId.isAcceptableOrUnknown(
          data['parent_folder_id']!,
          _parentFolderIdMeta,
        ),
      );
    }
    if (data.containsKey('is_lrc')) {
      context.handle(
        _isLrcMeta,
        isLrc.isAcceptableOrUnknown(data['is_lrc']!, _isLrcMeta),
      );
    }
    if (data.containsKey('is_processed')) {
      context.handle(
        _isProcessedMeta,
        isProcessed.isAcceptableOrUnknown(
          data['is_processed']!,
          _isProcessedMeta,
        ),
      );
    }
    if (data.containsKey('process_status')) {
      context.handle(
        _processStatusMeta,
        processStatus.isAcceptableOrUnknown(
          data['process_status']!,
          _processStatusMeta,
        ),
      );
    }
    if (data.containsKey('processed_at')) {
      context.handle(
        _processedAtMeta,
        processedAt.isAcceptableOrUnknown(
          data['processed_at']!,
          _processedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DiscoveredFileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DiscoveredFileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      syncRunId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_run_id'],
      )!,
      driveFileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}drive_file_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      )!,
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      )!,
      modifiedTime: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}modified_time'],
      )!,
      md5Checksum: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}md5_checksum'],
      ),
      parentFolderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_folder_id'],
      ),
      isLrc: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_lrc'],
      )!,
      isProcessed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_processed'],
      )!,
      processStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}process_status'],
      ),
      processedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}processed_at'],
      ),
    );
  }

  @override
  $DiscoveredFilesTable createAlias(String alias) {
    return $DiscoveredFilesTable(attachedDatabase, alias);
  }
}

class DiscoveredFileRow extends DataClass
    implements Insertable<DiscoveredFileRow> {
  final String id;
  final String syncRunId;
  final String driveFileId;
  final String name;
  final String mimeType;
  final int size;
  final DateTime modifiedTime;
  final String? md5Checksum;
  final String? parentFolderId;
  final bool isLrc;
  final bool isProcessed;
  final String? processStatus;
  final DateTime? processedAt;
  const DiscoveredFileRow({
    required this.id,
    required this.syncRunId,
    required this.driveFileId,
    required this.name,
    required this.mimeType,
    required this.size,
    required this.modifiedTime,
    this.md5Checksum,
    this.parentFolderId,
    required this.isLrc,
    required this.isProcessed,
    this.processStatus,
    this.processedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sync_run_id'] = Variable<String>(syncRunId);
    map['drive_file_id'] = Variable<String>(driveFileId);
    map['name'] = Variable<String>(name);
    map['mime_type'] = Variable<String>(mimeType);
    map['size'] = Variable<int>(size);
    map['modified_time'] = Variable<DateTime>(modifiedTime);
    if (!nullToAbsent || md5Checksum != null) {
      map['md5_checksum'] = Variable<String>(md5Checksum);
    }
    if (!nullToAbsent || parentFolderId != null) {
      map['parent_folder_id'] = Variable<String>(parentFolderId);
    }
    map['is_lrc'] = Variable<bool>(isLrc);
    map['is_processed'] = Variable<bool>(isProcessed);
    if (!nullToAbsent || processStatus != null) {
      map['process_status'] = Variable<String>(processStatus);
    }
    if (!nullToAbsent || processedAt != null) {
      map['processed_at'] = Variable<DateTime>(processedAt);
    }
    return map;
  }

  DiscoveredFilesCompanion toCompanion(bool nullToAbsent) {
    return DiscoveredFilesCompanion(
      id: Value(id),
      syncRunId: Value(syncRunId),
      driveFileId: Value(driveFileId),
      name: Value(name),
      mimeType: Value(mimeType),
      size: Value(size),
      modifiedTime: Value(modifiedTime),
      md5Checksum: md5Checksum == null && nullToAbsent
          ? const Value.absent()
          : Value(md5Checksum),
      parentFolderId: parentFolderId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentFolderId),
      isLrc: Value(isLrc),
      isProcessed: Value(isProcessed),
      processStatus: processStatus == null && nullToAbsent
          ? const Value.absent()
          : Value(processStatus),
      processedAt: processedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(processedAt),
    );
  }

  factory DiscoveredFileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DiscoveredFileRow(
      id: serializer.fromJson<String>(json['id']),
      syncRunId: serializer.fromJson<String>(json['syncRunId']),
      driveFileId: serializer.fromJson<String>(json['driveFileId']),
      name: serializer.fromJson<String>(json['name']),
      mimeType: serializer.fromJson<String>(json['mimeType']),
      size: serializer.fromJson<int>(json['size']),
      modifiedTime: serializer.fromJson<DateTime>(json['modifiedTime']),
      md5Checksum: serializer.fromJson<String?>(json['md5Checksum']),
      parentFolderId: serializer.fromJson<String?>(json['parentFolderId']),
      isLrc: serializer.fromJson<bool>(json['isLrc']),
      isProcessed: serializer.fromJson<bool>(json['isProcessed']),
      processStatus: serializer.fromJson<String?>(json['processStatus']),
      processedAt: serializer.fromJson<DateTime?>(json['processedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'syncRunId': serializer.toJson<String>(syncRunId),
      'driveFileId': serializer.toJson<String>(driveFileId),
      'name': serializer.toJson<String>(name),
      'mimeType': serializer.toJson<String>(mimeType),
      'size': serializer.toJson<int>(size),
      'modifiedTime': serializer.toJson<DateTime>(modifiedTime),
      'md5Checksum': serializer.toJson<String?>(md5Checksum),
      'parentFolderId': serializer.toJson<String?>(parentFolderId),
      'isLrc': serializer.toJson<bool>(isLrc),
      'isProcessed': serializer.toJson<bool>(isProcessed),
      'processStatus': serializer.toJson<String?>(processStatus),
      'processedAt': serializer.toJson<DateTime?>(processedAt),
    };
  }

  DiscoveredFileRow copyWith({
    String? id,
    String? syncRunId,
    String? driveFileId,
    String? name,
    String? mimeType,
    int? size,
    DateTime? modifiedTime,
    Value<String?> md5Checksum = const Value.absent(),
    Value<String?> parentFolderId = const Value.absent(),
    bool? isLrc,
    bool? isProcessed,
    Value<String?> processStatus = const Value.absent(),
    Value<DateTime?> processedAt = const Value.absent(),
  }) => DiscoveredFileRow(
    id: id ?? this.id,
    syncRunId: syncRunId ?? this.syncRunId,
    driveFileId: driveFileId ?? this.driveFileId,
    name: name ?? this.name,
    mimeType: mimeType ?? this.mimeType,
    size: size ?? this.size,
    modifiedTime: modifiedTime ?? this.modifiedTime,
    md5Checksum: md5Checksum.present ? md5Checksum.value : this.md5Checksum,
    parentFolderId: parentFolderId.present
        ? parentFolderId.value
        : this.parentFolderId,
    isLrc: isLrc ?? this.isLrc,
    isProcessed: isProcessed ?? this.isProcessed,
    processStatus: processStatus.present
        ? processStatus.value
        : this.processStatus,
    processedAt: processedAt.present ? processedAt.value : this.processedAt,
  );
  DiscoveredFileRow copyWithCompanion(DiscoveredFilesCompanion data) {
    return DiscoveredFileRow(
      id: data.id.present ? data.id.value : this.id,
      syncRunId: data.syncRunId.present ? data.syncRunId.value : this.syncRunId,
      driveFileId: data.driveFileId.present
          ? data.driveFileId.value
          : this.driveFileId,
      name: data.name.present ? data.name.value : this.name,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      size: data.size.present ? data.size.value : this.size,
      modifiedTime: data.modifiedTime.present
          ? data.modifiedTime.value
          : this.modifiedTime,
      md5Checksum: data.md5Checksum.present
          ? data.md5Checksum.value
          : this.md5Checksum,
      parentFolderId: data.parentFolderId.present
          ? data.parentFolderId.value
          : this.parentFolderId,
      isLrc: data.isLrc.present ? data.isLrc.value : this.isLrc,
      isProcessed: data.isProcessed.present
          ? data.isProcessed.value
          : this.isProcessed,
      processStatus: data.processStatus.present
          ? data.processStatus.value
          : this.processStatus,
      processedAt: data.processedAt.present
          ? data.processedAt.value
          : this.processedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DiscoveredFileRow(')
          ..write('id: $id, ')
          ..write('syncRunId: $syncRunId, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('name: $name, ')
          ..write('mimeType: $mimeType, ')
          ..write('size: $size, ')
          ..write('modifiedTime: $modifiedTime, ')
          ..write('md5Checksum: $md5Checksum, ')
          ..write('parentFolderId: $parentFolderId, ')
          ..write('isLrc: $isLrc, ')
          ..write('isProcessed: $isProcessed, ')
          ..write('processStatus: $processStatus, ')
          ..write('processedAt: $processedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncRunId,
    driveFileId,
    name,
    mimeType,
    size,
    modifiedTime,
    md5Checksum,
    parentFolderId,
    isLrc,
    isProcessed,
    processStatus,
    processedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DiscoveredFileRow &&
          other.id == this.id &&
          other.syncRunId == this.syncRunId &&
          other.driveFileId == this.driveFileId &&
          other.name == this.name &&
          other.mimeType == this.mimeType &&
          other.size == this.size &&
          other.modifiedTime == this.modifiedTime &&
          other.md5Checksum == this.md5Checksum &&
          other.parentFolderId == this.parentFolderId &&
          other.isLrc == this.isLrc &&
          other.isProcessed == this.isProcessed &&
          other.processStatus == this.processStatus &&
          other.processedAt == this.processedAt);
}

class DiscoveredFilesCompanion extends UpdateCompanion<DiscoveredFileRow> {
  final Value<String> id;
  final Value<String> syncRunId;
  final Value<String> driveFileId;
  final Value<String> name;
  final Value<String> mimeType;
  final Value<int> size;
  final Value<DateTime> modifiedTime;
  final Value<String?> md5Checksum;
  final Value<String?> parentFolderId;
  final Value<bool> isLrc;
  final Value<bool> isProcessed;
  final Value<String?> processStatus;
  final Value<DateTime?> processedAt;
  final Value<int> rowid;
  const DiscoveredFilesCompanion({
    this.id = const Value.absent(),
    this.syncRunId = const Value.absent(),
    this.driveFileId = const Value.absent(),
    this.name = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.size = const Value.absent(),
    this.modifiedTime = const Value.absent(),
    this.md5Checksum = const Value.absent(),
    this.parentFolderId = const Value.absent(),
    this.isLrc = const Value.absent(),
    this.isProcessed = const Value.absent(),
    this.processStatus = const Value.absent(),
    this.processedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DiscoveredFilesCompanion.insert({
    required String id,
    required String syncRunId,
    required String driveFileId,
    required String name,
    required String mimeType,
    this.size = const Value.absent(),
    required DateTime modifiedTime,
    this.md5Checksum = const Value.absent(),
    this.parentFolderId = const Value.absent(),
    this.isLrc = const Value.absent(),
    this.isProcessed = const Value.absent(),
    this.processStatus = const Value.absent(),
    this.processedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       syncRunId = Value(syncRunId),
       driveFileId = Value(driveFileId),
       name = Value(name),
       mimeType = Value(mimeType),
       modifiedTime = Value(modifiedTime);
  static Insertable<DiscoveredFileRow> custom({
    Expression<String>? id,
    Expression<String>? syncRunId,
    Expression<String>? driveFileId,
    Expression<String>? name,
    Expression<String>? mimeType,
    Expression<int>? size,
    Expression<DateTime>? modifiedTime,
    Expression<String>? md5Checksum,
    Expression<String>? parentFolderId,
    Expression<bool>? isLrc,
    Expression<bool>? isProcessed,
    Expression<String>? processStatus,
    Expression<DateTime>? processedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncRunId != null) 'sync_run_id': syncRunId,
      if (driveFileId != null) 'drive_file_id': driveFileId,
      if (name != null) 'name': name,
      if (mimeType != null) 'mime_type': mimeType,
      if (size != null) 'size': size,
      if (modifiedTime != null) 'modified_time': modifiedTime,
      if (md5Checksum != null) 'md5_checksum': md5Checksum,
      if (parentFolderId != null) 'parent_folder_id': parentFolderId,
      if (isLrc != null) 'is_lrc': isLrc,
      if (isProcessed != null) 'is_processed': isProcessed,
      if (processStatus != null) 'process_status': processStatus,
      if (processedAt != null) 'processed_at': processedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DiscoveredFilesCompanion copyWith({
    Value<String>? id,
    Value<String>? syncRunId,
    Value<String>? driveFileId,
    Value<String>? name,
    Value<String>? mimeType,
    Value<int>? size,
    Value<DateTime>? modifiedTime,
    Value<String?>? md5Checksum,
    Value<String?>? parentFolderId,
    Value<bool>? isLrc,
    Value<bool>? isProcessed,
    Value<String?>? processStatus,
    Value<DateTime?>? processedAt,
    Value<int>? rowid,
  }) {
    return DiscoveredFilesCompanion(
      id: id ?? this.id,
      syncRunId: syncRunId ?? this.syncRunId,
      driveFileId: driveFileId ?? this.driveFileId,
      name: name ?? this.name,
      mimeType: mimeType ?? this.mimeType,
      size: size ?? this.size,
      modifiedTime: modifiedTime ?? this.modifiedTime,
      md5Checksum: md5Checksum ?? this.md5Checksum,
      parentFolderId: parentFolderId ?? this.parentFolderId,
      isLrc: isLrc ?? this.isLrc,
      isProcessed: isProcessed ?? this.isProcessed,
      processStatus: processStatus ?? this.processStatus,
      processedAt: processedAt ?? this.processedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (syncRunId.present) {
      map['sync_run_id'] = Variable<String>(syncRunId.value);
    }
    if (driveFileId.present) {
      map['drive_file_id'] = Variable<String>(driveFileId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (modifiedTime.present) {
      map['modified_time'] = Variable<DateTime>(modifiedTime.value);
    }
    if (md5Checksum.present) {
      map['md5_checksum'] = Variable<String>(md5Checksum.value);
    }
    if (parentFolderId.present) {
      map['parent_folder_id'] = Variable<String>(parentFolderId.value);
    }
    if (isLrc.present) {
      map['is_lrc'] = Variable<bool>(isLrc.value);
    }
    if (isProcessed.present) {
      map['is_processed'] = Variable<bool>(isProcessed.value);
    }
    if (processStatus.present) {
      map['process_status'] = Variable<String>(processStatus.value);
    }
    if (processedAt.present) {
      map['processed_at'] = Variable<DateTime>(processedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DiscoveredFilesCompanion(')
          ..write('id: $id, ')
          ..write('syncRunId: $syncRunId, ')
          ..write('driveFileId: $driveFileId, ')
          ..write('name: $name, ')
          ..write('mimeType: $mimeType, ')
          ..write('size: $size, ')
          ..write('modifiedTime: $modifiedTime, ')
          ..write('md5Checksum: $md5Checksum, ')
          ..write('parentFolderId: $parentFolderId, ')
          ..write('isLrc: $isLrc, ')
          ..write('isProcessed: $isProcessed, ')
          ..write('processStatus: $processStatus, ')
          ..write('processedAt: $processedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncErrorsTable extends SyncErrors
    with TableInfo<$SyncErrorsTable, SyncError> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncErrorsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _syncRunIdMeta = const VerificationMeta(
    'syncRunId',
  );
  @override
  late final GeneratedColumn<String> syncRunId = GeneratedColumn<String>(
    'sync_run_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fileIdMeta = const VerificationMeta('fileId');
  @override
  late final GeneratedColumn<String> fileId = GeneratedColumn<String>(
    'file_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _errorTypeMeta = const VerificationMeta(
    'errorType',
  );
  @override
  late final GeneratedColumn<String> errorType = GeneratedColumn<String>(
    'error_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<DateTime> occurredAt = GeneratedColumn<DateTime>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    syncRunId,
    fileId,
    fileName,
    errorMessage,
    errorType,
    occurredAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_errors';
  @override
  VerificationContext validateIntegrity(
    Insertable<SyncError> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('sync_run_id')) {
      context.handle(
        _syncRunIdMeta,
        syncRunId.isAcceptableOrUnknown(data['sync_run_id']!, _syncRunIdMeta),
      );
    } else if (isInserting) {
      context.missing(_syncRunIdMeta);
    }
    if (data.containsKey('file_id')) {
      context.handle(
        _fileIdMeta,
        fileId.isAcceptableOrUnknown(data['file_id']!, _fileIdMeta),
      );
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_errorMessageMeta);
    }
    if (data.containsKey('error_type')) {
      context.handle(
        _errorTypeMeta,
        errorType.isAcceptableOrUnknown(data['error_type']!, _errorTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_errorTypeMeta);
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncError map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncError(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      syncRunId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sync_run_id'],
      )!,
      fileId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_id'],
      ),
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      ),
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      )!,
      errorType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_type'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}occurred_at'],
      )!,
    );
  }

  @override
  $SyncErrorsTable createAlias(String alias) {
    return $SyncErrorsTable(attachedDatabase, alias);
  }
}

class SyncError extends DataClass implements Insertable<SyncError> {
  final String id;
  final String syncRunId;
  final String? fileId;
  final String? fileName;
  final String errorMessage;
  final String errorType;
  final DateTime occurredAt;
  const SyncError({
    required this.id,
    required this.syncRunId,
    this.fileId,
    this.fileName,
    required this.errorMessage,
    required this.errorType,
    required this.occurredAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['sync_run_id'] = Variable<String>(syncRunId);
    if (!nullToAbsent || fileId != null) {
      map['file_id'] = Variable<String>(fileId);
    }
    if (!nullToAbsent || fileName != null) {
      map['file_name'] = Variable<String>(fileName);
    }
    map['error_message'] = Variable<String>(errorMessage);
    map['error_type'] = Variable<String>(errorType);
    map['occurred_at'] = Variable<DateTime>(occurredAt);
    return map;
  }

  SyncErrorsCompanion toCompanion(bool nullToAbsent) {
    return SyncErrorsCompanion(
      id: Value(id),
      syncRunId: Value(syncRunId),
      fileId: fileId == null && nullToAbsent
          ? const Value.absent()
          : Value(fileId),
      fileName: fileName == null && nullToAbsent
          ? const Value.absent()
          : Value(fileName),
      errorMessage: Value(errorMessage),
      errorType: Value(errorType),
      occurredAt: Value(occurredAt),
    );
  }

  factory SyncError.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncError(
      id: serializer.fromJson<String>(json['id']),
      syncRunId: serializer.fromJson<String>(json['syncRunId']),
      fileId: serializer.fromJson<String?>(json['fileId']),
      fileName: serializer.fromJson<String?>(json['fileName']),
      errorMessage: serializer.fromJson<String>(json['errorMessage']),
      errorType: serializer.fromJson<String>(json['errorType']),
      occurredAt: serializer.fromJson<DateTime>(json['occurredAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'syncRunId': serializer.toJson<String>(syncRunId),
      'fileId': serializer.toJson<String?>(fileId),
      'fileName': serializer.toJson<String?>(fileName),
      'errorMessage': serializer.toJson<String>(errorMessage),
      'errorType': serializer.toJson<String>(errorType),
      'occurredAt': serializer.toJson<DateTime>(occurredAt),
    };
  }

  SyncError copyWith({
    String? id,
    String? syncRunId,
    Value<String?> fileId = const Value.absent(),
    Value<String?> fileName = const Value.absent(),
    String? errorMessage,
    String? errorType,
    DateTime? occurredAt,
  }) => SyncError(
    id: id ?? this.id,
    syncRunId: syncRunId ?? this.syncRunId,
    fileId: fileId.present ? fileId.value : this.fileId,
    fileName: fileName.present ? fileName.value : this.fileName,
    errorMessage: errorMessage ?? this.errorMessage,
    errorType: errorType ?? this.errorType,
    occurredAt: occurredAt ?? this.occurredAt,
  );
  SyncError copyWithCompanion(SyncErrorsCompanion data) {
    return SyncError(
      id: data.id.present ? data.id.value : this.id,
      syncRunId: data.syncRunId.present ? data.syncRunId.value : this.syncRunId,
      fileId: data.fileId.present ? data.fileId.value : this.fileId,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      errorType: data.errorType.present ? data.errorType.value : this.errorType,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncError(')
          ..write('id: $id, ')
          ..write('syncRunId: $syncRunId, ')
          ..write('fileId: $fileId, ')
          ..write('fileName: $fileName, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('errorType: $errorType, ')
          ..write('occurredAt: $occurredAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    syncRunId,
    fileId,
    fileName,
    errorMessage,
    errorType,
    occurredAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncError &&
          other.id == this.id &&
          other.syncRunId == this.syncRunId &&
          other.fileId == this.fileId &&
          other.fileName == this.fileName &&
          other.errorMessage == this.errorMessage &&
          other.errorType == this.errorType &&
          other.occurredAt == this.occurredAt);
}

class SyncErrorsCompanion extends UpdateCompanion<SyncError> {
  final Value<String> id;
  final Value<String> syncRunId;
  final Value<String?> fileId;
  final Value<String?> fileName;
  final Value<String> errorMessage;
  final Value<String> errorType;
  final Value<DateTime> occurredAt;
  final Value<int> rowid;
  const SyncErrorsCompanion({
    this.id = const Value.absent(),
    this.syncRunId = const Value.absent(),
    this.fileId = const Value.absent(),
    this.fileName = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.errorType = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SyncErrorsCompanion.insert({
    required String id,
    required String syncRunId,
    this.fileId = const Value.absent(),
    this.fileName = const Value.absent(),
    required String errorMessage,
    required String errorType,
    required DateTime occurredAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       syncRunId = Value(syncRunId),
       errorMessage = Value(errorMessage),
       errorType = Value(errorType),
       occurredAt = Value(occurredAt);
  static Insertable<SyncError> custom({
    Expression<String>? id,
    Expression<String>? syncRunId,
    Expression<String>? fileId,
    Expression<String>? fileName,
    Expression<String>? errorMessage,
    Expression<String>? errorType,
    Expression<DateTime>? occurredAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (syncRunId != null) 'sync_run_id': syncRunId,
      if (fileId != null) 'file_id': fileId,
      if (fileName != null) 'file_name': fileName,
      if (errorMessage != null) 'error_message': errorMessage,
      if (errorType != null) 'error_type': errorType,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SyncErrorsCompanion copyWith({
    Value<String>? id,
    Value<String>? syncRunId,
    Value<String?>? fileId,
    Value<String?>? fileName,
    Value<String>? errorMessage,
    Value<String>? errorType,
    Value<DateTime>? occurredAt,
    Value<int>? rowid,
  }) {
    return SyncErrorsCompanion(
      id: id ?? this.id,
      syncRunId: syncRunId ?? this.syncRunId,
      fileId: fileId ?? this.fileId,
      fileName: fileName ?? this.fileName,
      errorMessage: errorMessage ?? this.errorMessage,
      errorType: errorType ?? this.errorType,
      occurredAt: occurredAt ?? this.occurredAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (syncRunId.present) {
      map['sync_run_id'] = Variable<String>(syncRunId.value);
    }
    if (fileId.present) {
      map['file_id'] = Variable<String>(fileId.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (errorType.present) {
      map['error_type'] = Variable<String>(errorType.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<DateTime>(occurredAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncErrorsCompanion(')
          ..write('id: $id, ')
          ..write('syncRunId: $syncRunId, ')
          ..write('fileId: $fileId, ')
          ..write('fileName: $fileName, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('errorType: $errorType, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ArtworksTable extends Artworks with TableInfo<$ArtworksTable, Artwork> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ArtworksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artworkKeyMeta = const VerificationMeta(
    'artworkKey',
  );
  @override
  late final GeneratedColumn<String> artworkKey = GeneratedColumn<String>(
    'artwork_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _mimeTypeMeta = const VerificationMeta(
    'mimeType',
  );
  @override
  late final GeneratedColumn<String> mimeType = GeneratedColumn<String>(
    'mime_type',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dominantColorHexMeta = const VerificationMeta(
    'dominantColorHex',
  );
  @override
  late final GeneratedColumn<String> dominantColorHex = GeneratedColumn<String>(
    'dominant_color_hex',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    artworkKey,
    localPath,
    mimeType,
    width,
    height,
    dominantColorHex,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'artworks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Artwork> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('artwork_key')) {
      context.handle(
        _artworkKeyMeta,
        artworkKey.isAcceptableOrUnknown(data['artwork_key']!, _artworkKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_artworkKeyMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    } else if (isInserting) {
      context.missing(_localPathMeta);
    }
    if (data.containsKey('mime_type')) {
      context.handle(
        _mimeTypeMeta,
        mimeType.isAcceptableOrUnknown(data['mime_type']!, _mimeTypeMeta),
      );
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    }
    if (data.containsKey('dominant_color_hex')) {
      context.handle(
        _dominantColorHexMeta,
        dominantColorHex.isAcceptableOrUnknown(
          data['dominant_color_hex']!,
          _dominantColorHexMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Artwork map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Artwork(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      artworkKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artwork_key'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
      mimeType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mime_type'],
      ),
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      ),
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      ),
      dominantColorHex: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}dominant_color_hex'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $ArtworksTable createAlias(String alias) {
    return $ArtworksTable(attachedDatabase, alias);
  }
}

class Artwork extends DataClass implements Insertable<Artwork> {
  final String id;
  final String artworkKey;
  final String localPath;
  final String? mimeType;
  final int? width;
  final int? height;
  final String? dominantColorHex;
  final DateTime createdAt;
  const Artwork({
    required this.id,
    required this.artworkKey,
    required this.localPath,
    this.mimeType,
    this.width,
    this.height,
    this.dominantColorHex,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['artwork_key'] = Variable<String>(artworkKey);
    map['local_path'] = Variable<String>(localPath);
    if (!nullToAbsent || mimeType != null) {
      map['mime_type'] = Variable<String>(mimeType);
    }
    if (!nullToAbsent || width != null) {
      map['width'] = Variable<int>(width);
    }
    if (!nullToAbsent || height != null) {
      map['height'] = Variable<int>(height);
    }
    if (!nullToAbsent || dominantColorHex != null) {
      map['dominant_color_hex'] = Variable<String>(dominantColorHex);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  ArtworksCompanion toCompanion(bool nullToAbsent) {
    return ArtworksCompanion(
      id: Value(id),
      artworkKey: Value(artworkKey),
      localPath: Value(localPath),
      mimeType: mimeType == null && nullToAbsent
          ? const Value.absent()
          : Value(mimeType),
      width: width == null && nullToAbsent
          ? const Value.absent()
          : Value(width),
      height: height == null && nullToAbsent
          ? const Value.absent()
          : Value(height),
      dominantColorHex: dominantColorHex == null && nullToAbsent
          ? const Value.absent()
          : Value(dominantColorHex),
      createdAt: Value(createdAt),
    );
  }

  factory Artwork.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Artwork(
      id: serializer.fromJson<String>(json['id']),
      artworkKey: serializer.fromJson<String>(json['artworkKey']),
      localPath: serializer.fromJson<String>(json['localPath']),
      mimeType: serializer.fromJson<String?>(json['mimeType']),
      width: serializer.fromJson<int?>(json['width']),
      height: serializer.fromJson<int?>(json['height']),
      dominantColorHex: serializer.fromJson<String?>(json['dominantColorHex']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'artworkKey': serializer.toJson<String>(artworkKey),
      'localPath': serializer.toJson<String>(localPath),
      'mimeType': serializer.toJson<String?>(mimeType),
      'width': serializer.toJson<int?>(width),
      'height': serializer.toJson<int?>(height),
      'dominantColorHex': serializer.toJson<String?>(dominantColorHex),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  Artwork copyWith({
    String? id,
    String? artworkKey,
    String? localPath,
    Value<String?> mimeType = const Value.absent(),
    Value<int?> width = const Value.absent(),
    Value<int?> height = const Value.absent(),
    Value<String?> dominantColorHex = const Value.absent(),
    DateTime? createdAt,
  }) => Artwork(
    id: id ?? this.id,
    artworkKey: artworkKey ?? this.artworkKey,
    localPath: localPath ?? this.localPath,
    mimeType: mimeType.present ? mimeType.value : this.mimeType,
    width: width.present ? width.value : this.width,
    height: height.present ? height.value : this.height,
    dominantColorHex: dominantColorHex.present
        ? dominantColorHex.value
        : this.dominantColorHex,
    createdAt: createdAt ?? this.createdAt,
  );
  Artwork copyWithCompanion(ArtworksCompanion data) {
    return Artwork(
      id: data.id.present ? data.id.value : this.id,
      artworkKey: data.artworkKey.present
          ? data.artworkKey.value
          : this.artworkKey,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      mimeType: data.mimeType.present ? data.mimeType.value : this.mimeType,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      dominantColorHex: data.dominantColorHex.present
          ? data.dominantColorHex.value
          : this.dominantColorHex,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Artwork(')
          ..write('id: $id, ')
          ..write('artworkKey: $artworkKey, ')
          ..write('localPath: $localPath, ')
          ..write('mimeType: $mimeType, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('dominantColorHex: $dominantColorHex, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    artworkKey,
    localPath,
    mimeType,
    width,
    height,
    dominantColorHex,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Artwork &&
          other.id == this.id &&
          other.artworkKey == this.artworkKey &&
          other.localPath == this.localPath &&
          other.mimeType == this.mimeType &&
          other.width == this.width &&
          other.height == this.height &&
          other.dominantColorHex == this.dominantColorHex &&
          other.createdAt == this.createdAt);
}

class ArtworksCompanion extends UpdateCompanion<Artwork> {
  final Value<String> id;
  final Value<String> artworkKey;
  final Value<String> localPath;
  final Value<String?> mimeType;
  final Value<int?> width;
  final Value<int?> height;
  final Value<String?> dominantColorHex;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const ArtworksCompanion({
    this.id = const Value.absent(),
    this.artworkKey = const Value.absent(),
    this.localPath = const Value.absent(),
    this.mimeType = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.dominantColorHex = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ArtworksCompanion.insert({
    required String id,
    required String artworkKey,
    required String localPath,
    this.mimeType = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.dominantColorHex = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       artworkKey = Value(artworkKey),
       localPath = Value(localPath),
       createdAt = Value(createdAt);
  static Insertable<Artwork> custom({
    Expression<String>? id,
    Expression<String>? artworkKey,
    Expression<String>? localPath,
    Expression<String>? mimeType,
    Expression<int>? width,
    Expression<int>? height,
    Expression<String>? dominantColorHex,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (artworkKey != null) 'artwork_key': artworkKey,
      if (localPath != null) 'local_path': localPath,
      if (mimeType != null) 'mime_type': mimeType,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (dominantColorHex != null) 'dominant_color_hex': dominantColorHex,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ArtworksCompanion copyWith({
    Value<String>? id,
    Value<String>? artworkKey,
    Value<String>? localPath,
    Value<String?>? mimeType,
    Value<int?>? width,
    Value<int?>? height,
    Value<String?>? dominantColorHex,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return ArtworksCompanion(
      id: id ?? this.id,
      artworkKey: artworkKey ?? this.artworkKey,
      localPath: localPath ?? this.localPath,
      mimeType: mimeType ?? this.mimeType,
      width: width ?? this.width,
      height: height ?? this.height,
      dominantColorHex: dominantColorHex ?? this.dominantColorHex,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (artworkKey.present) {
      map['artwork_key'] = Variable<String>(artworkKey.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (mimeType.present) {
      map['mime_type'] = Variable<String>(mimeType.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (dominantColorHex.present) {
      map['dominant_color_hex'] = Variable<String>(dominantColorHex.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ArtworksCompanion(')
          ..write('id: $id, ')
          ..write('artworkKey: $artworkKey, ')
          ..write('localPath: $localPath, ')
          ..write('mimeType: $mimeType, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('dominantColorHex: $dominantColorHex, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSetting extends DataClass implements Insertable<AppSetting> {
  final String key;
  final String value;
  const AppSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSetting copyWith({String? key, String? value}) =>
      AppSetting(key: key ?? this.key, value: value ?? this.value);
  AppSetting copyWithCompanion(AppSettingsCompanion data) {
    return AppSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSetting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaybackStatesTable extends PlaybackStates
    with TableInfo<$PlaybackStatesTable, PlaybackState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaybackStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _currentTrackIdMeta = const VerificationMeta(
    'currentTrackId',
  );
  @override
  late final GeneratedColumn<String> currentTrackId = GeneratedColumn<String>(
    'current_track_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _positionMsMeta = const VerificationMeta(
    'positionMs',
  );
  @override
  late final GeneratedColumn<int> positionMs = GeneratedColumn<int>(
    'position_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _isPlayingMeta = const VerificationMeta(
    'isPlaying',
  );
  @override
  late final GeneratedColumn<bool> isPlaying = GeneratedColumn<bool>(
    'is_playing',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_playing" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _shuffleModeMeta = const VerificationMeta(
    'shuffleMode',
  );
  @override
  late final GeneratedColumn<bool> shuffleMode = GeneratedColumn<bool>(
    'shuffle_mode',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("shuffle_mode" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _repeatModeMeta = const VerificationMeta(
    'repeatMode',
  );
  @override
  late final GeneratedColumn<String> repeatMode = GeneratedColumn<String>(
    'repeat_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('off'),
  );
  static const VerificationMeta _queueIndexMeta = const VerificationMeta(
    'queueIndex',
  );
  @override
  late final GeneratedColumn<int> queueIndex = GeneratedColumn<int>(
    'queue_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    currentTrackId,
    positionMs,
    durationMs,
    isPlaying,
    shuffleMode,
    repeatMode,
    queueIndex,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playback_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlaybackState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('current_track_id')) {
      context.handle(
        _currentTrackIdMeta,
        currentTrackId.isAcceptableOrUnknown(
          data['current_track_id']!,
          _currentTrackIdMeta,
        ),
      );
    }
    if (data.containsKey('position_ms')) {
      context.handle(
        _positionMsMeta,
        positionMs.isAcceptableOrUnknown(data['position_ms']!, _positionMsMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('is_playing')) {
      context.handle(
        _isPlayingMeta,
        isPlaying.isAcceptableOrUnknown(data['is_playing']!, _isPlayingMeta),
      );
    }
    if (data.containsKey('shuffle_mode')) {
      context.handle(
        _shuffleModeMeta,
        shuffleMode.isAcceptableOrUnknown(
          data['shuffle_mode']!,
          _shuffleModeMeta,
        ),
      );
    }
    if (data.containsKey('repeat_mode')) {
      context.handle(
        _repeatModeMeta,
        repeatMode.isAcceptableOrUnknown(data['repeat_mode']!, _repeatModeMeta),
      );
    }
    if (data.containsKey('queue_index')) {
      context.handle(
        _queueIndexMeta,
        queueIndex.isAcceptableOrUnknown(data['queue_index']!, _queueIndexMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlaybackState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlaybackState(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      currentTrackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}current_track_id'],
      ),
      positionMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      isPlaying: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_playing'],
      )!,
      shuffleMode: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}shuffle_mode'],
      )!,
      repeatMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repeat_mode'],
      )!,
      queueIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}queue_index'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $PlaybackStatesTable createAlias(String alias) {
    return $PlaybackStatesTable(attachedDatabase, alias);
  }
}

class PlaybackState extends DataClass implements Insertable<PlaybackState> {
  final String id;
  final String? currentTrackId;
  final int positionMs;
  final int durationMs;
  final bool isPlaying;
  final bool shuffleMode;
  final String repeatMode;
  final int queueIndex;
  final DateTime updatedAt;
  const PlaybackState({
    required this.id,
    this.currentTrackId,
    required this.positionMs,
    required this.durationMs,
    required this.isPlaying,
    required this.shuffleMode,
    required this.repeatMode,
    required this.queueIndex,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || currentTrackId != null) {
      map['current_track_id'] = Variable<String>(currentTrackId);
    }
    map['position_ms'] = Variable<int>(positionMs);
    map['duration_ms'] = Variable<int>(durationMs);
    map['is_playing'] = Variable<bool>(isPlaying);
    map['shuffle_mode'] = Variable<bool>(shuffleMode);
    map['repeat_mode'] = Variable<String>(repeatMode);
    map['queue_index'] = Variable<int>(queueIndex);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  PlaybackStatesCompanion toCompanion(bool nullToAbsent) {
    return PlaybackStatesCompanion(
      id: Value(id),
      currentTrackId: currentTrackId == null && nullToAbsent
          ? const Value.absent()
          : Value(currentTrackId),
      positionMs: Value(positionMs),
      durationMs: Value(durationMs),
      isPlaying: Value(isPlaying),
      shuffleMode: Value(shuffleMode),
      repeatMode: Value(repeatMode),
      queueIndex: Value(queueIndex),
      updatedAt: Value(updatedAt),
    );
  }

  factory PlaybackState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlaybackState(
      id: serializer.fromJson<String>(json['id']),
      currentTrackId: serializer.fromJson<String?>(json['currentTrackId']),
      positionMs: serializer.fromJson<int>(json['positionMs']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      isPlaying: serializer.fromJson<bool>(json['isPlaying']),
      shuffleMode: serializer.fromJson<bool>(json['shuffleMode']),
      repeatMode: serializer.fromJson<String>(json['repeatMode']),
      queueIndex: serializer.fromJson<int>(json['queueIndex']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'currentTrackId': serializer.toJson<String?>(currentTrackId),
      'positionMs': serializer.toJson<int>(positionMs),
      'durationMs': serializer.toJson<int>(durationMs),
      'isPlaying': serializer.toJson<bool>(isPlaying),
      'shuffleMode': serializer.toJson<bool>(shuffleMode),
      'repeatMode': serializer.toJson<String>(repeatMode),
      'queueIndex': serializer.toJson<int>(queueIndex),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  PlaybackState copyWith({
    String? id,
    Value<String?> currentTrackId = const Value.absent(),
    int? positionMs,
    int? durationMs,
    bool? isPlaying,
    bool? shuffleMode,
    String? repeatMode,
    int? queueIndex,
    DateTime? updatedAt,
  }) => PlaybackState(
    id: id ?? this.id,
    currentTrackId: currentTrackId.present
        ? currentTrackId.value
        : this.currentTrackId,
    positionMs: positionMs ?? this.positionMs,
    durationMs: durationMs ?? this.durationMs,
    isPlaying: isPlaying ?? this.isPlaying,
    shuffleMode: shuffleMode ?? this.shuffleMode,
    repeatMode: repeatMode ?? this.repeatMode,
    queueIndex: queueIndex ?? this.queueIndex,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  PlaybackState copyWithCompanion(PlaybackStatesCompanion data) {
    return PlaybackState(
      id: data.id.present ? data.id.value : this.id,
      currentTrackId: data.currentTrackId.present
          ? data.currentTrackId.value
          : this.currentTrackId,
      positionMs: data.positionMs.present
          ? data.positionMs.value
          : this.positionMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      isPlaying: data.isPlaying.present ? data.isPlaying.value : this.isPlaying,
      shuffleMode: data.shuffleMode.present
          ? data.shuffleMode.value
          : this.shuffleMode,
      repeatMode: data.repeatMode.present
          ? data.repeatMode.value
          : this.repeatMode,
      queueIndex: data.queueIndex.present
          ? data.queueIndex.value
          : this.queueIndex,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackState(')
          ..write('id: $id, ')
          ..write('currentTrackId: $currentTrackId, ')
          ..write('positionMs: $positionMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('isPlaying: $isPlaying, ')
          ..write('shuffleMode: $shuffleMode, ')
          ..write('repeatMode: $repeatMode, ')
          ..write('queueIndex: $queueIndex, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    currentTrackId,
    positionMs,
    durationMs,
    isPlaying,
    shuffleMode,
    repeatMode,
    queueIndex,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlaybackState &&
          other.id == this.id &&
          other.currentTrackId == this.currentTrackId &&
          other.positionMs == this.positionMs &&
          other.durationMs == this.durationMs &&
          other.isPlaying == this.isPlaying &&
          other.shuffleMode == this.shuffleMode &&
          other.repeatMode == this.repeatMode &&
          other.queueIndex == this.queueIndex &&
          other.updatedAt == this.updatedAt);
}

class PlaybackStatesCompanion extends UpdateCompanion<PlaybackState> {
  final Value<String> id;
  final Value<String?> currentTrackId;
  final Value<int> positionMs;
  final Value<int> durationMs;
  final Value<bool> isPlaying;
  final Value<bool> shuffleMode;
  final Value<String> repeatMode;
  final Value<int> queueIndex;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const PlaybackStatesCompanion({
    this.id = const Value.absent(),
    this.currentTrackId = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isPlaying = const Value.absent(),
    this.shuffleMode = const Value.absent(),
    this.repeatMode = const Value.absent(),
    this.queueIndex = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaybackStatesCompanion.insert({
    required String id,
    this.currentTrackId = const Value.absent(),
    this.positionMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.isPlaying = const Value.absent(),
    this.shuffleMode = const Value.absent(),
    this.repeatMode = const Value.absent(),
    this.queueIndex = const Value.absent(),
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       updatedAt = Value(updatedAt);
  static Insertable<PlaybackState> custom({
    Expression<String>? id,
    Expression<String>? currentTrackId,
    Expression<int>? positionMs,
    Expression<int>? durationMs,
    Expression<bool>? isPlaying,
    Expression<bool>? shuffleMode,
    Expression<String>? repeatMode,
    Expression<int>? queueIndex,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (currentTrackId != null) 'current_track_id': currentTrackId,
      if (positionMs != null) 'position_ms': positionMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (isPlaying != null) 'is_playing': isPlaying,
      if (shuffleMode != null) 'shuffle_mode': shuffleMode,
      if (repeatMode != null) 'repeat_mode': repeatMode,
      if (queueIndex != null) 'queue_index': queueIndex,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaybackStatesCompanion copyWith({
    Value<String>? id,
    Value<String?>? currentTrackId,
    Value<int>? positionMs,
    Value<int>? durationMs,
    Value<bool>? isPlaying,
    Value<bool>? shuffleMode,
    Value<String>? repeatMode,
    Value<int>? queueIndex,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return PlaybackStatesCompanion(
      id: id ?? this.id,
      currentTrackId: currentTrackId ?? this.currentTrackId,
      positionMs: positionMs ?? this.positionMs,
      durationMs: durationMs ?? this.durationMs,
      isPlaying: isPlaying ?? this.isPlaying,
      shuffleMode: shuffleMode ?? this.shuffleMode,
      repeatMode: repeatMode ?? this.repeatMode,
      queueIndex: queueIndex ?? this.queueIndex,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (currentTrackId.present) {
      map['current_track_id'] = Variable<String>(currentTrackId.value);
    }
    if (positionMs.present) {
      map['position_ms'] = Variable<int>(positionMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (isPlaying.present) {
      map['is_playing'] = Variable<bool>(isPlaying.value);
    }
    if (shuffleMode.present) {
      map['shuffle_mode'] = Variable<bool>(shuffleMode.value);
    }
    if (repeatMode.present) {
      map['repeat_mode'] = Variable<String>(repeatMode.value);
    }
    if (queueIndex.present) {
      map['queue_index'] = Variable<int>(queueIndex.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaybackStatesCompanion(')
          ..write('id: $id, ')
          ..write('currentTrackId: $currentTrackId, ')
          ..write('positionMs: $positionMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('isPlaying: $isPlaying, ')
          ..write('shuffleMode: $shuffleMode, ')
          ..write('repeatMode: $repeatMode, ')
          ..write('queueIndex: $queueIndex, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LyricsTable extends Lyrics with TableInfo<$LyricsTable, LyricRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LyricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isSynchronizedMeta = const VerificationMeta(
    'isSynchronized',
  );
  @override
  late final GeneratedColumn<bool> isSynchronized = GeneratedColumn<bool>(
    'is_synchronized',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_synchronized" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _rawTextMeta = const VerificationMeta(
    'rawText',
  );
  @override
  late final GeneratedColumn<String> rawText = GeneratedColumn<String>(
    'raw_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _offsetMsMeta = const VerificationMeta(
    'offsetMs',
  );
  @override
  late final GeneratedColumn<int> offsetMs = GeneratedColumn<int>(
    'offset_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    source,
    isSynchronized,
    rawText,
    offsetMs,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lyrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<LyricRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('is_synchronized')) {
      context.handle(
        _isSynchronizedMeta,
        isSynchronized.isAcceptableOrUnknown(
          data['is_synchronized']!,
          _isSynchronizedMeta,
        ),
      );
    }
    if (data.containsKey('raw_text')) {
      context.handle(
        _rawTextMeta,
        rawText.isAcceptableOrUnknown(data['raw_text']!, _rawTextMeta),
      );
    }
    if (data.containsKey('offset_ms')) {
      context.handle(
        _offsetMsMeta,
        offsetMs.isAcceptableOrUnknown(data['offset_ms']!, _offsetMsMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LyricRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LyricRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      isSynchronized: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_synchronized'],
      )!,
      rawText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_text'],
      ),
      offsetMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}offset_ms'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LyricsTable createAlias(String alias) {
    return $LyricsTable(attachedDatabase, alias);
  }
}

class LyricRow extends DataClass implements Insertable<LyricRow> {
  final String id;
  final String trackId;
  final String source;
  final bool isSynchronized;
  final String? rawText;
  final int offsetMs;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LyricRow({
    required this.id,
    required this.trackId,
    required this.source,
    required this.isSynchronized,
    this.rawText,
    required this.offsetMs,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['track_id'] = Variable<String>(trackId);
    map['source'] = Variable<String>(source);
    map['is_synchronized'] = Variable<bool>(isSynchronized);
    if (!nullToAbsent || rawText != null) {
      map['raw_text'] = Variable<String>(rawText);
    }
    map['offset_ms'] = Variable<int>(offsetMs);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LyricsCompanion toCompanion(bool nullToAbsent) {
    return LyricsCompanion(
      id: Value(id),
      trackId: Value(trackId),
      source: Value(source),
      isSynchronized: Value(isSynchronized),
      rawText: rawText == null && nullToAbsent
          ? const Value.absent()
          : Value(rawText),
      offsetMs: Value(offsetMs),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LyricRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LyricRow(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      source: serializer.fromJson<String>(json['source']),
      isSynchronized: serializer.fromJson<bool>(json['isSynchronized']),
      rawText: serializer.fromJson<String?>(json['rawText']),
      offsetMs: serializer.fromJson<int>(json['offsetMs']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String>(trackId),
      'source': serializer.toJson<String>(source),
      'isSynchronized': serializer.toJson<bool>(isSynchronized),
      'rawText': serializer.toJson<String?>(rawText),
      'offsetMs': serializer.toJson<int>(offsetMs),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LyricRow copyWith({
    String? id,
    String? trackId,
    String? source,
    bool? isSynchronized,
    Value<String?> rawText = const Value.absent(),
    int? offsetMs,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LyricRow(
    id: id ?? this.id,
    trackId: trackId ?? this.trackId,
    source: source ?? this.source,
    isSynchronized: isSynchronized ?? this.isSynchronized,
    rawText: rawText.present ? rawText.value : this.rawText,
    offsetMs: offsetMs ?? this.offsetMs,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LyricRow copyWithCompanion(LyricsCompanion data) {
    return LyricRow(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      source: data.source.present ? data.source.value : this.source,
      isSynchronized: data.isSynchronized.present
          ? data.isSynchronized.value
          : this.isSynchronized,
      rawText: data.rawText.present ? data.rawText.value : this.rawText,
      offsetMs: data.offsetMs.present ? data.offsetMs.value : this.offsetMs,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LyricRow(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('source: $source, ')
          ..write('isSynchronized: $isSynchronized, ')
          ..write('rawText: $rawText, ')
          ..write('offsetMs: $offsetMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    source,
    isSynchronized,
    rawText,
    offsetMs,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LyricRow &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.source == this.source &&
          other.isSynchronized == this.isSynchronized &&
          other.rawText == this.rawText &&
          other.offsetMs == this.offsetMs &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LyricsCompanion extends UpdateCompanion<LyricRow> {
  final Value<String> id;
  final Value<String> trackId;
  final Value<String> source;
  final Value<bool> isSynchronized;
  final Value<String?> rawText;
  final Value<int> offsetMs;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LyricsCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.source = const Value.absent(),
    this.isSynchronized = const Value.absent(),
    this.rawText = const Value.absent(),
    this.offsetMs = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LyricsCompanion.insert({
    required String id,
    required String trackId,
    required String source,
    this.isSynchronized = const Value.absent(),
    this.rawText = const Value.absent(),
    this.offsetMs = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackId = Value(trackId),
       source = Value(source),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LyricRow> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<String>? source,
    Expression<bool>? isSynchronized,
    Expression<String>? rawText,
    Expression<int>? offsetMs,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (source != null) 'source': source,
      if (isSynchronized != null) 'is_synchronized': isSynchronized,
      if (rawText != null) 'raw_text': rawText,
      if (offsetMs != null) 'offset_ms': offsetMs,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LyricsCompanion copyWith({
    Value<String>? id,
    Value<String>? trackId,
    Value<String>? source,
    Value<bool>? isSynchronized,
    Value<String?>? rawText,
    Value<int>? offsetMs,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LyricsCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      source: source ?? this.source,
      isSynchronized: isSynchronized ?? this.isSynchronized,
      rawText: rawText ?? this.rawText,
      offsetMs: offsetMs ?? this.offsetMs,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (isSynchronized.present) {
      map['is_synchronized'] = Variable<bool>(isSynchronized.value);
    }
    if (rawText.present) {
      map['raw_text'] = Variable<String>(rawText.value);
    }
    if (offsetMs.present) {
      map['offset_ms'] = Variable<int>(offsetMs.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LyricsCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('source: $source, ')
          ..write('isSynchronized: $isSynchronized, ')
          ..write('rawText: $rawText, ')
          ..write('offsetMs: $offsetMs, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $OnlineLyricsTable extends OnlineLyrics
    with TableInfo<$OnlineLyricsTable, OnlineLyricRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $OnlineLyricsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
    'source',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _metadataKeyMeta = const VerificationMeta(
    'metadataKey',
  );
  @override
  late final GeneratedColumn<String> metadataKey = GeneratedColumn<String>(
    'metadata_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _rawTextMeta = const VerificationMeta(
    'rawText',
  );
  @override
  late final GeneratedColumn<String> rawText = GeneratedColumn<String>(
    'raw_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [trackId, source, metadataKey, rawText];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'online_lyrics';
  @override
  VerificationContext validateIntegrity(
    Insertable<OnlineLyricRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('source')) {
      context.handle(
        _sourceMeta,
        source.isAcceptableOrUnknown(data['source']!, _sourceMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('metadata_key')) {
      context.handle(
        _metadataKeyMeta,
        metadataKey.isAcceptableOrUnknown(
          data['metadata_key']!,
          _metadataKeyMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_metadataKeyMeta);
    }
    if (data.containsKey('raw_text')) {
      context.handle(
        _rawTextMeta,
        rawText.isAcceptableOrUnknown(data['raw_text']!, _rawTextMeta),
      );
    } else if (isInserting) {
      context.missing(_rawTextMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId, source, metadataKey};
  @override
  OnlineLyricRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return OnlineLyricRow(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      source: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source'],
      )!,
      metadataKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_key'],
      )!,
      rawText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_text'],
      )!,
    );
  }

  @override
  $OnlineLyricsTable createAlias(String alias) {
    return $OnlineLyricsTable(attachedDatabase, alias);
  }
}

class OnlineLyricRow extends DataClass implements Insertable<OnlineLyricRow> {
  final String trackId;
  final String source;
  final String metadataKey;
  final String rawText;
  const OnlineLyricRow({
    required this.trackId,
    required this.source,
    required this.metadataKey,
    required this.rawText,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['source'] = Variable<String>(source);
    map['metadata_key'] = Variable<String>(metadataKey);
    map['raw_text'] = Variable<String>(rawText);
    return map;
  }

  OnlineLyricsCompanion toCompanion(bool nullToAbsent) {
    return OnlineLyricsCompanion(
      trackId: Value(trackId),
      source: Value(source),
      metadataKey: Value(metadataKey),
      rawText: Value(rawText),
    );
  }

  factory OnlineLyricRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return OnlineLyricRow(
      trackId: serializer.fromJson<String>(json['trackId']),
      source: serializer.fromJson<String>(json['source']),
      metadataKey: serializer.fromJson<String>(json['metadataKey']),
      rawText: serializer.fromJson<String>(json['rawText']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'source': serializer.toJson<String>(source),
      'metadataKey': serializer.toJson<String>(metadataKey),
      'rawText': serializer.toJson<String>(rawText),
    };
  }

  OnlineLyricRow copyWith({
    String? trackId,
    String? source,
    String? metadataKey,
    String? rawText,
  }) => OnlineLyricRow(
    trackId: trackId ?? this.trackId,
    source: source ?? this.source,
    metadataKey: metadataKey ?? this.metadataKey,
    rawText: rawText ?? this.rawText,
  );
  OnlineLyricRow copyWithCompanion(OnlineLyricsCompanion data) {
    return OnlineLyricRow(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      source: data.source.present ? data.source.value : this.source,
      metadataKey: data.metadataKey.present
          ? data.metadataKey.value
          : this.metadataKey,
      rawText: data.rawText.present ? data.rawText.value : this.rawText,
    );
  }

  @override
  String toString() {
    return (StringBuffer('OnlineLyricRow(')
          ..write('trackId: $trackId, ')
          ..write('source: $source, ')
          ..write('metadataKey: $metadataKey, ')
          ..write('rawText: $rawText')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(trackId, source, metadataKey, rawText);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is OnlineLyricRow &&
          other.trackId == this.trackId &&
          other.source == this.source &&
          other.metadataKey == this.metadataKey &&
          other.rawText == this.rawText);
}

class OnlineLyricsCompanion extends UpdateCompanion<OnlineLyricRow> {
  final Value<String> trackId;
  final Value<String> source;
  final Value<String> metadataKey;
  final Value<String> rawText;
  final Value<int> rowid;
  const OnlineLyricsCompanion({
    this.trackId = const Value.absent(),
    this.source = const Value.absent(),
    this.metadataKey = const Value.absent(),
    this.rawText = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  OnlineLyricsCompanion.insert({
    required String trackId,
    required String source,
    required String metadataKey,
    required String rawText,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       source = Value(source),
       metadataKey = Value(metadataKey),
       rawText = Value(rawText);
  static Insertable<OnlineLyricRow> custom({
    Expression<String>? trackId,
    Expression<String>? source,
    Expression<String>? metadataKey,
    Expression<String>? rawText,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (source != null) 'source': source,
      if (metadataKey != null) 'metadata_key': metadataKey,
      if (rawText != null) 'raw_text': rawText,
      if (rowid != null) 'rowid': rowid,
    });
  }

  OnlineLyricsCompanion copyWith({
    Value<String>? trackId,
    Value<String>? source,
    Value<String>? metadataKey,
    Value<String>? rawText,
    Value<int>? rowid,
  }) {
    return OnlineLyricsCompanion(
      trackId: trackId ?? this.trackId,
      source: source ?? this.source,
      metadataKey: metadataKey ?? this.metadataKey,
      rawText: rawText ?? this.rawText,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (metadataKey.present) {
      map['metadata_key'] = Variable<String>(metadataKey.value);
    }
    if (rawText.present) {
      map['raw_text'] = Variable<String>(rawText.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('OnlineLyricsCompanion(')
          ..write('trackId: $trackId, ')
          ..write('source: $source, ')
          ..write('metadataKey: $metadataKey, ')
          ..write('rawText: $rawText, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LyricLinesTable extends LyricLines
    with TableInfo<$LyricLinesTable, LyricLineRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LyricLinesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lyricsIdMeta = const VerificationMeta(
    'lyricsId',
  );
  @override
  late final GeneratedColumn<String> lyricsId = GeneratedColumn<String>(
    'lyrics_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMsMeta = const VerificationMeta(
    'timestampMs',
  );
  @override
  late final GeneratedColumn<int> timestampMs = GeneratedColumn<int>(
    'timestamp_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sequenceMeta = const VerificationMeta(
    'sequence',
  );
  @override
  late final GeneratedColumn<int> sequence = GeneratedColumn<int>(
    'sequence',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    lyricsId,
    timestampMs,
    content,
    sequence,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lyric_lines';
  @override
  VerificationContext validateIntegrity(
    Insertable<LyricLineRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('lyrics_id')) {
      context.handle(
        _lyricsIdMeta,
        lyricsId.isAcceptableOrUnknown(data['lyrics_id']!, _lyricsIdMeta),
      );
    } else if (isInserting) {
      context.missing(_lyricsIdMeta);
    }
    if (data.containsKey('timestamp_ms')) {
      context.handle(
        _timestampMsMeta,
        timestampMs.isAcceptableOrUnknown(
          data['timestamp_ms']!,
          _timestampMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timestampMsMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['text']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('sequence')) {
      context.handle(
        _sequenceMeta,
        sequence.isAcceptableOrUnknown(data['sequence']!, _sequenceMeta),
      );
    } else if (isInserting) {
      context.missing(_sequenceMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LyricLineRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LyricLineRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      lyricsId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lyrics_id'],
      )!,
      timestampMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp_ms'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      sequence: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sequence'],
      )!,
    );
  }

  @override
  $LyricLinesTable createAlias(String alias) {
    return $LyricLinesTable(attachedDatabase, alias);
  }
}

class LyricLineRow extends DataClass implements Insertable<LyricLineRow> {
  final String id;
  final String lyricsId;
  final int timestampMs;
  final String content;
  final int sequence;
  const LyricLineRow({
    required this.id,
    required this.lyricsId,
    required this.timestampMs,
    required this.content,
    required this.sequence,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['lyrics_id'] = Variable<String>(lyricsId);
    map['timestamp_ms'] = Variable<int>(timestampMs);
    map['text'] = Variable<String>(content);
    map['sequence'] = Variable<int>(sequence);
    return map;
  }

  LyricLinesCompanion toCompanion(bool nullToAbsent) {
    return LyricLinesCompanion(
      id: Value(id),
      lyricsId: Value(lyricsId),
      timestampMs: Value(timestampMs),
      content: Value(content),
      sequence: Value(sequence),
    );
  }

  factory LyricLineRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LyricLineRow(
      id: serializer.fromJson<String>(json['id']),
      lyricsId: serializer.fromJson<String>(json['lyricsId']),
      timestampMs: serializer.fromJson<int>(json['timestampMs']),
      content: serializer.fromJson<String>(json['content']),
      sequence: serializer.fromJson<int>(json['sequence']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'lyricsId': serializer.toJson<String>(lyricsId),
      'timestampMs': serializer.toJson<int>(timestampMs),
      'content': serializer.toJson<String>(content),
      'sequence': serializer.toJson<int>(sequence),
    };
  }

  LyricLineRow copyWith({
    String? id,
    String? lyricsId,
    int? timestampMs,
    String? content,
    int? sequence,
  }) => LyricLineRow(
    id: id ?? this.id,
    lyricsId: lyricsId ?? this.lyricsId,
    timestampMs: timestampMs ?? this.timestampMs,
    content: content ?? this.content,
    sequence: sequence ?? this.sequence,
  );
  LyricLineRow copyWithCompanion(LyricLinesCompanion data) {
    return LyricLineRow(
      id: data.id.present ? data.id.value : this.id,
      lyricsId: data.lyricsId.present ? data.lyricsId.value : this.lyricsId,
      timestampMs: data.timestampMs.present
          ? data.timestampMs.value
          : this.timestampMs,
      content: data.content.present ? data.content.value : this.content,
      sequence: data.sequence.present ? data.sequence.value : this.sequence,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LyricLineRow(')
          ..write('id: $id, ')
          ..write('lyricsId: $lyricsId, ')
          ..write('timestampMs: $timestampMs, ')
          ..write('content: $content, ')
          ..write('sequence: $sequence')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, lyricsId, timestampMs, content, sequence);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LyricLineRow &&
          other.id == this.id &&
          other.lyricsId == this.lyricsId &&
          other.timestampMs == this.timestampMs &&
          other.content == this.content &&
          other.sequence == this.sequence);
}

class LyricLinesCompanion extends UpdateCompanion<LyricLineRow> {
  final Value<String> id;
  final Value<String> lyricsId;
  final Value<int> timestampMs;
  final Value<String> content;
  final Value<int> sequence;
  final Value<int> rowid;
  const LyricLinesCompanion({
    this.id = const Value.absent(),
    this.lyricsId = const Value.absent(),
    this.timestampMs = const Value.absent(),
    this.content = const Value.absent(),
    this.sequence = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LyricLinesCompanion.insert({
    required String id,
    required String lyricsId,
    required int timestampMs,
    required String content,
    required int sequence,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       lyricsId = Value(lyricsId),
       timestampMs = Value(timestampMs),
       content = Value(content),
       sequence = Value(sequence);
  static Insertable<LyricLineRow> custom({
    Expression<String>? id,
    Expression<String>? lyricsId,
    Expression<int>? timestampMs,
    Expression<String>? content,
    Expression<int>? sequence,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (lyricsId != null) 'lyrics_id': lyricsId,
      if (timestampMs != null) 'timestamp_ms': timestampMs,
      if (content != null) 'text': content,
      if (sequence != null) 'sequence': sequence,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LyricLinesCompanion copyWith({
    Value<String>? id,
    Value<String>? lyricsId,
    Value<int>? timestampMs,
    Value<String>? content,
    Value<int>? sequence,
    Value<int>? rowid,
  }) {
    return LyricLinesCompanion(
      id: id ?? this.id,
      lyricsId: lyricsId ?? this.lyricsId,
      timestampMs: timestampMs ?? this.timestampMs,
      content: content ?? this.content,
      sequence: sequence ?? this.sequence,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (lyricsId.present) {
      map['lyrics_id'] = Variable<String>(lyricsId.value);
    }
    if (timestampMs.present) {
      map['timestamp_ms'] = Variable<int>(timestampMs.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (sequence.present) {
      map['sequence'] = Variable<int>(sequence.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LyricLinesCompanion(')
          ..write('id: $id, ')
          ..write('lyricsId: $lyricsId, ')
          ..write('timestampMs: $timestampMs, ')
          ..write('content: $content, ')
          ..write('sequence: $sequence, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LyricWordsTable extends LyricWords
    with TableInfo<$LyricWordsTable, LyricWordRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LyricWordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lineIdMeta = const VerificationMeta('lineId');
  @override
  late final GeneratedColumn<String> lineId = GeneratedColumn<String>(
    'line_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _wordIndexMeta = const VerificationMeta(
    'wordIndex',
  );
  @override
  late final GeneratedColumn<int> wordIndex = GeneratedColumn<int>(
    'word_index',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startMsMeta = const VerificationMeta(
    'startMs',
  );
  @override
  late final GeneratedColumn<int> startMs = GeneratedColumn<int>(
    'start_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _endMsMeta = const VerificationMeta('endMs');
  @override
  late final GeneratedColumn<int> endMs = GeneratedColumn<int>(
    'end_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    lineId,
    wordIndex,
    content,
    startMs,
    endMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lyric_words';
  @override
  VerificationContext validateIntegrity(
    Insertable<LyricWordRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('line_id')) {
      context.handle(
        _lineIdMeta,
        lineId.isAcceptableOrUnknown(data['line_id']!, _lineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_lineIdMeta);
    }
    if (data.containsKey('word_index')) {
      context.handle(
        _wordIndexMeta,
        wordIndex.isAcceptableOrUnknown(data['word_index']!, _wordIndexMeta),
      );
    } else if (isInserting) {
      context.missing(_wordIndexMeta);
    }
    if (data.containsKey('text')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['text']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('start_ms')) {
      context.handle(
        _startMsMeta,
        startMs.isAcceptableOrUnknown(data['start_ms']!, _startMsMeta),
      );
    } else if (isInserting) {
      context.missing(_startMsMeta);
    }
    if (data.containsKey('end_ms')) {
      context.handle(
        _endMsMeta,
        endMs.isAcceptableOrUnknown(data['end_ms']!, _endMsMeta),
      );
    } else if (isInserting) {
      context.missing(_endMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LyricWordRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LyricWordRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      lineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}line_id'],
      )!,
      wordIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}word_index'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}text'],
      )!,
      startMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_ms'],
      )!,
      endMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_ms'],
      )!,
    );
  }

  @override
  $LyricWordsTable createAlias(String alias) {
    return $LyricWordsTable(attachedDatabase, alias);
  }
}

class LyricWordRow extends DataClass implements Insertable<LyricWordRow> {
  final String id;
  final String lineId;
  final int wordIndex;
  final String content;
  final int startMs;
  final int endMs;
  const LyricWordRow({
    required this.id,
    required this.lineId,
    required this.wordIndex,
    required this.content,
    required this.startMs,
    required this.endMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['line_id'] = Variable<String>(lineId);
    map['word_index'] = Variable<int>(wordIndex);
    map['text'] = Variable<String>(content);
    map['start_ms'] = Variable<int>(startMs);
    map['end_ms'] = Variable<int>(endMs);
    return map;
  }

  LyricWordsCompanion toCompanion(bool nullToAbsent) {
    return LyricWordsCompanion(
      id: Value(id),
      lineId: Value(lineId),
      wordIndex: Value(wordIndex),
      content: Value(content),
      startMs: Value(startMs),
      endMs: Value(endMs),
    );
  }

  factory LyricWordRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LyricWordRow(
      id: serializer.fromJson<String>(json['id']),
      lineId: serializer.fromJson<String>(json['lineId']),
      wordIndex: serializer.fromJson<int>(json['wordIndex']),
      content: serializer.fromJson<String>(json['content']),
      startMs: serializer.fromJson<int>(json['startMs']),
      endMs: serializer.fromJson<int>(json['endMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'lineId': serializer.toJson<String>(lineId),
      'wordIndex': serializer.toJson<int>(wordIndex),
      'content': serializer.toJson<String>(content),
      'startMs': serializer.toJson<int>(startMs),
      'endMs': serializer.toJson<int>(endMs),
    };
  }

  LyricWordRow copyWith({
    String? id,
    String? lineId,
    int? wordIndex,
    String? content,
    int? startMs,
    int? endMs,
  }) => LyricWordRow(
    id: id ?? this.id,
    lineId: lineId ?? this.lineId,
    wordIndex: wordIndex ?? this.wordIndex,
    content: content ?? this.content,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
  );
  LyricWordRow copyWithCompanion(LyricWordsCompanion data) {
    return LyricWordRow(
      id: data.id.present ? data.id.value : this.id,
      lineId: data.lineId.present ? data.lineId.value : this.lineId,
      wordIndex: data.wordIndex.present ? data.wordIndex.value : this.wordIndex,
      content: data.content.present ? data.content.value : this.content,
      startMs: data.startMs.present ? data.startMs.value : this.startMs,
      endMs: data.endMs.present ? data.endMs.value : this.endMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LyricWordRow(')
          ..write('id: $id, ')
          ..write('lineId: $lineId, ')
          ..write('wordIndex: $wordIndex, ')
          ..write('content: $content, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, lineId, wordIndex, content, startMs, endMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LyricWordRow &&
          other.id == this.id &&
          other.lineId == this.lineId &&
          other.wordIndex == this.wordIndex &&
          other.content == this.content &&
          other.startMs == this.startMs &&
          other.endMs == this.endMs);
}

class LyricWordsCompanion extends UpdateCompanion<LyricWordRow> {
  final Value<String> id;
  final Value<String> lineId;
  final Value<int> wordIndex;
  final Value<String> content;
  final Value<int> startMs;
  final Value<int> endMs;
  final Value<int> rowid;
  const LyricWordsCompanion({
    this.id = const Value.absent(),
    this.lineId = const Value.absent(),
    this.wordIndex = const Value.absent(),
    this.content = const Value.absent(),
    this.startMs = const Value.absent(),
    this.endMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LyricWordsCompanion.insert({
    required String id,
    required String lineId,
    required int wordIndex,
    required String content,
    required int startMs,
    required int endMs,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       lineId = Value(lineId),
       wordIndex = Value(wordIndex),
       content = Value(content),
       startMs = Value(startMs),
       endMs = Value(endMs);
  static Insertable<LyricWordRow> custom({
    Expression<String>? id,
    Expression<String>? lineId,
    Expression<int>? wordIndex,
    Expression<String>? content,
    Expression<int>? startMs,
    Expression<int>? endMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (lineId != null) 'line_id': lineId,
      if (wordIndex != null) 'word_index': wordIndex,
      if (content != null) 'text': content,
      if (startMs != null) 'start_ms': startMs,
      if (endMs != null) 'end_ms': endMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LyricWordsCompanion copyWith({
    Value<String>? id,
    Value<String>? lineId,
    Value<int>? wordIndex,
    Value<String>? content,
    Value<int>? startMs,
    Value<int>? endMs,
    Value<int>? rowid,
  }) {
    return LyricWordsCompanion(
      id: id ?? this.id,
      lineId: lineId ?? this.lineId,
      wordIndex: wordIndex ?? this.wordIndex,
      content: content ?? this.content,
      startMs: startMs ?? this.startMs,
      endMs: endMs ?? this.endMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (lineId.present) {
      map['line_id'] = Variable<String>(lineId.value);
    }
    if (wordIndex.present) {
      map['word_index'] = Variable<int>(wordIndex.value);
    }
    if (content.present) {
      map['text'] = Variable<String>(content.value);
    }
    if (startMs.present) {
      map['start_ms'] = Variable<int>(startMs.value);
    }
    if (endMs.present) {
      map['end_ms'] = Variable<int>(endMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LyricWordsCompanion(')
          ..write('id: $id, ')
          ..write('lineId: $lineId, ')
          ..write('wordIndex: $wordIndex, ')
          ..write('content: $content, ')
          ..write('startMs: $startMs, ')
          ..write('endMs: $endMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LastFmAccountsTable extends LastFmAccounts
    with TableInfo<$LastFmAccountsTable, LastFmAccountRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LastFmAccountsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _usernameMeta = const VerificationMeta(
    'username',
  );
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _realNameMeta = const VerificationMeta(
    'realName',
  );
  @override
  late final GeneratedColumn<String> realName = GeneratedColumn<String>(
    'real_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _avatarUrlMeta = const VerificationMeta(
    'avatarUrl',
  );
  @override
  late final GeneratedColumn<String> avatarUrl = GeneratedColumn<String>(
    'avatar_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _profileUrlMeta = const VerificationMeta(
    'profileUrl',
  );
  @override
  late final GeneratedColumn<String> profileUrl = GeneratedColumn<String>(
    'profile_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scrobbleCountMeta = const VerificationMeta(
    'scrobbleCount',
  );
  @override
  late final GeneratedColumn<int> scrobbleCount = GeneratedColumn<int>(
    'scrobble_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastSyncedAtMeta = const VerificationMeta(
    'lastSyncedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
    'last_synced_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    username,
    realName,
    avatarUrl,
    profileUrl,
    scrobbleCount,
    status,
    lastSyncedAt,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'last_fm_accounts';
  @override
  VerificationContext validateIntegrity(
    Insertable<LastFmAccountRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('username')) {
      context.handle(
        _usernameMeta,
        username.isAcceptableOrUnknown(data['username']!, _usernameMeta),
      );
    } else if (isInserting) {
      context.missing(_usernameMeta);
    }
    if (data.containsKey('real_name')) {
      context.handle(
        _realNameMeta,
        realName.isAcceptableOrUnknown(data['real_name']!, _realNameMeta),
      );
    }
    if (data.containsKey('avatar_url')) {
      context.handle(
        _avatarUrlMeta,
        avatarUrl.isAcceptableOrUnknown(data['avatar_url']!, _avatarUrlMeta),
      );
    }
    if (data.containsKey('profile_url')) {
      context.handle(
        _profileUrlMeta,
        profileUrl.isAcceptableOrUnknown(data['profile_url']!, _profileUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_profileUrlMeta);
    }
    if (data.containsKey('scrobble_count')) {
      context.handle(
        _scrobbleCountMeta,
        scrobbleCount.isAcceptableOrUnknown(
          data['scrobble_count']!,
          _scrobbleCountMeta,
        ),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
        _lastSyncedAtMeta,
        lastSyncedAt.isAcceptableOrUnknown(
          data['last_synced_at']!,
          _lastSyncedAtMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LastFmAccountRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LastFmAccountRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      username: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}username'],
      )!,
      realName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}real_name'],
      ),
      avatarUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}avatar_url'],
      ),
      profileUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}profile_url'],
      )!,
      scrobbleCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}scrobble_count'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_synced_at'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LastFmAccountsTable createAlias(String alias) {
    return $LastFmAccountsTable(attachedDatabase, alias);
  }
}

class LastFmAccountRow extends DataClass
    implements Insertable<LastFmAccountRow> {
  final String id;
  final String username;
  final String? realName;
  final String? avatarUrl;
  final String profileUrl;
  final int scrobbleCount;
  final String status;
  final DateTime? lastSyncedAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LastFmAccountRow({
    required this.id,
    required this.username,
    this.realName,
    this.avatarUrl,
    required this.profileUrl,
    required this.scrobbleCount,
    required this.status,
    this.lastSyncedAt,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['username'] = Variable<String>(username);
    if (!nullToAbsent || realName != null) {
      map['real_name'] = Variable<String>(realName);
    }
    if (!nullToAbsent || avatarUrl != null) {
      map['avatar_url'] = Variable<String>(avatarUrl);
    }
    map['profile_url'] = Variable<String>(profileUrl);
    map['scrobble_count'] = Variable<int>(scrobbleCount);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LastFmAccountsCompanion toCompanion(bool nullToAbsent) {
    return LastFmAccountsCompanion(
      id: Value(id),
      username: Value(username),
      realName: realName == null && nullToAbsent
          ? const Value.absent()
          : Value(realName),
      avatarUrl: avatarUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(avatarUrl),
      profileUrl: Value(profileUrl),
      scrobbleCount: Value(scrobbleCount),
      status: Value(status),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LastFmAccountRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LastFmAccountRow(
      id: serializer.fromJson<String>(json['id']),
      username: serializer.fromJson<String>(json['username']),
      realName: serializer.fromJson<String?>(json['realName']),
      avatarUrl: serializer.fromJson<String?>(json['avatarUrl']),
      profileUrl: serializer.fromJson<String>(json['profileUrl']),
      scrobbleCount: serializer.fromJson<int>(json['scrobbleCount']),
      status: serializer.fromJson<String>(json['status']),
      lastSyncedAt: serializer.fromJson<DateTime?>(json['lastSyncedAt']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'username': serializer.toJson<String>(username),
      'realName': serializer.toJson<String?>(realName),
      'avatarUrl': serializer.toJson<String?>(avatarUrl),
      'profileUrl': serializer.toJson<String>(profileUrl),
      'scrobbleCount': serializer.toJson<int>(scrobbleCount),
      'status': serializer.toJson<String>(status),
      'lastSyncedAt': serializer.toJson<DateTime?>(lastSyncedAt),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LastFmAccountRow copyWith({
    String? id,
    String? username,
    Value<String?> realName = const Value.absent(),
    Value<String?> avatarUrl = const Value.absent(),
    String? profileUrl,
    int? scrobbleCount,
    String? status,
    Value<DateTime?> lastSyncedAt = const Value.absent(),
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LastFmAccountRow(
    id: id ?? this.id,
    username: username ?? this.username,
    realName: realName.present ? realName.value : this.realName,
    avatarUrl: avatarUrl.present ? avatarUrl.value : this.avatarUrl,
    profileUrl: profileUrl ?? this.profileUrl,
    scrobbleCount: scrobbleCount ?? this.scrobbleCount,
    status: status ?? this.status,
    lastSyncedAt: lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LastFmAccountRow copyWithCompanion(LastFmAccountsCompanion data) {
    return LastFmAccountRow(
      id: data.id.present ? data.id.value : this.id,
      username: data.username.present ? data.username.value : this.username,
      realName: data.realName.present ? data.realName.value : this.realName,
      avatarUrl: data.avatarUrl.present ? data.avatarUrl.value : this.avatarUrl,
      profileUrl: data.profileUrl.present
          ? data.profileUrl.value
          : this.profileUrl,
      scrobbleCount: data.scrobbleCount.present
          ? data.scrobbleCount.value
          : this.scrobbleCount,
      status: data.status.present ? data.status.value : this.status,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LastFmAccountRow(')
          ..write('id: $id, ')
          ..write('username: $username, ')
          ..write('realName: $realName, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('profileUrl: $profileUrl, ')
          ..write('scrobbleCount: $scrobbleCount, ')
          ..write('status: $status, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    username,
    realName,
    avatarUrl,
    profileUrl,
    scrobbleCount,
    status,
    lastSyncedAt,
    createdAt,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LastFmAccountRow &&
          other.id == this.id &&
          other.username == this.username &&
          other.realName == this.realName &&
          other.avatarUrl == this.avatarUrl &&
          other.profileUrl == this.profileUrl &&
          other.scrobbleCount == this.scrobbleCount &&
          other.status == this.status &&
          other.lastSyncedAt == this.lastSyncedAt &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LastFmAccountsCompanion extends UpdateCompanion<LastFmAccountRow> {
  final Value<String> id;
  final Value<String> username;
  final Value<String?> realName;
  final Value<String?> avatarUrl;
  final Value<String> profileUrl;
  final Value<int> scrobbleCount;
  final Value<String> status;
  final Value<DateTime?> lastSyncedAt;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LastFmAccountsCompanion({
    this.id = const Value.absent(),
    this.username = const Value.absent(),
    this.realName = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    this.profileUrl = const Value.absent(),
    this.scrobbleCount = const Value.absent(),
    this.status = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LastFmAccountsCompanion.insert({
    required String id,
    required String username,
    this.realName = const Value.absent(),
    this.avatarUrl = const Value.absent(),
    required String profileUrl,
    this.scrobbleCount = const Value.absent(),
    required String status,
    this.lastSyncedAt = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       username = Value(username),
       profileUrl = Value(profileUrl),
       status = Value(status),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<LastFmAccountRow> custom({
    Expression<String>? id,
    Expression<String>? username,
    Expression<String>? realName,
    Expression<String>? avatarUrl,
    Expression<String>? profileUrl,
    Expression<int>? scrobbleCount,
    Expression<String>? status,
    Expression<DateTime>? lastSyncedAt,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (username != null) 'username': username,
      if (realName != null) 'real_name': realName,
      if (avatarUrl != null) 'avatar_url': avatarUrl,
      if (profileUrl != null) 'profile_url': profileUrl,
      if (scrobbleCount != null) 'scrobble_count': scrobbleCount,
      if (status != null) 'status': status,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LastFmAccountsCompanion copyWith({
    Value<String>? id,
    Value<String>? username,
    Value<String?>? realName,
    Value<String?>? avatarUrl,
    Value<String>? profileUrl,
    Value<int>? scrobbleCount,
    Value<String>? status,
    Value<DateTime?>? lastSyncedAt,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LastFmAccountsCompanion(
      id: id ?? this.id,
      username: username ?? this.username,
      realName: realName ?? this.realName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      profileUrl: profileUrl ?? this.profileUrl,
      scrobbleCount: scrobbleCount ?? this.scrobbleCount,
      status: status ?? this.status,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (realName.present) {
      map['real_name'] = Variable<String>(realName.value);
    }
    if (avatarUrl.present) {
      map['avatar_url'] = Variable<String>(avatarUrl.value);
    }
    if (profileUrl.present) {
      map['profile_url'] = Variable<String>(profileUrl.value);
    }
    if (scrobbleCount.present) {
      map['scrobble_count'] = Variable<int>(scrobbleCount.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LastFmAccountsCompanion(')
          ..write('id: $id, ')
          ..write('username: $username, ')
          ..write('realName: $realName, ')
          ..write('avatarUrl: $avatarUrl, ')
          ..write('profileUrl: $profileUrl, ')
          ..write('scrobbleCount: $scrobbleCount, ')
          ..write('status: $status, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingScrobblesTable extends PendingScrobbles
    with TableInfo<$PendingScrobblesTable, PendingScrobbleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingScrobblesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackTitleMeta = const VerificationMeta(
    'trackTitle',
  );
  @override
  late final GeneratedColumn<String> trackTitle = GeneratedColumn<String>(
    'track_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumNameMeta = const VerificationMeta(
    'albumName',
  );
  @override
  late final GeneratedColumn<String> albumName = GeneratedColumn<String>(
    'album_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumArtistMeta = const VerificationMeta(
    'albumArtist',
  );
  @override
  late final GeneratedColumn<String> albumArtist = GeneratedColumn<String>(
    'album_artist',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastAttemptAtMeta = const VerificationMeta(
    'lastAttemptAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastAttemptAt =
      GeneratedColumn<DateTime>(
        'last_attempt_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    trackTitle,
    artistName,
    albumName,
    albumArtist,
    durationMs,
    timestamp,
    status,
    attempts,
    lastAttemptAt,
    errorMessage,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_scrobbles';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingScrobbleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    }
    if (data.containsKey('track_title')) {
      context.handle(
        _trackTitleMeta,
        trackTitle.isAcceptableOrUnknown(data['track_title']!, _trackTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_trackTitleMeta);
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    } else if (isInserting) {
      context.missing(_artistNameMeta);
    }
    if (data.containsKey('album_name')) {
      context.handle(
        _albumNameMeta,
        albumName.isAcceptableOrUnknown(data['album_name']!, _albumNameMeta),
      );
    }
    if (data.containsKey('album_artist')) {
      context.handle(
        _albumArtistMeta,
        albumArtist.isAcceptableOrUnknown(
          data['album_artist']!,
          _albumArtistMeta,
        ),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('last_attempt_at')) {
      context.handle(
        _lastAttemptAtMeta,
        lastAttemptAt.isAcceptableOrUnknown(
          data['last_attempt_at']!,
          _lastAttemptAtMeta,
        ),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PendingScrobbleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingScrobbleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      ),
      trackTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_title'],
      )!,
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      )!,
      albumName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_name'],
      ),
      albumArtist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_artist'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      )!,
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      lastAttemptAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_attempt_at'],
      ),
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $PendingScrobblesTable createAlias(String alias) {
    return $PendingScrobblesTable(attachedDatabase, alias);
  }
}

class PendingScrobbleRow extends DataClass
    implements Insertable<PendingScrobbleRow> {
  final String id;
  final String? trackId;
  final String trackTitle;
  final String artistName;
  final String? albumName;
  final String? albumArtist;
  final int durationMs;
  final int timestamp;
  final String status;
  final int attempts;
  final DateTime? lastAttemptAt;
  final String? errorMessage;
  final DateTime createdAt;
  const PendingScrobbleRow({
    required this.id,
    this.trackId,
    required this.trackTitle,
    required this.artistName,
    this.albumName,
    this.albumArtist,
    required this.durationMs,
    required this.timestamp,
    required this.status,
    required this.attempts,
    this.lastAttemptAt,
    this.errorMessage,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || trackId != null) {
      map['track_id'] = Variable<String>(trackId);
    }
    map['track_title'] = Variable<String>(trackTitle);
    map['artist_name'] = Variable<String>(artistName);
    if (!nullToAbsent || albumName != null) {
      map['album_name'] = Variable<String>(albumName);
    }
    if (!nullToAbsent || albumArtist != null) {
      map['album_artist'] = Variable<String>(albumArtist);
    }
    map['duration_ms'] = Variable<int>(durationMs);
    map['timestamp'] = Variable<int>(timestamp);
    map['status'] = Variable<String>(status);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || lastAttemptAt != null) {
      map['last_attempt_at'] = Variable<DateTime>(lastAttemptAt);
    }
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  PendingScrobblesCompanion toCompanion(bool nullToAbsent) {
    return PendingScrobblesCompanion(
      id: Value(id),
      trackId: trackId == null && nullToAbsent
          ? const Value.absent()
          : Value(trackId),
      trackTitle: Value(trackTitle),
      artistName: Value(artistName),
      albumName: albumName == null && nullToAbsent
          ? const Value.absent()
          : Value(albumName),
      albumArtist: albumArtist == null && nullToAbsent
          ? const Value.absent()
          : Value(albumArtist),
      durationMs: Value(durationMs),
      timestamp: Value(timestamp),
      status: Value(status),
      attempts: Value(attempts),
      lastAttemptAt: lastAttemptAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastAttemptAt),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      createdAt: Value(createdAt),
    );
  }

  factory PendingScrobbleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingScrobbleRow(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String?>(json['trackId']),
      trackTitle: serializer.fromJson<String>(json['trackTitle']),
      artistName: serializer.fromJson<String>(json['artistName']),
      albumName: serializer.fromJson<String?>(json['albumName']),
      albumArtist: serializer.fromJson<String?>(json['albumArtist']),
      durationMs: serializer.fromJson<int>(json['durationMs']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      status: serializer.fromJson<String>(json['status']),
      attempts: serializer.fromJson<int>(json['attempts']),
      lastAttemptAt: serializer.fromJson<DateTime?>(json['lastAttemptAt']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String?>(trackId),
      'trackTitle': serializer.toJson<String>(trackTitle),
      'artistName': serializer.toJson<String>(artistName),
      'albumName': serializer.toJson<String?>(albumName),
      'albumArtist': serializer.toJson<String?>(albumArtist),
      'durationMs': serializer.toJson<int>(durationMs),
      'timestamp': serializer.toJson<int>(timestamp),
      'status': serializer.toJson<String>(status),
      'attempts': serializer.toJson<int>(attempts),
      'lastAttemptAt': serializer.toJson<DateTime?>(lastAttemptAt),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  PendingScrobbleRow copyWith({
    String? id,
    Value<String?> trackId = const Value.absent(),
    String? trackTitle,
    String? artistName,
    Value<String?> albumName = const Value.absent(),
    Value<String?> albumArtist = const Value.absent(),
    int? durationMs,
    int? timestamp,
    String? status,
    int? attempts,
    Value<DateTime?> lastAttemptAt = const Value.absent(),
    Value<String?> errorMessage = const Value.absent(),
    DateTime? createdAt,
  }) => PendingScrobbleRow(
    id: id ?? this.id,
    trackId: trackId.present ? trackId.value : this.trackId,
    trackTitle: trackTitle ?? this.trackTitle,
    artistName: artistName ?? this.artistName,
    albumName: albumName.present ? albumName.value : this.albumName,
    albumArtist: albumArtist.present ? albumArtist.value : this.albumArtist,
    durationMs: durationMs ?? this.durationMs,
    timestamp: timestamp ?? this.timestamp,
    status: status ?? this.status,
    attempts: attempts ?? this.attempts,
    lastAttemptAt: lastAttemptAt.present
        ? lastAttemptAt.value
        : this.lastAttemptAt,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    createdAt: createdAt ?? this.createdAt,
  );
  PendingScrobbleRow copyWithCompanion(PendingScrobblesCompanion data) {
    return PendingScrobbleRow(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      trackTitle: data.trackTitle.present
          ? data.trackTitle.value
          : this.trackTitle,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      albumName: data.albumName.present ? data.albumName.value : this.albumName,
      albumArtist: data.albumArtist.present
          ? data.albumArtist.value
          : this.albumArtist,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      status: data.status.present ? data.status.value : this.status,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      lastAttemptAt: data.lastAttemptAt.present
          ? data.lastAttemptAt.value
          : this.lastAttemptAt,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingScrobbleRow(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('trackTitle: $trackTitle, ')
          ..write('artistName: $artistName, ')
          ..write('albumName: $albumName, ')
          ..write('albumArtist: $albumArtist, ')
          ..write('durationMs: $durationMs, ')
          ..write('timestamp: $timestamp, ')
          ..write('status: $status, ')
          ..write('attempts: $attempts, ')
          ..write('lastAttemptAt: $lastAttemptAt, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    trackTitle,
    artistName,
    albumName,
    albumArtist,
    durationMs,
    timestamp,
    status,
    attempts,
    lastAttemptAt,
    errorMessage,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingScrobbleRow &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.trackTitle == this.trackTitle &&
          other.artistName == this.artistName &&
          other.albumName == this.albumName &&
          other.albumArtist == this.albumArtist &&
          other.durationMs == this.durationMs &&
          other.timestamp == this.timestamp &&
          other.status == this.status &&
          other.attempts == this.attempts &&
          other.lastAttemptAt == this.lastAttemptAt &&
          other.errorMessage == this.errorMessage &&
          other.createdAt == this.createdAt);
}

class PendingScrobblesCompanion extends UpdateCompanion<PendingScrobbleRow> {
  final Value<String> id;
  final Value<String?> trackId;
  final Value<String> trackTitle;
  final Value<String> artistName;
  final Value<String?> albumName;
  final Value<String?> albumArtist;
  final Value<int> durationMs;
  final Value<int> timestamp;
  final Value<String> status;
  final Value<int> attempts;
  final Value<DateTime?> lastAttemptAt;
  final Value<String?> errorMessage;
  final Value<DateTime> createdAt;
  final Value<int> rowid;
  const PendingScrobblesCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.trackTitle = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumName = const Value.absent(),
    this.albumArtist = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.status = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastAttemptAt = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingScrobblesCompanion.insert({
    required String id,
    this.trackId = const Value.absent(),
    required String trackTitle,
    required String artistName,
    this.albumName = const Value.absent(),
    this.albumArtist = const Value.absent(),
    this.durationMs = const Value.absent(),
    required int timestamp,
    required String status,
    this.attempts = const Value.absent(),
    this.lastAttemptAt = const Value.absent(),
    this.errorMessage = const Value.absent(),
    required DateTime createdAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackTitle = Value(trackTitle),
       artistName = Value(artistName),
       timestamp = Value(timestamp),
       status = Value(status),
       createdAt = Value(createdAt);
  static Insertable<PendingScrobbleRow> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<String>? trackTitle,
    Expression<String>? artistName,
    Expression<String>? albumName,
    Expression<String>? albumArtist,
    Expression<int>? durationMs,
    Expression<int>? timestamp,
    Expression<String>? status,
    Expression<int>? attempts,
    Expression<DateTime>? lastAttemptAt,
    Expression<String>? errorMessage,
    Expression<DateTime>? createdAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (trackTitle != null) 'track_title': trackTitle,
      if (artistName != null) 'artist_name': artistName,
      if (albumName != null) 'album_name': albumName,
      if (albumArtist != null) 'album_artist': albumArtist,
      if (durationMs != null) 'duration_ms': durationMs,
      if (timestamp != null) 'timestamp': timestamp,
      if (status != null) 'status': status,
      if (attempts != null) 'attempts': attempts,
      if (lastAttemptAt != null) 'last_attempt_at': lastAttemptAt,
      if (errorMessage != null) 'error_message': errorMessage,
      if (createdAt != null) 'created_at': createdAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingScrobblesCompanion copyWith({
    Value<String>? id,
    Value<String?>? trackId,
    Value<String>? trackTitle,
    Value<String>? artistName,
    Value<String?>? albumName,
    Value<String?>? albumArtist,
    Value<int>? durationMs,
    Value<int>? timestamp,
    Value<String>? status,
    Value<int>? attempts,
    Value<DateTime?>? lastAttemptAt,
    Value<String?>? errorMessage,
    Value<DateTime>? createdAt,
    Value<int>? rowid,
  }) {
    return PendingScrobblesCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      trackTitle: trackTitle ?? this.trackTitle,
      artistName: artistName ?? this.artistName,
      albumName: albumName ?? this.albumName,
      albumArtist: albumArtist ?? this.albumArtist,
      durationMs: durationMs ?? this.durationMs,
      timestamp: timestamp ?? this.timestamp,
      status: status ?? this.status,
      attempts: attempts ?? this.attempts,
      lastAttemptAt: lastAttemptAt ?? this.lastAttemptAt,
      errorMessage: errorMessage ?? this.errorMessage,
      createdAt: createdAt ?? this.createdAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (trackTitle.present) {
      map['track_title'] = Variable<String>(trackTitle.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (albumName.present) {
      map['album_name'] = Variable<String>(albumName.value);
    }
    if (albumArtist.present) {
      map['album_artist'] = Variable<String>(albumArtist.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (lastAttemptAt.present) {
      map['last_attempt_at'] = Variable<DateTime>(lastAttemptAt.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingScrobblesCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('trackTitle: $trackTitle, ')
          ..write('artistName: $artistName, ')
          ..write('albumName: $albumName, ')
          ..write('albumArtist: $albumArtist, ')
          ..write('durationMs: $durationMs, ')
          ..write('timestamp: $timestamp, ')
          ..write('status: $status, ')
          ..write('attempts: $attempts, ')
          ..write('lastAttemptAt: $lastAttemptAt, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('createdAt: $createdAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScrobbleHistoryTable extends ScrobbleHistory
    with TableInfo<$ScrobbleHistoryTable, ScrobbleHistoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScrobbleHistoryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackTitleMeta = const VerificationMeta(
    'trackTitle',
  );
  @override
  late final GeneratedColumn<String> trackTitle = GeneratedColumn<String>(
    'track_title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumNameMeta = const VerificationMeta(
    'albumName',
  );
  @override
  late final GeneratedColumn<String> albumName = GeneratedColumn<String>(
    'album_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timestampMeta = const VerificationMeta(
    'timestamp',
  );
  @override
  late final GeneratedColumn<int> timestamp = GeneratedColumn<int>(
    'timestamp',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scrobbledAtMeta = const VerificationMeta(
    'scrobbledAt',
  );
  @override
  late final GeneratedColumn<DateTime> scrobbledAt = GeneratedColumn<DateTime>(
    'scrobbled_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    trackId,
    trackTitle,
    artistName,
    albumName,
    timestamp,
    scrobbledAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scrobble_history';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScrobbleHistoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    }
    if (data.containsKey('track_title')) {
      context.handle(
        _trackTitleMeta,
        trackTitle.isAcceptableOrUnknown(data['track_title']!, _trackTitleMeta),
      );
    } else if (isInserting) {
      context.missing(_trackTitleMeta);
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    } else if (isInserting) {
      context.missing(_artistNameMeta);
    }
    if (data.containsKey('album_name')) {
      context.handle(
        _albumNameMeta,
        albumName.isAcceptableOrUnknown(data['album_name']!, _albumNameMeta),
      );
    }
    if (data.containsKey('timestamp')) {
      context.handle(
        _timestampMeta,
        timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta),
      );
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('scrobbled_at')) {
      context.handle(
        _scrobbledAtMeta,
        scrobbledAt.isAcceptableOrUnknown(
          data['scrobbled_at']!,
          _scrobbledAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scrobbledAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScrobbleHistoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScrobbleHistoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      ),
      trackTitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_title'],
      )!,
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      )!,
      albumName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_name'],
      ),
      timestamp: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp'],
      )!,
      scrobbledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scrobbled_at'],
      )!,
    );
  }

  @override
  $ScrobbleHistoryTable createAlias(String alias) {
    return $ScrobbleHistoryTable(attachedDatabase, alias);
  }
}

class ScrobbleHistoryRow extends DataClass
    implements Insertable<ScrobbleHistoryRow> {
  final String id;
  final String? trackId;
  final String trackTitle;
  final String artistName;
  final String? albumName;
  final int timestamp;
  final DateTime scrobbledAt;
  const ScrobbleHistoryRow({
    required this.id,
    this.trackId,
    required this.trackTitle,
    required this.artistName,
    this.albumName,
    required this.timestamp,
    required this.scrobbledAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || trackId != null) {
      map['track_id'] = Variable<String>(trackId);
    }
    map['track_title'] = Variable<String>(trackTitle);
    map['artist_name'] = Variable<String>(artistName);
    if (!nullToAbsent || albumName != null) {
      map['album_name'] = Variable<String>(albumName);
    }
    map['timestamp'] = Variable<int>(timestamp);
    map['scrobbled_at'] = Variable<DateTime>(scrobbledAt);
    return map;
  }

  ScrobbleHistoryCompanion toCompanion(bool nullToAbsent) {
    return ScrobbleHistoryCompanion(
      id: Value(id),
      trackId: trackId == null && nullToAbsent
          ? const Value.absent()
          : Value(trackId),
      trackTitle: Value(trackTitle),
      artistName: Value(artistName),
      albumName: albumName == null && nullToAbsent
          ? const Value.absent()
          : Value(albumName),
      timestamp: Value(timestamp),
      scrobbledAt: Value(scrobbledAt),
    );
  }

  factory ScrobbleHistoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScrobbleHistoryRow(
      id: serializer.fromJson<String>(json['id']),
      trackId: serializer.fromJson<String?>(json['trackId']),
      trackTitle: serializer.fromJson<String>(json['trackTitle']),
      artistName: serializer.fromJson<String>(json['artistName']),
      albumName: serializer.fromJson<String?>(json['albumName']),
      timestamp: serializer.fromJson<int>(json['timestamp']),
      scrobbledAt: serializer.fromJson<DateTime>(json['scrobbledAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'trackId': serializer.toJson<String?>(trackId),
      'trackTitle': serializer.toJson<String>(trackTitle),
      'artistName': serializer.toJson<String>(artistName),
      'albumName': serializer.toJson<String?>(albumName),
      'timestamp': serializer.toJson<int>(timestamp),
      'scrobbledAt': serializer.toJson<DateTime>(scrobbledAt),
    };
  }

  ScrobbleHistoryRow copyWith({
    String? id,
    Value<String?> trackId = const Value.absent(),
    String? trackTitle,
    String? artistName,
    Value<String?> albumName = const Value.absent(),
    int? timestamp,
    DateTime? scrobbledAt,
  }) => ScrobbleHistoryRow(
    id: id ?? this.id,
    trackId: trackId.present ? trackId.value : this.trackId,
    trackTitle: trackTitle ?? this.trackTitle,
    artistName: artistName ?? this.artistName,
    albumName: albumName.present ? albumName.value : this.albumName,
    timestamp: timestamp ?? this.timestamp,
    scrobbledAt: scrobbledAt ?? this.scrobbledAt,
  );
  ScrobbleHistoryRow copyWithCompanion(ScrobbleHistoryCompanion data) {
    return ScrobbleHistoryRow(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      trackTitle: data.trackTitle.present
          ? data.trackTitle.value
          : this.trackTitle,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      albumName: data.albumName.present ? data.albumName.value : this.albumName,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      scrobbledAt: data.scrobbledAt.present
          ? data.scrobbledAt.value
          : this.scrobbledAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScrobbleHistoryRow(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('trackTitle: $trackTitle, ')
          ..write('artistName: $artistName, ')
          ..write('albumName: $albumName, ')
          ..write('timestamp: $timestamp, ')
          ..write('scrobbledAt: $scrobbledAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    trackId,
    trackTitle,
    artistName,
    albumName,
    timestamp,
    scrobbledAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScrobbleHistoryRow &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.trackTitle == this.trackTitle &&
          other.artistName == this.artistName &&
          other.albumName == this.albumName &&
          other.timestamp == this.timestamp &&
          other.scrobbledAt == this.scrobbledAt);
}

class ScrobbleHistoryCompanion extends UpdateCompanion<ScrobbleHistoryRow> {
  final Value<String> id;
  final Value<String?> trackId;
  final Value<String> trackTitle;
  final Value<String> artistName;
  final Value<String?> albumName;
  final Value<int> timestamp;
  final Value<DateTime> scrobbledAt;
  final Value<int> rowid;
  const ScrobbleHistoryCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.trackTitle = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumName = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.scrobbledAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScrobbleHistoryCompanion.insert({
    required String id,
    this.trackId = const Value.absent(),
    required String trackTitle,
    required String artistName,
    this.albumName = const Value.absent(),
    required int timestamp,
    required DateTime scrobbledAt,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       trackTitle = Value(trackTitle),
       artistName = Value(artistName),
       timestamp = Value(timestamp),
       scrobbledAt = Value(scrobbledAt);
  static Insertable<ScrobbleHistoryRow> custom({
    Expression<String>? id,
    Expression<String>? trackId,
    Expression<String>? trackTitle,
    Expression<String>? artistName,
    Expression<String>? albumName,
    Expression<int>? timestamp,
    Expression<DateTime>? scrobbledAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (trackTitle != null) 'track_title': trackTitle,
      if (artistName != null) 'artist_name': artistName,
      if (albumName != null) 'album_name': albumName,
      if (timestamp != null) 'timestamp': timestamp,
      if (scrobbledAt != null) 'scrobbled_at': scrobbledAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScrobbleHistoryCompanion copyWith({
    Value<String>? id,
    Value<String?>? trackId,
    Value<String>? trackTitle,
    Value<String>? artistName,
    Value<String?>? albumName,
    Value<int>? timestamp,
    Value<DateTime>? scrobbledAt,
    Value<int>? rowid,
  }) {
    return ScrobbleHistoryCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      trackTitle: trackTitle ?? this.trackTitle,
      artistName: artistName ?? this.artistName,
      albumName: albumName ?? this.albumName,
      timestamp: timestamp ?? this.timestamp,
      scrobbledAt: scrobbledAt ?? this.scrobbledAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (trackTitle.present) {
      map['track_title'] = Variable<String>(trackTitle.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (albumName.present) {
      map['album_name'] = Variable<String>(albumName.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<int>(timestamp.value);
    }
    if (scrobbledAt.present) {
      map['scrobbled_at'] = Variable<DateTime>(scrobbledAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScrobbleHistoryCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('trackTitle: $trackTitle, ')
          ..write('artistName: $artistName, ')
          ..write('albumName: $albumName, ')
          ..write('timestamp: $timestamp, ')
          ..write('scrobbledAt: $scrobbledAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingListenBrainzListensTable extends PendingListenBrainzListens
    with
        TableInfo<
          $PendingListenBrainzListensTable,
          PendingListenBrainzListenRow
        > {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingListenBrainzListensTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _usernameMeta = const VerificationMeta(
    'username',
  );
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _listenedAtMeta = const VerificationMeta(
    'listenedAt',
  );
  @override
  late final GeneratedColumn<int> listenedAt = GeneratedColumn<int>(
    'listened_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    username,
    trackId,
    listenedAt,
    payload,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_listen_brainz_listens';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingListenBrainzListenRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('username')) {
      context.handle(
        _usernameMeta,
        username.isAcceptableOrUnknown(data['username']!, _usernameMeta),
      );
    } else if (isInserting) {
      context.missing(_usernameMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('listened_at')) {
      context.handle(
        _listenedAtMeta,
        listenedAt.isAcceptableOrUnknown(data['listened_at']!, _listenedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_listenedAtMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {username, listenedAt, trackId};
  @override
  PendingListenBrainzListenRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingListenBrainzListenRow(
      username: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}username'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      listenedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}listened_at'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
    );
  }

  @override
  $PendingListenBrainzListensTable createAlias(String alias) {
    return $PendingListenBrainzListensTable(attachedDatabase, alias);
  }
}

class PendingListenBrainzListenRow extends DataClass
    implements Insertable<PendingListenBrainzListenRow> {
  final String username;
  final String trackId;
  final int listenedAt;
  final String payload;
  const PendingListenBrainzListenRow({
    required this.username,
    required this.trackId,
    required this.listenedAt,
    required this.payload,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['username'] = Variable<String>(username);
    map['track_id'] = Variable<String>(trackId);
    map['listened_at'] = Variable<int>(listenedAt);
    map['payload'] = Variable<String>(payload);
    return map;
  }

  PendingListenBrainzListensCompanion toCompanion(bool nullToAbsent) {
    return PendingListenBrainzListensCompanion(
      username: Value(username),
      trackId: Value(trackId),
      listenedAt: Value(listenedAt),
      payload: Value(payload),
    );
  }

  factory PendingListenBrainzListenRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingListenBrainzListenRow(
      username: serializer.fromJson<String>(json['username']),
      trackId: serializer.fromJson<String>(json['trackId']),
      listenedAt: serializer.fromJson<int>(json['listenedAt']),
      payload: serializer.fromJson<String>(json['payload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'username': serializer.toJson<String>(username),
      'trackId': serializer.toJson<String>(trackId),
      'listenedAt': serializer.toJson<int>(listenedAt),
      'payload': serializer.toJson<String>(payload),
    };
  }

  PendingListenBrainzListenRow copyWith({
    String? username,
    String? trackId,
    int? listenedAt,
    String? payload,
  }) => PendingListenBrainzListenRow(
    username: username ?? this.username,
    trackId: trackId ?? this.trackId,
    listenedAt: listenedAt ?? this.listenedAt,
    payload: payload ?? this.payload,
  );
  PendingListenBrainzListenRow copyWithCompanion(
    PendingListenBrainzListensCompanion data,
  ) {
    return PendingListenBrainzListenRow(
      username: data.username.present ? data.username.value : this.username,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      listenedAt: data.listenedAt.present
          ? data.listenedAt.value
          : this.listenedAt,
      payload: data.payload.present ? data.payload.value : this.payload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingListenBrainzListenRow(')
          ..write('username: $username, ')
          ..write('trackId: $trackId, ')
          ..write('listenedAt: $listenedAt, ')
          ..write('payload: $payload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(username, trackId, listenedAt, payload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingListenBrainzListenRow &&
          other.username == this.username &&
          other.trackId == this.trackId &&
          other.listenedAt == this.listenedAt &&
          other.payload == this.payload);
}

class PendingListenBrainzListensCompanion
    extends UpdateCompanion<PendingListenBrainzListenRow> {
  final Value<String> username;
  final Value<String> trackId;
  final Value<int> listenedAt;
  final Value<String> payload;
  final Value<int> rowid;
  const PendingListenBrainzListensCompanion({
    this.username = const Value.absent(),
    this.trackId = const Value.absent(),
    this.listenedAt = const Value.absent(),
    this.payload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingListenBrainzListensCompanion.insert({
    required String username,
    required String trackId,
    required int listenedAt,
    required String payload,
    this.rowid = const Value.absent(),
  }) : username = Value(username),
       trackId = Value(trackId),
       listenedAt = Value(listenedAt),
       payload = Value(payload);
  static Insertable<PendingListenBrainzListenRow> custom({
    Expression<String>? username,
    Expression<String>? trackId,
    Expression<int>? listenedAt,
    Expression<String>? payload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (username != null) 'username': username,
      if (trackId != null) 'track_id': trackId,
      if (listenedAt != null) 'listened_at': listenedAt,
      if (payload != null) 'payload': payload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingListenBrainzListensCompanion copyWith({
    Value<String>? username,
    Value<String>? trackId,
    Value<int>? listenedAt,
    Value<String>? payload,
    Value<int>? rowid,
  }) {
    return PendingListenBrainzListensCompanion(
      username: username ?? this.username,
      trackId: trackId ?? this.trackId,
      listenedAt: listenedAt ?? this.listenedAt,
      payload: payload ?? this.payload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (listenedAt.present) {
      map['listened_at'] = Variable<int>(listenedAt.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingListenBrainzListensCompanion(')
          ..write('username: $username, ')
          ..write('trackId: $trackId, ')
          ..write('listenedAt: $listenedAt, ')
          ..write('payload: $payload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistImportJobsTable extends PlaylistImportJobs
    with TableInfo<$PlaylistImportJobsTable, ImportJobRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistImportJobsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sourceKeyMeta = const VerificationMeta(
    'sourceKey',
  );
  @override
  late final GeneratedColumn<String> sourceKey = GeneratedColumn<String>(
    'source_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spotifyIdMeta = const VerificationMeta(
    'spotifyId',
  );
  @override
  late final GeneratedColumn<String> spotifyId = GeneratedColumn<String>(
    'spotify_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceAccountMeta = const VerificationMeta(
    'sourceAccount',
  );
  @override
  late final GeneratedColumn<String> sourceAccount = GeneratedColumn<String>(
    'source_account',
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
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _optionsMeta = const VerificationMeta(
    'options',
  );
  @override
  late final GeneratedColumn<String> options = GeneratedColumn<String>(
    'options',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES playlists (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _remotePlaylistIdMeta = const VerificationMeta(
    'remotePlaylistId',
  );
  @override
  late final GeneratedColumn<String> remotePlaylistId = GeneratedColumn<String>(
    'remote_playlist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteOperationMeta = const VerificationMeta(
    'remoteOperation',
  );
  @override
  late final GeneratedColumn<String> remoteOperation = GeneratedColumn<String>(
    'remote_operation',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _remoteSessionMeta = const VerificationMeta(
    'remoteSession',
  );
  @override
  late final GeneratedColumn<String> remoteSession = GeneratedColumn<String>(
    'remote_session',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedMeta = const VerificationMeta('added');
  @override
  late final GeneratedColumn<int> added = GeneratedColumn<int>(
    'added',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _retainedMeta = const VerificationMeta(
    'retained',
  );
  @override
  late final GeneratedColumn<int> retained = GeneratedColumn<int>(
    'retained',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _skippedMeta = const VerificationMeta(
    'skipped',
  );
  @override
  late final GeneratedColumn<int> skipped = GeneratedColumn<int>(
    'skipped',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _duplicatesMeta = const VerificationMeta(
    'duplicates',
  );
  @override
  late final GeneratedColumn<int> duplicates = GeneratedColumn<int>(
    'duplicates',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    sourceKey,
    spotifyId,
    sourceAccount,
    name,
    status,
    options,
    updatedAt,
    playlistId,
    remotePlaylistId,
    remoteOperation,
    remoteSession,
    added,
    retained,
    skipped,
    duplicates,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_import_jobs';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImportJobRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('source_key')) {
      context.handle(
        _sourceKeyMeta,
        sourceKey.isAcceptableOrUnknown(data['source_key']!, _sourceKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_sourceKeyMeta);
    }
    if (data.containsKey('spotify_id')) {
      context.handle(
        _spotifyIdMeta,
        spotifyId.isAcceptableOrUnknown(data['spotify_id']!, _spotifyIdMeta),
      );
    }
    if (data.containsKey('source_account')) {
      context.handle(
        _sourceAccountMeta,
        sourceAccount.isAcceptableOrUnknown(
          data['source_account']!,
          _sourceAccountMeta,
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
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('options')) {
      context.handle(
        _optionsMeta,
        options.isAcceptableOrUnknown(data['options']!, _optionsMeta),
      );
    } else if (isInserting) {
      context.missing(_optionsMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    }
    if (data.containsKey('remote_playlist_id')) {
      context.handle(
        _remotePlaylistIdMeta,
        remotePlaylistId.isAcceptableOrUnknown(
          data['remote_playlist_id']!,
          _remotePlaylistIdMeta,
        ),
      );
    }
    if (data.containsKey('remote_operation')) {
      context.handle(
        _remoteOperationMeta,
        remoteOperation.isAcceptableOrUnknown(
          data['remote_operation']!,
          _remoteOperationMeta,
        ),
      );
    }
    if (data.containsKey('remote_session')) {
      context.handle(
        _remoteSessionMeta,
        remoteSession.isAcceptableOrUnknown(
          data['remote_session']!,
          _remoteSessionMeta,
        ),
      );
    }
    if (data.containsKey('added')) {
      context.handle(
        _addedMeta,
        added.isAcceptableOrUnknown(data['added']!, _addedMeta),
      );
    }
    if (data.containsKey('retained')) {
      context.handle(
        _retainedMeta,
        retained.isAcceptableOrUnknown(data['retained']!, _retainedMeta),
      );
    }
    if (data.containsKey('skipped')) {
      context.handle(
        _skippedMeta,
        skipped.isAcceptableOrUnknown(data['skipped']!, _skippedMeta),
      );
    }
    if (data.containsKey('duplicates')) {
      context.handle(
        _duplicatesMeta,
        duplicates.isAcceptableOrUnknown(data['duplicates']!, _duplicatesMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ImportJobRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportJobRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      sourceKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_key'],
      )!,
      spotifyId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}spotify_id'],
      ),
      sourceAccount: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_account'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      options: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}options'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      ),
      remotePlaylistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_playlist_id'],
      ),
      remoteOperation: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_operation'],
      ),
      remoteSession: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}remote_session'],
      ),
      added: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added'],
      )!,
      retained: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retained'],
      )!,
      skipped: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}skipped'],
      )!,
      duplicates: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duplicates'],
      )!,
    );
  }

  @override
  $PlaylistImportJobsTable createAlias(String alias) {
    return $PlaylistImportJobsTable(attachedDatabase, alias);
  }
}

class ImportJobRow extends DataClass implements Insertable<ImportJobRow> {
  final String id;
  final String sourceKey;
  final String? spotifyId;
  final String? sourceAccount;
  final String name;
  final String status;
  final String options;
  final DateTime updatedAt;
  final String? playlistId;
  final String? remotePlaylistId;
  final String? remoteOperation;
  final String? remoteSession;
  final int added;
  final int retained;
  final int skipped;
  final int duplicates;
  const ImportJobRow({
    required this.id,
    required this.sourceKey,
    this.spotifyId,
    this.sourceAccount,
    required this.name,
    required this.status,
    required this.options,
    required this.updatedAt,
    this.playlistId,
    this.remotePlaylistId,
    this.remoteOperation,
    this.remoteSession,
    required this.added,
    required this.retained,
    required this.skipped,
    required this.duplicates,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['source_key'] = Variable<String>(sourceKey);
    if (!nullToAbsent || spotifyId != null) {
      map['spotify_id'] = Variable<String>(spotifyId);
    }
    if (!nullToAbsent || sourceAccount != null) {
      map['source_account'] = Variable<String>(sourceAccount);
    }
    map['name'] = Variable<String>(name);
    map['status'] = Variable<String>(status);
    map['options'] = Variable<String>(options);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || playlistId != null) {
      map['playlist_id'] = Variable<String>(playlistId);
    }
    if (!nullToAbsent || remotePlaylistId != null) {
      map['remote_playlist_id'] = Variable<String>(remotePlaylistId);
    }
    if (!nullToAbsent || remoteOperation != null) {
      map['remote_operation'] = Variable<String>(remoteOperation);
    }
    if (!nullToAbsent || remoteSession != null) {
      map['remote_session'] = Variable<String>(remoteSession);
    }
    map['added'] = Variable<int>(added);
    map['retained'] = Variable<int>(retained);
    map['skipped'] = Variable<int>(skipped);
    map['duplicates'] = Variable<int>(duplicates);
    return map;
  }

  PlaylistImportJobsCompanion toCompanion(bool nullToAbsent) {
    return PlaylistImportJobsCompanion(
      id: Value(id),
      sourceKey: Value(sourceKey),
      spotifyId: spotifyId == null && nullToAbsent
          ? const Value.absent()
          : Value(spotifyId),
      sourceAccount: sourceAccount == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceAccount),
      name: Value(name),
      status: Value(status),
      options: Value(options),
      updatedAt: Value(updatedAt),
      playlistId: playlistId == null && nullToAbsent
          ? const Value.absent()
          : Value(playlistId),
      remotePlaylistId: remotePlaylistId == null && nullToAbsent
          ? const Value.absent()
          : Value(remotePlaylistId),
      remoteOperation: remoteOperation == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteOperation),
      remoteSession: remoteSession == null && nullToAbsent
          ? const Value.absent()
          : Value(remoteSession),
      added: Value(added),
      retained: Value(retained),
      skipped: Value(skipped),
      duplicates: Value(duplicates),
    );
  }

  factory ImportJobRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportJobRow(
      id: serializer.fromJson<String>(json['id']),
      sourceKey: serializer.fromJson<String>(json['sourceKey']),
      spotifyId: serializer.fromJson<String?>(json['spotifyId']),
      sourceAccount: serializer.fromJson<String?>(json['sourceAccount']),
      name: serializer.fromJson<String>(json['name']),
      status: serializer.fromJson<String>(json['status']),
      options: serializer.fromJson<String>(json['options']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      playlistId: serializer.fromJson<String?>(json['playlistId']),
      remotePlaylistId: serializer.fromJson<String?>(json['remotePlaylistId']),
      remoteOperation: serializer.fromJson<String?>(json['remoteOperation']),
      remoteSession: serializer.fromJson<String?>(json['remoteSession']),
      added: serializer.fromJson<int>(json['added']),
      retained: serializer.fromJson<int>(json['retained']),
      skipped: serializer.fromJson<int>(json['skipped']),
      duplicates: serializer.fromJson<int>(json['duplicates']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'sourceKey': serializer.toJson<String>(sourceKey),
      'spotifyId': serializer.toJson<String?>(spotifyId),
      'sourceAccount': serializer.toJson<String?>(sourceAccount),
      'name': serializer.toJson<String>(name),
      'status': serializer.toJson<String>(status),
      'options': serializer.toJson<String>(options),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'playlistId': serializer.toJson<String?>(playlistId),
      'remotePlaylistId': serializer.toJson<String?>(remotePlaylistId),
      'remoteOperation': serializer.toJson<String?>(remoteOperation),
      'remoteSession': serializer.toJson<String?>(remoteSession),
      'added': serializer.toJson<int>(added),
      'retained': serializer.toJson<int>(retained),
      'skipped': serializer.toJson<int>(skipped),
      'duplicates': serializer.toJson<int>(duplicates),
    };
  }

  ImportJobRow copyWith({
    String? id,
    String? sourceKey,
    Value<String?> spotifyId = const Value.absent(),
    Value<String?> sourceAccount = const Value.absent(),
    String? name,
    String? status,
    String? options,
    DateTime? updatedAt,
    Value<String?> playlistId = const Value.absent(),
    Value<String?> remotePlaylistId = const Value.absent(),
    Value<String?> remoteOperation = const Value.absent(),
    Value<String?> remoteSession = const Value.absent(),
    int? added,
    int? retained,
    int? skipped,
    int? duplicates,
  }) => ImportJobRow(
    id: id ?? this.id,
    sourceKey: sourceKey ?? this.sourceKey,
    spotifyId: spotifyId.present ? spotifyId.value : this.spotifyId,
    sourceAccount: sourceAccount.present
        ? sourceAccount.value
        : this.sourceAccount,
    name: name ?? this.name,
    status: status ?? this.status,
    options: options ?? this.options,
    updatedAt: updatedAt ?? this.updatedAt,
    playlistId: playlistId.present ? playlistId.value : this.playlistId,
    remotePlaylistId: remotePlaylistId.present
        ? remotePlaylistId.value
        : this.remotePlaylistId,
    remoteOperation: remoteOperation.present
        ? remoteOperation.value
        : this.remoteOperation,
    remoteSession: remoteSession.present
        ? remoteSession.value
        : this.remoteSession,
    added: added ?? this.added,
    retained: retained ?? this.retained,
    skipped: skipped ?? this.skipped,
    duplicates: duplicates ?? this.duplicates,
  );
  ImportJobRow copyWithCompanion(PlaylistImportJobsCompanion data) {
    return ImportJobRow(
      id: data.id.present ? data.id.value : this.id,
      sourceKey: data.sourceKey.present ? data.sourceKey.value : this.sourceKey,
      spotifyId: data.spotifyId.present ? data.spotifyId.value : this.spotifyId,
      sourceAccount: data.sourceAccount.present
          ? data.sourceAccount.value
          : this.sourceAccount,
      name: data.name.present ? data.name.value : this.name,
      status: data.status.present ? data.status.value : this.status,
      options: data.options.present ? data.options.value : this.options,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      remotePlaylistId: data.remotePlaylistId.present
          ? data.remotePlaylistId.value
          : this.remotePlaylistId,
      remoteOperation: data.remoteOperation.present
          ? data.remoteOperation.value
          : this.remoteOperation,
      remoteSession: data.remoteSession.present
          ? data.remoteSession.value
          : this.remoteSession,
      added: data.added.present ? data.added.value : this.added,
      retained: data.retained.present ? data.retained.value : this.retained,
      skipped: data.skipped.present ? data.skipped.value : this.skipped,
      duplicates: data.duplicates.present
          ? data.duplicates.value
          : this.duplicates,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportJobRow(')
          ..write('id: $id, ')
          ..write('sourceKey: $sourceKey, ')
          ..write('spotifyId: $spotifyId, ')
          ..write('sourceAccount: $sourceAccount, ')
          ..write('name: $name, ')
          ..write('status: $status, ')
          ..write('options: $options, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('playlistId: $playlistId, ')
          ..write('remotePlaylistId: $remotePlaylistId, ')
          ..write('remoteOperation: $remoteOperation, ')
          ..write('remoteSession: $remoteSession, ')
          ..write('added: $added, ')
          ..write('retained: $retained, ')
          ..write('skipped: $skipped, ')
          ..write('duplicates: $duplicates')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    sourceKey,
    spotifyId,
    sourceAccount,
    name,
    status,
    options,
    updatedAt,
    playlistId,
    remotePlaylistId,
    remoteOperation,
    remoteSession,
    added,
    retained,
    skipped,
    duplicates,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportJobRow &&
          other.id == this.id &&
          other.sourceKey == this.sourceKey &&
          other.spotifyId == this.spotifyId &&
          other.sourceAccount == this.sourceAccount &&
          other.name == this.name &&
          other.status == this.status &&
          other.options == this.options &&
          other.updatedAt == this.updatedAt &&
          other.playlistId == this.playlistId &&
          other.remotePlaylistId == this.remotePlaylistId &&
          other.remoteOperation == this.remoteOperation &&
          other.remoteSession == this.remoteSession &&
          other.added == this.added &&
          other.retained == this.retained &&
          other.skipped == this.skipped &&
          other.duplicates == this.duplicates);
}

class PlaylistImportJobsCompanion extends UpdateCompanion<ImportJobRow> {
  final Value<String> id;
  final Value<String> sourceKey;
  final Value<String?> spotifyId;
  final Value<String?> sourceAccount;
  final Value<String> name;
  final Value<String> status;
  final Value<String> options;
  final Value<DateTime> updatedAt;
  final Value<String?> playlistId;
  final Value<String?> remotePlaylistId;
  final Value<String?> remoteOperation;
  final Value<String?> remoteSession;
  final Value<int> added;
  final Value<int> retained;
  final Value<int> skipped;
  final Value<int> duplicates;
  final Value<int> rowid;
  const PlaylistImportJobsCompanion({
    this.id = const Value.absent(),
    this.sourceKey = const Value.absent(),
    this.spotifyId = const Value.absent(),
    this.sourceAccount = const Value.absent(),
    this.name = const Value.absent(),
    this.status = const Value.absent(),
    this.options = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.playlistId = const Value.absent(),
    this.remotePlaylistId = const Value.absent(),
    this.remoteOperation = const Value.absent(),
    this.remoteSession = const Value.absent(),
    this.added = const Value.absent(),
    this.retained = const Value.absent(),
    this.skipped = const Value.absent(),
    this.duplicates = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistImportJobsCompanion.insert({
    required String id,
    required String sourceKey,
    this.spotifyId = const Value.absent(),
    this.sourceAccount = const Value.absent(),
    required String name,
    required String status,
    required String options,
    required DateTime updatedAt,
    this.playlistId = const Value.absent(),
    this.remotePlaylistId = const Value.absent(),
    this.remoteOperation = const Value.absent(),
    this.remoteSession = const Value.absent(),
    this.added = const Value.absent(),
    this.retained = const Value.absent(),
    this.skipped = const Value.absent(),
    this.duplicates = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       sourceKey = Value(sourceKey),
       name = Value(name),
       status = Value(status),
       options = Value(options),
       updatedAt = Value(updatedAt);
  static Insertable<ImportJobRow> custom({
    Expression<String>? id,
    Expression<String>? sourceKey,
    Expression<String>? spotifyId,
    Expression<String>? sourceAccount,
    Expression<String>? name,
    Expression<String>? status,
    Expression<String>? options,
    Expression<DateTime>? updatedAt,
    Expression<String>? playlistId,
    Expression<String>? remotePlaylistId,
    Expression<String>? remoteOperation,
    Expression<String>? remoteSession,
    Expression<int>? added,
    Expression<int>? retained,
    Expression<int>? skipped,
    Expression<int>? duplicates,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceKey != null) 'source_key': sourceKey,
      if (spotifyId != null) 'spotify_id': spotifyId,
      if (sourceAccount != null) 'source_account': sourceAccount,
      if (name != null) 'name': name,
      if (status != null) 'status': status,
      if (options != null) 'options': options,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (playlistId != null) 'playlist_id': playlistId,
      if (remotePlaylistId != null) 'remote_playlist_id': remotePlaylistId,
      if (remoteOperation != null) 'remote_operation': remoteOperation,
      if (remoteSession != null) 'remote_session': remoteSession,
      if (added != null) 'added': added,
      if (retained != null) 'retained': retained,
      if (skipped != null) 'skipped': skipped,
      if (duplicates != null) 'duplicates': duplicates,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistImportJobsCompanion copyWith({
    Value<String>? id,
    Value<String>? sourceKey,
    Value<String?>? spotifyId,
    Value<String?>? sourceAccount,
    Value<String>? name,
    Value<String>? status,
    Value<String>? options,
    Value<DateTime>? updatedAt,
    Value<String?>? playlistId,
    Value<String?>? remotePlaylistId,
    Value<String?>? remoteOperation,
    Value<String?>? remoteSession,
    Value<int>? added,
    Value<int>? retained,
    Value<int>? skipped,
    Value<int>? duplicates,
    Value<int>? rowid,
  }) {
    return PlaylistImportJobsCompanion(
      id: id ?? this.id,
      sourceKey: sourceKey ?? this.sourceKey,
      spotifyId: spotifyId ?? this.spotifyId,
      sourceAccount: sourceAccount ?? this.sourceAccount,
      name: name ?? this.name,
      status: status ?? this.status,
      options: options ?? this.options,
      updatedAt: updatedAt ?? this.updatedAt,
      playlistId: playlistId ?? this.playlistId,
      remotePlaylistId: remotePlaylistId ?? this.remotePlaylistId,
      remoteOperation: remoteOperation ?? this.remoteOperation,
      remoteSession: remoteSession ?? this.remoteSession,
      added: added ?? this.added,
      retained: retained ?? this.retained,
      skipped: skipped ?? this.skipped,
      duplicates: duplicates ?? this.duplicates,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (sourceKey.present) {
      map['source_key'] = Variable<String>(sourceKey.value);
    }
    if (spotifyId.present) {
      map['spotify_id'] = Variable<String>(spotifyId.value);
    }
    if (sourceAccount.present) {
      map['source_account'] = Variable<String>(sourceAccount.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (options.present) {
      map['options'] = Variable<String>(options.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (remotePlaylistId.present) {
      map['remote_playlist_id'] = Variable<String>(remotePlaylistId.value);
    }
    if (remoteOperation.present) {
      map['remote_operation'] = Variable<String>(remoteOperation.value);
    }
    if (remoteSession.present) {
      map['remote_session'] = Variable<String>(remoteSession.value);
    }
    if (added.present) {
      map['added'] = Variable<int>(added.value);
    }
    if (retained.present) {
      map['retained'] = Variable<int>(retained.value);
    }
    if (skipped.present) {
      map['skipped'] = Variable<int>(skipped.value);
    }
    if (duplicates.present) {
      map['duplicates'] = Variable<int>(duplicates.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistImportJobsCompanion(')
          ..write('id: $id, ')
          ..write('sourceKey: $sourceKey, ')
          ..write('spotifyId: $spotifyId, ')
          ..write('sourceAccount: $sourceAccount, ')
          ..write('name: $name, ')
          ..write('status: $status, ')
          ..write('options: $options, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('playlistId: $playlistId, ')
          ..write('remotePlaylistId: $remotePlaylistId, ')
          ..write('remoteOperation: $remoteOperation, ')
          ..write('remoteSession: $remoteSession, ')
          ..write('added: $added, ')
          ..write('retained: $retained, ')
          ..write('skipped: $skipped, ')
          ..write('duplicates: $duplicates, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistImportEntriesTable extends PlaylistImportEntries
    with TableInfo<$PlaylistImportEntriesTable, ImportEntryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistImportEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _jobIdMeta = const VerificationMeta('jobId');
  @override
  late final GeneratedColumn<String> jobId = GeneratedColumn<String>(
    'job_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES playlist_import_jobs (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _ordinalMeta = const VerificationMeta(
    'ordinal',
  );
  @override
  late final GeneratedColumn<int> ordinal = GeneratedColumn<int>(
    'ordinal',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _songMeta = const VerificationMeta('song');
  @override
  late final GeneratedColumn<String> song = GeneratedColumn<String>(
    'song',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _candidatesMeta = const VerificationMeta(
    'candidates',
  );
  @override
  late final GeneratedColumn<String> candidates = GeneratedColumn<String>(
    'candidates',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _selectedMeta = const VerificationMeta(
    'selected',
  );
  @override
  late final GeneratedColumn<String> selected = GeneratedColumn<String>(
    'selected',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _failureMeta = const VerificationMeta(
    'failure',
  );
  @override
  late final GeneratedColumn<String> failure = GeneratedColumn<String>(
    'failure',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    jobId,
    ordinal,
    song,
    status,
    candidates,
    selected,
    failure,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_import_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<ImportEntryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('job_id')) {
      context.handle(
        _jobIdMeta,
        jobId.isAcceptableOrUnknown(data['job_id']!, _jobIdMeta),
      );
    } else if (isInserting) {
      context.missing(_jobIdMeta);
    }
    if (data.containsKey('ordinal')) {
      context.handle(
        _ordinalMeta,
        ordinal.isAcceptableOrUnknown(data['ordinal']!, _ordinalMeta),
      );
    } else if (isInserting) {
      context.missing(_ordinalMeta);
    }
    if (data.containsKey('song')) {
      context.handle(
        _songMeta,
        song.isAcceptableOrUnknown(data['song']!, _songMeta),
      );
    } else if (isInserting) {
      context.missing(_songMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('candidates')) {
      context.handle(
        _candidatesMeta,
        candidates.isAcceptableOrUnknown(data['candidates']!, _candidatesMeta),
      );
    }
    if (data.containsKey('selected')) {
      context.handle(
        _selectedMeta,
        selected.isAcceptableOrUnknown(data['selected']!, _selectedMeta),
      );
    }
    if (data.containsKey('failure')) {
      context.handle(
        _failureMeta,
        failure.isAcceptableOrUnknown(data['failure']!, _failureMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {jobId, ordinal};
  @override
  ImportEntryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ImportEntryRow(
      jobId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}job_id'],
      )!,
      ordinal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordinal'],
      )!,
      song: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      candidates: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidates'],
      )!,
      selected: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}selected'],
      ),
      failure: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}failure'],
      ),
    );
  }

  @override
  $PlaylistImportEntriesTable createAlias(String alias) {
    return $PlaylistImportEntriesTable(attachedDatabase, alias);
  }
}

class ImportEntryRow extends DataClass implements Insertable<ImportEntryRow> {
  final String jobId;
  final int ordinal;
  final String song;
  final String status;
  final String candidates;
  final String? selected;
  final String? failure;
  const ImportEntryRow({
    required this.jobId,
    required this.ordinal,
    required this.song,
    required this.status,
    required this.candidates,
    this.selected,
    this.failure,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['job_id'] = Variable<String>(jobId);
    map['ordinal'] = Variable<int>(ordinal);
    map['song'] = Variable<String>(song);
    map['status'] = Variable<String>(status);
    map['candidates'] = Variable<String>(candidates);
    if (!nullToAbsent || selected != null) {
      map['selected'] = Variable<String>(selected);
    }
    if (!nullToAbsent || failure != null) {
      map['failure'] = Variable<String>(failure);
    }
    return map;
  }

  PlaylistImportEntriesCompanion toCompanion(bool nullToAbsent) {
    return PlaylistImportEntriesCompanion(
      jobId: Value(jobId),
      ordinal: Value(ordinal),
      song: Value(song),
      status: Value(status),
      candidates: Value(candidates),
      selected: selected == null && nullToAbsent
          ? const Value.absent()
          : Value(selected),
      failure: failure == null && nullToAbsent
          ? const Value.absent()
          : Value(failure),
    );
  }

  factory ImportEntryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ImportEntryRow(
      jobId: serializer.fromJson<String>(json['jobId']),
      ordinal: serializer.fromJson<int>(json['ordinal']),
      song: serializer.fromJson<String>(json['song']),
      status: serializer.fromJson<String>(json['status']),
      candidates: serializer.fromJson<String>(json['candidates']),
      selected: serializer.fromJson<String?>(json['selected']),
      failure: serializer.fromJson<String?>(json['failure']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'jobId': serializer.toJson<String>(jobId),
      'ordinal': serializer.toJson<int>(ordinal),
      'song': serializer.toJson<String>(song),
      'status': serializer.toJson<String>(status),
      'candidates': serializer.toJson<String>(candidates),
      'selected': serializer.toJson<String?>(selected),
      'failure': serializer.toJson<String?>(failure),
    };
  }

  ImportEntryRow copyWith({
    String? jobId,
    int? ordinal,
    String? song,
    String? status,
    String? candidates,
    Value<String?> selected = const Value.absent(),
    Value<String?> failure = const Value.absent(),
  }) => ImportEntryRow(
    jobId: jobId ?? this.jobId,
    ordinal: ordinal ?? this.ordinal,
    song: song ?? this.song,
    status: status ?? this.status,
    candidates: candidates ?? this.candidates,
    selected: selected.present ? selected.value : this.selected,
    failure: failure.present ? failure.value : this.failure,
  );
  ImportEntryRow copyWithCompanion(PlaylistImportEntriesCompanion data) {
    return ImportEntryRow(
      jobId: data.jobId.present ? data.jobId.value : this.jobId,
      ordinal: data.ordinal.present ? data.ordinal.value : this.ordinal,
      song: data.song.present ? data.song.value : this.song,
      status: data.status.present ? data.status.value : this.status,
      candidates: data.candidates.present
          ? data.candidates.value
          : this.candidates,
      selected: data.selected.present ? data.selected.value : this.selected,
      failure: data.failure.present ? data.failure.value : this.failure,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ImportEntryRow(')
          ..write('jobId: $jobId, ')
          ..write('ordinal: $ordinal, ')
          ..write('song: $song, ')
          ..write('status: $status, ')
          ..write('candidates: $candidates, ')
          ..write('selected: $selected, ')
          ..write('failure: $failure')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(jobId, ordinal, song, status, candidates, selected, failure);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ImportEntryRow &&
          other.jobId == this.jobId &&
          other.ordinal == this.ordinal &&
          other.song == this.song &&
          other.status == this.status &&
          other.candidates == this.candidates &&
          other.selected == this.selected &&
          other.failure == this.failure);
}

class PlaylistImportEntriesCompanion extends UpdateCompanion<ImportEntryRow> {
  final Value<String> jobId;
  final Value<int> ordinal;
  final Value<String> song;
  final Value<String> status;
  final Value<String> candidates;
  final Value<String?> selected;
  final Value<String?> failure;
  final Value<int> rowid;
  const PlaylistImportEntriesCompanion({
    this.jobId = const Value.absent(),
    this.ordinal = const Value.absent(),
    this.song = const Value.absent(),
    this.status = const Value.absent(),
    this.candidates = const Value.absent(),
    this.selected = const Value.absent(),
    this.failure = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistImportEntriesCompanion.insert({
    required String jobId,
    required int ordinal,
    required String song,
    required String status,
    this.candidates = const Value.absent(),
    this.selected = const Value.absent(),
    this.failure = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : jobId = Value(jobId),
       ordinal = Value(ordinal),
       song = Value(song),
       status = Value(status);
  static Insertable<ImportEntryRow> custom({
    Expression<String>? jobId,
    Expression<int>? ordinal,
    Expression<String>? song,
    Expression<String>? status,
    Expression<String>? candidates,
    Expression<String>? selected,
    Expression<String>? failure,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (jobId != null) 'job_id': jobId,
      if (ordinal != null) 'ordinal': ordinal,
      if (song != null) 'song': song,
      if (status != null) 'status': status,
      if (candidates != null) 'candidates': candidates,
      if (selected != null) 'selected': selected,
      if (failure != null) 'failure': failure,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistImportEntriesCompanion copyWith({
    Value<String>? jobId,
    Value<int>? ordinal,
    Value<String>? song,
    Value<String>? status,
    Value<String>? candidates,
    Value<String?>? selected,
    Value<String?>? failure,
    Value<int>? rowid,
  }) {
    return PlaylistImportEntriesCompanion(
      jobId: jobId ?? this.jobId,
      ordinal: ordinal ?? this.ordinal,
      song: song ?? this.song,
      status: status ?? this.status,
      candidates: candidates ?? this.candidates,
      selected: selected ?? this.selected,
      failure: failure ?? this.failure,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (jobId.present) {
      map['job_id'] = Variable<String>(jobId.value);
    }
    if (ordinal.present) {
      map['ordinal'] = Variable<int>(ordinal.value);
    }
    if (song.present) {
      map['song'] = Variable<String>(song.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (candidates.present) {
      map['candidates'] = Variable<String>(candidates.value);
    }
    if (selected.present) {
      map['selected'] = Variable<String>(selected.value);
    }
    if (failure.present) {
      map['failure'] = Variable<String>(failure.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistImportEntriesCompanion(')
          ..write('jobId: $jobId, ')
          ..write('ordinal: $ordinal, ')
          ..write('song: $song, ')
          ..write('status: $status, ')
          ..write('candidates: $candidates, ')
          ..write('selected: $selected, ')
          ..write('failure: $failure, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlaylistUnavailableEntriesTable extends PlaylistUnavailableEntries
    with TableInfo<$PlaylistUnavailableEntriesTable, UnavailablePlaylistRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlaylistUnavailableEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES playlists (id) ON DELETE CASCADE',
    ),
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
    requiredDuringInsert: true,
  );
  static const VerificationMeta _songMeta = const VerificationMeta('song');
  @override
  late final GeneratedColumn<String> song = GeneratedColumn<String>(
    'song',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
    'reason',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _spotifyMeta = const VerificationMeta(
    'spotify',
  );
  @override
  late final GeneratedColumn<bool> spotify = GeneratedColumn<bool>(
    'spotify',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("spotify" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    playlistId,
    sortOrder,
    song,
    reason,
    spotify,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'playlist_unavailable_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<UnavailablePlaylistRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    } else if (isInserting) {
      context.missing(_sortOrderMeta);
    }
    if (data.containsKey('song')) {
      context.handle(
        _songMeta,
        song.isAcceptableOrUnknown(data['song']!, _songMeta),
      );
    } else if (isInserting) {
      context.missing(_songMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(
        _reasonMeta,
        reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta),
      );
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('spotify')) {
      context.handle(
        _spotifyMeta,
        spotify.isAcceptableOrUnknown(data['spotify']!, _spotifyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {playlistId, sortOrder},
  ];
  @override
  UnavailablePlaylistRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UnavailablePlaylistRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      song: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}song'],
      )!,
      reason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reason'],
      )!,
      spotify: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}spotify'],
      )!,
    );
  }

  @override
  $PlaylistUnavailableEntriesTable createAlias(String alias) {
    return $PlaylistUnavailableEntriesTable(attachedDatabase, alias);
  }
}

class UnavailablePlaylistRow extends DataClass
    implements Insertable<UnavailablePlaylistRow> {
  final String id;
  final String playlistId;
  final int sortOrder;
  final String song;
  final String reason;
  final bool spotify;
  const UnavailablePlaylistRow({
    required this.id,
    required this.playlistId,
    required this.sortOrder,
    required this.song,
    required this.reason,
    required this.spotify,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['playlist_id'] = Variable<String>(playlistId);
    map['sort_order'] = Variable<int>(sortOrder);
    map['song'] = Variable<String>(song);
    map['reason'] = Variable<String>(reason);
    map['spotify'] = Variable<bool>(spotify);
    return map;
  }

  PlaylistUnavailableEntriesCompanion toCompanion(bool nullToAbsent) {
    return PlaylistUnavailableEntriesCompanion(
      id: Value(id),
      playlistId: Value(playlistId),
      sortOrder: Value(sortOrder),
      song: Value(song),
      reason: Value(reason),
      spotify: Value(spotify),
    );
  }

  factory UnavailablePlaylistRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UnavailablePlaylistRow(
      id: serializer.fromJson<String>(json['id']),
      playlistId: serializer.fromJson<String>(json['playlistId']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      song: serializer.fromJson<String>(json['song']),
      reason: serializer.fromJson<String>(json['reason']),
      spotify: serializer.fromJson<bool>(json['spotify']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'playlistId': serializer.toJson<String>(playlistId),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'song': serializer.toJson<String>(song),
      'reason': serializer.toJson<String>(reason),
      'spotify': serializer.toJson<bool>(spotify),
    };
  }

  UnavailablePlaylistRow copyWith({
    String? id,
    String? playlistId,
    int? sortOrder,
    String? song,
    String? reason,
    bool? spotify,
  }) => UnavailablePlaylistRow(
    id: id ?? this.id,
    playlistId: playlistId ?? this.playlistId,
    sortOrder: sortOrder ?? this.sortOrder,
    song: song ?? this.song,
    reason: reason ?? this.reason,
    spotify: spotify ?? this.spotify,
  );
  UnavailablePlaylistRow copyWithCompanion(
    PlaylistUnavailableEntriesCompanion data,
  ) {
    return UnavailablePlaylistRow(
      id: data.id.present ? data.id.value : this.id,
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      song: data.song.present ? data.song.value : this.song,
      reason: data.reason.present ? data.reason.value : this.reason,
      spotify: data.spotify.present ? data.spotify.value : this.spotify,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UnavailablePlaylistRow(')
          ..write('id: $id, ')
          ..write('playlistId: $playlistId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('song: $song, ')
          ..write('reason: $reason, ')
          ..write('spotify: $spotify')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, playlistId, sortOrder, song, reason, spotify);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnavailablePlaylistRow &&
          other.id == this.id &&
          other.playlistId == this.playlistId &&
          other.sortOrder == this.sortOrder &&
          other.song == this.song &&
          other.reason == this.reason &&
          other.spotify == this.spotify);
}

class PlaylistUnavailableEntriesCompanion
    extends UpdateCompanion<UnavailablePlaylistRow> {
  final Value<String> id;
  final Value<String> playlistId;
  final Value<int> sortOrder;
  final Value<String> song;
  final Value<String> reason;
  final Value<bool> spotify;
  final Value<int> rowid;
  const PlaylistUnavailableEntriesCompanion({
    this.id = const Value.absent(),
    this.playlistId = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.song = const Value.absent(),
    this.reason = const Value.absent(),
    this.spotify = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PlaylistUnavailableEntriesCompanion.insert({
    required String id,
    required String playlistId,
    required int sortOrder,
    required String song,
    required String reason,
    this.spotify = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       playlistId = Value(playlistId),
       sortOrder = Value(sortOrder),
       song = Value(song),
       reason = Value(reason);
  static Insertable<UnavailablePlaylistRow> custom({
    Expression<String>? id,
    Expression<String>? playlistId,
    Expression<int>? sortOrder,
    Expression<String>? song,
    Expression<String>? reason,
    Expression<bool>? spotify,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (playlistId != null) 'playlist_id': playlistId,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (song != null) 'song': song,
      if (reason != null) 'reason': reason,
      if (spotify != null) 'spotify': spotify,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PlaylistUnavailableEntriesCompanion copyWith({
    Value<String>? id,
    Value<String>? playlistId,
    Value<int>? sortOrder,
    Value<String>? song,
    Value<String>? reason,
    Value<bool>? spotify,
    Value<int>? rowid,
  }) {
    return PlaylistUnavailableEntriesCompanion(
      id: id ?? this.id,
      playlistId: playlistId ?? this.playlistId,
      sortOrder: sortOrder ?? this.sortOrder,
      song: song ?? this.song,
      reason: reason ?? this.reason,
      spotify: spotify ?? this.spotify,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (song.present) {
      map['song'] = Variable<String>(song.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (spotify.present) {
      map['spotify'] = Variable<bool>(spotify.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlaylistUnavailableEntriesCompanion(')
          ..write('id: $id, ')
          ..write('playlistId: $playlistId, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('song: $song, ')
          ..write('reason: $reason, ')
          ..write('spotify: $spotify, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $UsersTable users = $UsersTable(this);
  late final $MusicSourcesTable musicSources = $MusicSourcesTable(this);
  late final $DriveFoldersTable driveFolders = $DriveFoldersTable(this);
  late final $ArtistsTable artists = $ArtistsTable(this);
  late final $AlbumsTable albums = $AlbumsTable(this);
  late final $GenresTable genres = $GenresTable(this);
  late final $TracksTable tracks = $TracksTable(this);
  late final $TrackSourcesTable trackSources = $TrackSourcesTable(this);
  late final $PlaylistsTable playlists = $PlaylistsTable(this);
  late final $PlaylistTracksTable playlistTracks = $PlaylistTracksTable(this);
  late final $FavoritesTable favorites = $FavoritesTable(this);
  late final $AlbumFavoritesTable albumFavorites = $AlbumFavoritesTable(this);
  late final $YouTubeLibraryCollectionsTable youTubeLibraryCollections =
      $YouTubeLibraryCollectionsTable(this);
  late final $RecentlyPlayedTable recentlyPlayed = $RecentlyPlayedTable(this);
  late final $PlaybackQueueTable playbackQueue = $PlaybackQueueTable(this);
  late final $CacheEntriesTable cacheEntries = $CacheEntriesTable(this);
  late final $DownloadedCollectionsTable downloadedCollections =
      $DownloadedCollectionsTable(this);
  late final $SyncRunsTable syncRuns = $SyncRunsTable(this);
  late final $DiscoveredFilesTable discoveredFiles = $DiscoveredFilesTable(
    this,
  );
  late final $SyncErrorsTable syncErrors = $SyncErrorsTable(this);
  late final $ArtworksTable artworks = $ArtworksTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final $PlaybackStatesTable playbackStates = $PlaybackStatesTable(this);
  late final $LyricsTable lyrics = $LyricsTable(this);
  late final $OnlineLyricsTable onlineLyrics = $OnlineLyricsTable(this);
  late final $LyricLinesTable lyricLines = $LyricLinesTable(this);
  late final $LyricWordsTable lyricWords = $LyricWordsTable(this);
  late final $LastFmAccountsTable lastFmAccounts = $LastFmAccountsTable(this);
  late final $PendingScrobblesTable pendingScrobbles = $PendingScrobblesTable(
    this,
  );
  late final $ScrobbleHistoryTable scrobbleHistory = $ScrobbleHistoryTable(
    this,
  );
  late final $PendingListenBrainzListensTable pendingListenBrainzListens =
      $PendingListenBrainzListensTable(this);
  late final $PlaylistImportJobsTable playlistImportJobs =
      $PlaylistImportJobsTable(this);
  late final $PlaylistImportEntriesTable playlistImportEntries =
      $PlaylistImportEntriesTable(this);
  late final $PlaylistUnavailableEntriesTable playlistUnavailableEntries =
      $PlaylistUnavailableEntriesTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    users,
    musicSources,
    driveFolders,
    artists,
    albums,
    genres,
    tracks,
    trackSources,
    playlists,
    playlistTracks,
    favorites,
    albumFavorites,
    youTubeLibraryCollections,
    recentlyPlayed,
    playbackQueue,
    cacheEntries,
    downloadedCollections,
    syncRuns,
    discoveredFiles,
    syncErrors,
    artworks,
    appSettings,
    playbackStates,
    lyrics,
    onlineLyrics,
    lyricLines,
    lyricWords,
    lastFmAccounts,
    pendingScrobbles,
    scrobbleHistory,
    pendingListenBrainzListens,
    playlistImportJobs,
    playlistImportEntries,
    playlistUnavailableEntries,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tracks',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('track_sources', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'playlists',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('playlist_import_jobs', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'playlist_import_jobs',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('playlist_import_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'playlists',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [
        TableUpdate('playlist_unavailable_entries', kind: UpdateKind.delete),
      ],
    ),
  ]);
}

typedef $$UsersTableCreateCompanionBuilder = UsersCompanion Function({
  required String id,
  required String email,
  Value<String?> displayName,
  Value<String?> photoUrl,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$UsersTableUpdateCompanionBuilder = UsersCompanion Function({
  Value<String> id,
  Value<String> email,
  Value<String?> displayName,
  Value<String?> photoUrl,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$UsersTableFilterComposer extends Composer<_$AppDatabase, $UsersTable> {
  $$UsersTableFilterComposer({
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

  ColumnFilters<String> get email => $composableBuilder(
    column: $table.email,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get photoUrl => $composableBuilder(
    column: $table.photoUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UsersTableOrderingComposer
    extends Composer<_$AppDatabase, $UsersTable> {
  $$UsersTableOrderingComposer({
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

  ColumnOrderings<String> get email => $composableBuilder(
    column: $table.email,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get photoUrl => $composableBuilder(
    column: $table.photoUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UsersTableAnnotationComposer
    extends Composer<_$AppDatabase, $UsersTable> {
  $$UsersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get email =>
      $composableBuilder(column: $table.email, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
    column: $table.displayName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get photoUrl =>
      $composableBuilder(column: $table.photoUrl, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$UsersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UsersTable,
          User,
          $$UsersTableFilterComposer,
          $$UsersTableOrderingComposer,
          $$UsersTableAnnotationComposer,
          $$UsersTableCreateCompanionBuilder,
          $$UsersTableUpdateCompanionBuilder,
          (User, BaseReferences<_$AppDatabase, $UsersTable, User>),
          User,
          PrefetchHooks Function()
        > {
  $$UsersTableTableManager(_$AppDatabase db, $UsersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UsersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UsersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UsersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> email = const Value.absent(),
                Value<String?> displayName = const Value.absent(),
                Value<String?> photoUrl = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UsersCompanion(
                id: id,
                email: email,
                displayName: displayName,
                photoUrl: photoUrl,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String email,
                Value<String?> displayName = const Value.absent(),
                Value<String?> photoUrl = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => UsersCompanion.insert(
                id: id,
                email: email,
                displayName: displayName,
                photoUrl: photoUrl,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UsersTable, User>(table),
                  BaseReferences<_$AppDatabase, $UsersTable, User>(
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

typedef $$UsersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UsersTable,
      User,
      $$UsersTableFilterComposer,
      $$UsersTableOrderingComposer,
      $$UsersTableAnnotationComposer,
      $$UsersTableCreateCompanionBuilder,
      $$UsersTableUpdateCompanionBuilder,
      (User, BaseReferences<_$AppDatabase, $UsersTable, User>),
      User,
      PrefetchHooks Function()
    >;
typedef $$MusicSourcesTableCreateCompanionBuilder =
    MusicSourcesCompanion Function({
      required String id,
      required String type,
      required String accountEmail,
      Value<String?> rootFolderId,
      Value<String?> rootFolderName,
      required DateTime createdAt,
      Value<DateTime?> lastSyncedAt,
      Value<int> rowid,
    });
typedef $$MusicSourcesTableUpdateCompanionBuilder =
    MusicSourcesCompanion Function({
      Value<String> id,
      Value<String> type,
      Value<String> accountEmail,
      Value<String?> rootFolderId,
      Value<String?> rootFolderName,
      Value<DateTime> createdAt,
      Value<DateTime?> lastSyncedAt,
      Value<int> rowid,
    });

class $$MusicSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $MusicSourcesTable> {
  $$MusicSourcesTableFilterComposer({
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

  ColumnFilters<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accountEmail => $composableBuilder(
    column: $table.accountEmail,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rootFolderId => $composableBuilder(
    column: $table.rootFolderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rootFolderName => $composableBuilder(
    column: $table.rootFolderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MusicSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $MusicSourcesTable> {
  $$MusicSourcesTableOrderingComposer({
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

  ColumnOrderings<String> get type => $composableBuilder(
    column: $table.type,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accountEmail => $composableBuilder(
    column: $table.accountEmail,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rootFolderId => $composableBuilder(
    column: $table.rootFolderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rootFolderName => $composableBuilder(
    column: $table.rootFolderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MusicSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MusicSourcesTable> {
  $$MusicSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get accountEmail => $composableBuilder(
    column: $table.accountEmail,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rootFolderId => $composableBuilder(
    column: $table.rootFolderId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rootFolderName => $composableBuilder(
    column: $table.rootFolderName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );
}

class $$MusicSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MusicSourcesTable,
          MusicSource,
          $$MusicSourcesTableFilterComposer,
          $$MusicSourcesTableOrderingComposer,
          $$MusicSourcesTableAnnotationComposer,
          $$MusicSourcesTableCreateCompanionBuilder,
          $$MusicSourcesTableUpdateCompanionBuilder,
          (
            MusicSource,
            BaseReferences<_$AppDatabase, $MusicSourcesTable, MusicSource>,
          ),
          MusicSource,
          PrefetchHooks Function()
        > {
  $$MusicSourcesTableTableManager(_$AppDatabase db, $MusicSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MusicSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MusicSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MusicSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> accountEmail = const Value.absent(),
                Value<String?> rootFolderId = const Value.absent(),
                Value<String?> rootFolderName = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MusicSourcesCompanion(
                id: id,
                type: type,
                accountEmail: accountEmail,
                rootFolderId: rootFolderId,
                rootFolderName: rootFolderName,
                createdAt: createdAt,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String type,
                required String accountEmail,
                Value<String?> rootFolderId = const Value.absent(),
                Value<String?> rootFolderName = const Value.absent(),
                required DateTime createdAt,
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MusicSourcesCompanion.insert(
                id: id,
                type: type,
                accountEmail: accountEmail,
                rootFolderId: rootFolderId,
                rootFolderName: rootFolderName,
                createdAt: createdAt,
                lastSyncedAt: lastSyncedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MusicSourcesTable, MusicSource>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $MusicSourcesTable,
                    MusicSource
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MusicSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MusicSourcesTable,
      MusicSource,
      $$MusicSourcesTableFilterComposer,
      $$MusicSourcesTableOrderingComposer,
      $$MusicSourcesTableAnnotationComposer,
      $$MusicSourcesTableCreateCompanionBuilder,
      $$MusicSourcesTableUpdateCompanionBuilder,
      (
        MusicSource,
        BaseReferences<_$AppDatabase, $MusicSourcesTable, MusicSource>,
      ),
      MusicSource,
      PrefetchHooks Function()
    >;
typedef $$DriveFoldersTableCreateCompanionBuilder =
    DriveFoldersCompanion Function({
      required String id,
      required String sourceId,
      required String folderId,
      required String name,
      Value<String?> parentFolderId,
      required String path,
      Value<int> rowid,
    });
typedef $$DriveFoldersTableUpdateCompanionBuilder =
    DriveFoldersCompanion Function({
      Value<String> id,
      Value<String> sourceId,
      Value<String> folderId,
      Value<String> name,
      Value<String?> parentFolderId,
      Value<String> path,
      Value<int> rowid,
    });

class $$DriveFoldersTableFilterComposer
    extends Composer<_$AppDatabase, $DriveFoldersTable> {
  $$DriveFoldersTableFilterComposer({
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

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentFolderId => $composableBuilder(
    column: $table.parentFolderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DriveFoldersTableOrderingComposer
    extends Composer<_$AppDatabase, $DriveFoldersTable> {
  $$DriveFoldersTableOrderingComposer({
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

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentFolderId => $composableBuilder(
    column: $table.parentFolderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DriveFoldersTableAnnotationComposer
    extends Composer<_$AppDatabase, $DriveFoldersTable> {
  $$DriveFoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get parentFolderId => $composableBuilder(
    column: $table.parentFolderId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);
}

class $$DriveFoldersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DriveFoldersTable,
          DriveFolder,
          $$DriveFoldersTableFilterComposer,
          $$DriveFoldersTableOrderingComposer,
          $$DriveFoldersTableAnnotationComposer,
          $$DriveFoldersTableCreateCompanionBuilder,
          $$DriveFoldersTableUpdateCompanionBuilder,
          (
            DriveFolder,
            BaseReferences<_$AppDatabase, $DriveFoldersTable, DriveFolder>,
          ),
          DriveFolder,
          PrefetchHooks Function()
        > {
  $$DriveFoldersTableTableManager(_$AppDatabase db, $DriveFoldersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DriveFoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DriveFoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DriveFoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> parentFolderId = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DriveFoldersCompanion(
                id: id,
                sourceId: sourceId,
                folderId: folderId,
                name: name,
                parentFolderId: parentFolderId,
                path: path,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceId,
                required String folderId,
                required String name,
                Value<String?> parentFolderId = const Value.absent(),
                required String path,
                Value<int> rowid = const Value.absent(),
              }) => DriveFoldersCompanion.insert(
                id: id,
                sourceId: sourceId,
                folderId: folderId,
                name: name,
                parentFolderId: parentFolderId,
                path: path,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DriveFoldersTable, DriveFolder>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DriveFoldersTable,
                    DriveFolder
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DriveFoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DriveFoldersTable,
      DriveFolder,
      $$DriveFoldersTableFilterComposer,
      $$DriveFoldersTableOrderingComposer,
      $$DriveFoldersTableAnnotationComposer,
      $$DriveFoldersTableCreateCompanionBuilder,
      $$DriveFoldersTableUpdateCompanionBuilder,
      (
        DriveFolder,
        BaseReferences<_$AppDatabase, $DriveFoldersTable, DriveFolder>,
      ),
      DriveFolder,
      PrefetchHooks Function()
    >;
typedef $$ArtistsTableCreateCompanionBuilder = ArtistsCompanion Function({
  required String id,
  required String name,
  required String normalizedName,
  Value<String?> artworkPath,
  Value<int> trackCount,
  Value<int> albumCount,
  Value<int> rowid,
});
typedef $$ArtistsTableUpdateCompanionBuilder = ArtistsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> normalizedName,
  Value<String?> artworkPath,
  Value<int> trackCount,
  Value<int> albumCount,
  Value<int> rowid,
});

class $$ArtistsTableFilterComposer
    extends Composer<_$AppDatabase, $ArtistsTable> {
  $$ArtistsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ArtistsTableOrderingComposer
    extends Composer<_$AppDatabase, $ArtistsTable> {
  $$ArtistsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ArtistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ArtistsTable> {
  $$ArtistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => column,
  );
}

class $$ArtistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ArtistsTable,
          ArtistRow,
          $$ArtistsTableFilterComposer,
          $$ArtistsTableOrderingComposer,
          $$ArtistsTableAnnotationComposer,
          $$ArtistsTableCreateCompanionBuilder,
          $$ArtistsTableUpdateCompanionBuilder,
          (ArtistRow, BaseReferences<_$AppDatabase, $ArtistsTable, ArtistRow>),
          ArtistRow,
          PrefetchHooks Function()
        > {
  $$ArtistsTableTableManager(_$AppDatabase db, $ArtistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ArtistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ArtistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ArtistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> normalizedName = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<int> albumCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArtistsCompanion(
                id: id,
                name: name,
                normalizedName: normalizedName,
                artworkPath: artworkPath,
                trackCount: trackCount,
                albumCount: albumCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String normalizedName,
                Value<String?> artworkPath = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<int> albumCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArtistsCompanion.insert(
                id: id,
                name: name,
                normalizedName: normalizedName,
                artworkPath: artworkPath,
                trackCount: trackCount,
                albumCount: albumCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ArtistsTable, ArtistRow>(table),
                  BaseReferences<_$AppDatabase, $ArtistsTable, ArtistRow>(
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

typedef $$ArtistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ArtistsTable,
      ArtistRow,
      $$ArtistsTableFilterComposer,
      $$ArtistsTableOrderingComposer,
      $$ArtistsTableAnnotationComposer,
      $$ArtistsTableCreateCompanionBuilder,
      $$ArtistsTableUpdateCompanionBuilder,
      (ArtistRow, BaseReferences<_$AppDatabase, $ArtistsTable, ArtistRow>),
      ArtistRow,
      PrefetchHooks Function()
    >;
typedef $$AlbumsTableCreateCompanionBuilder = AlbumsCompanion Function({
  required String id,
  required String albumKey,
  required String title,
  required String normalizedTitle,
  Value<String?> artistId,
  Value<String?> artistName,
  Value<int?> year,
  Value<String?> artworkPath,
  Value<String?> driveArtworkFingerprint,
  Value<int> trackCount,
  Value<int> totalDurationMs,
  Value<int> rowid,
});
typedef $$AlbumsTableUpdateCompanionBuilder = AlbumsCompanion Function({
  Value<String> id,
  Value<String> albumKey,
  Value<String> title,
  Value<String> normalizedTitle,
  Value<String?> artistId,
  Value<String?> artistName,
  Value<int?> year,
  Value<String?> artworkPath,
  Value<String?> driveArtworkFingerprint,
  Value<int> trackCount,
  Value<int> totalDurationMs,
  Value<int> rowid,
});

class $$AlbumsTableFilterComposer
    extends Composer<_$AppDatabase, $AlbumsTable> {
  $$AlbumsTableFilterComposer({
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

  ColumnFilters<String> get albumKey => $composableBuilder(
    column: $table.albumKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get normalizedTitle => $composableBuilder(
    column: $table.normalizedTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveArtworkFingerprint => $composableBuilder(
    column: $table.driveArtworkFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalDurationMs => $composableBuilder(
    column: $table.totalDurationMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlbumsTableOrderingComposer
    extends Composer<_$AppDatabase, $AlbumsTable> {
  $$AlbumsTableOrderingComposer({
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

  ColumnOrderings<String> get albumKey => $composableBuilder(
    column: $table.albumKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get normalizedTitle => $composableBuilder(
    column: $table.normalizedTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveArtworkFingerprint => $composableBuilder(
    column: $table.driveArtworkFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalDurationMs => $composableBuilder(
    column: $table.totalDurationMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlbumsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AlbumsTable> {
  $$AlbumsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get albumKey =>
      $composableBuilder(column: $table.albumKey, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get normalizedTitle => $composableBuilder(
    column: $table.normalizedTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get driveArtworkFingerprint => $composableBuilder(
    column: $table.driveArtworkFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalDurationMs => $composableBuilder(
    column: $table.totalDurationMs,
    builder: (column) => column,
  );
}

class $$AlbumsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AlbumsTable,
          AlbumRow,
          $$AlbumsTableFilterComposer,
          $$AlbumsTableOrderingComposer,
          $$AlbumsTableAnnotationComposer,
          $$AlbumsTableCreateCompanionBuilder,
          $$AlbumsTableUpdateCompanionBuilder,
          (AlbumRow, BaseReferences<_$AppDatabase, $AlbumsTable, AlbumRow>),
          AlbumRow,
          PrefetchHooks Function()
        > {
  $$AlbumsTableTableManager(_$AppDatabase db, $AlbumsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlbumsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlbumsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlbumsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> albumKey = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> normalizedTitle = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> driveArtworkFingerprint = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<int> totalDurationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumsCompanion(
                id: id,
                albumKey: albumKey,
                title: title,
                normalizedTitle: normalizedTitle,
                artistId: artistId,
                artistName: artistName,
                year: year,
                artworkPath: artworkPath,
                driveArtworkFingerprint: driveArtworkFingerprint,
                trackCount: trackCount,
                totalDurationMs: totalDurationMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String albumKey,
                required String title,
                required String normalizedTitle,
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> driveArtworkFingerprint = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<int> totalDurationMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumsCompanion.insert(
                id: id,
                albumKey: albumKey,
                title: title,
                normalizedTitle: normalizedTitle,
                artistId: artistId,
                artistName: artistName,
                year: year,
                artworkPath: artworkPath,
                driveArtworkFingerprint: driveArtworkFingerprint,
                trackCount: trackCount,
                totalDurationMs: totalDurationMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlbumsTable, AlbumRow>(table),
                  BaseReferences<_$AppDatabase, $AlbumsTable, AlbumRow>(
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

typedef $$AlbumsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AlbumsTable,
      AlbumRow,
      $$AlbumsTableFilterComposer,
      $$AlbumsTableOrderingComposer,
      $$AlbumsTableAnnotationComposer,
      $$AlbumsTableCreateCompanionBuilder,
      $$AlbumsTableUpdateCompanionBuilder,
      (AlbumRow, BaseReferences<_$AppDatabase, $AlbumsTable, AlbumRow>),
      AlbumRow,
      PrefetchHooks Function()
    >;
typedef $$GenresTableCreateCompanionBuilder = GenresCompanion Function({
  required String id,
  required String name,
  required String normalizedName,
  Value<int> rowid,
});
typedef $$GenresTableUpdateCompanionBuilder = GenresCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> normalizedName,
  Value<int> rowid,
});

class $$GenresTableFilterComposer
    extends Composer<_$AppDatabase, $GenresTable> {
  $$GenresTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => ColumnFilters(column),
  );
}

class $$GenresTableOrderingComposer
    extends Composer<_$AppDatabase, $GenresTable> {
  $$GenresTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GenresTableAnnotationComposer
    extends Composer<_$AppDatabase, $GenresTable> {
  $$GenresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get normalizedName => $composableBuilder(
    column: $table.normalizedName,
    builder: (column) => column,
  );
}

class $$GenresTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $GenresTable,
          GenreRow,
          $$GenresTableFilterComposer,
          $$GenresTableOrderingComposer,
          $$GenresTableAnnotationComposer,
          $$GenresTableCreateCompanionBuilder,
          $$GenresTableUpdateCompanionBuilder,
          (GenreRow, BaseReferences<_$AppDatabase, $GenresTable, GenreRow>),
          GenreRow,
          PrefetchHooks Function()
        > {
  $$GenresTableTableManager(_$AppDatabase db, $GenresTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GenresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GenresTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GenresTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> normalizedName = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GenresCompanion(
                id: id,
                name: name,
                normalizedName: normalizedName,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String normalizedName,
                Value<int> rowid = const Value.absent(),
              }) => GenresCompanion.insert(
                id: id,
                name: name,
                normalizedName: normalizedName,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GenresTable, GenreRow>(table),
                  BaseReferences<_$AppDatabase, $GenresTable, GenreRow>(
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

typedef $$GenresTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $GenresTable,
      GenreRow,
      $$GenresTableFilterComposer,
      $$GenresTableOrderingComposer,
      $$GenresTableAnnotationComposer,
      $$GenresTableCreateCompanionBuilder,
      $$GenresTableUpdateCompanionBuilder,
      (GenreRow, BaseReferences<_$AppDatabase, $GenresTable, GenreRow>),
      GenreRow,
      PrefetchHooks Function()
    >;
typedef $$TracksTableCreateCompanionBuilder = TracksCompanion Function({
  required String id,
  Value<String?> driveFileId,
  Value<String?> youtubeVideoId,
  Value<String?> artworkUrl,
  required String sourceId,
  required String title,
  required String normalizedTitle,
  Value<String?> artistId,
  Value<String?> artistName,
  Value<String?> albumId,
  Value<String?> albumName,
  Value<String?> albumArtist,
  Value<String?> genre,
  Value<int?> trackNumber,
  Value<int?> discNumber,
  Value<int?> year,
  Value<int> durationMs,
  Value<int?> bitrate,
  Value<int?> sampleRate,
  Value<int?> bitDepth,
  Value<int?> channels,
  Value<String?> format,
  Value<int> fileSize,
  Value<String?> mimeType,
  Value<DateTime?> driveModifiedAt,
  Value<String?> driveMd5Checksum,
  Value<String?> localPath,
  Value<String?> artworkPath,
  Value<String?> embeddedArtworkPath,
  Value<String?> sidecarFingerprint,
  Value<bool> isCached,
  Value<bool> isPinnedOffline,
  Value<String?> rawMetadataJson,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$TracksTableUpdateCompanionBuilder = TracksCompanion Function({
  Value<String> id,
  Value<String?> driveFileId,
  Value<String?> youtubeVideoId,
  Value<String?> artworkUrl,
  Value<String> sourceId,
  Value<String> title,
  Value<String> normalizedTitle,
  Value<String?> artistId,
  Value<String?> artistName,
  Value<String?> albumId,
  Value<String?> albumName,
  Value<String?> albumArtist,
  Value<String?> genre,
  Value<int?> trackNumber,
  Value<int?> discNumber,
  Value<int?> year,
  Value<int> durationMs,
  Value<int?> bitrate,
  Value<int?> sampleRate,
  Value<int?> bitDepth,
  Value<int?> channels,
  Value<String?> format,
  Value<int> fileSize,
  Value<String?> mimeType,
  Value<DateTime?> driveModifiedAt,
  Value<String?> driveMd5Checksum,
  Value<String?> localPath,
  Value<String?> artworkPath,
  Value<String?> embeddedArtworkPath,
  Value<String?> sidecarFingerprint,
  Value<bool> isCached,
  Value<bool> isPinnedOffline,
  Value<String?> rawMetadataJson,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$TracksTableReferences
    extends BaseReferences<_$AppDatabase, $TracksTable, TrackRow> {
  $$TracksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TrackSourcesTable, List<TrackSource>>
  _trackSourcesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.trackSources,
    aliasName: 'tracks__id__track_sources__track_id',
  );

  $$TrackSourcesTableProcessedTableManager get trackSourcesRefs {
    final manager = $$TrackSourcesTableTableManager(
      $_db,
      $_db.trackSources,
    ).filter((f) => f.trackId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_trackSourcesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TracksTableFilterComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableFilterComposer({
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

  ColumnFilters<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get youtubeVideoId => $composableBuilder(
    column: $table.youtubeVideoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get normalizedTitle => $composableBuilder(
    column: $table.normalizedTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitDepth => $composableBuilder(
    column: $table.bitDepth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get driveModifiedAt => $composableBuilder(
    column: $table.driveModifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveMd5Checksum => $composableBuilder(
    column: $table.driveMd5Checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get embeddedArtworkPath => $composableBuilder(
    column: $table.embeddedArtworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sidecarFingerprint => $composableBuilder(
    column: $table.sidecarFingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isCached => $composableBuilder(
    column: $table.isCached,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinnedOffline => $composableBuilder(
    column: $table.isPinnedOffline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawMetadataJson => $composableBuilder(
    column: $table.rawMetadataJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> trackSourcesRefs(
    Expression<bool> Function($$TrackSourcesTableFilterComposer f) f,
  ) {
    final $$TrackSourcesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.trackSources,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackSourcesTableFilterComposer(
            $db: $db,
            $table: $db.trackSources,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TracksTableOrderingComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableOrderingComposer({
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

  ColumnOrderings<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get youtubeVideoId => $composableBuilder(
    column: $table.youtubeVideoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get normalizedTitle => $composableBuilder(
    column: $table.normalizedTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitDepth => $composableBuilder(
    column: $table.bitDepth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get driveModifiedAt => $composableBuilder(
    column: $table.driveModifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveMd5Checksum => $composableBuilder(
    column: $table.driveMd5Checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get embeddedArtworkPath => $composableBuilder(
    column: $table.embeddedArtworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sidecarFingerprint => $composableBuilder(
    column: $table.sidecarFingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isCached => $composableBuilder(
    column: $table.isCached,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinnedOffline => $composableBuilder(
    column: $table.isPinnedOffline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawMetadataJson => $composableBuilder(
    column: $table.rawMetadataJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TracksTable> {
  $$TracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get youtubeVideoId => $composableBuilder(
    column: $table.youtubeVideoId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get normalizedTitle => $composableBuilder(
    column: $table.normalizedTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get albumName =>
      $composableBuilder(column: $table.albumName, builder: (column) => column);

  GeneratedColumn<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => column,
  );

  GeneratedColumn<String> get genre =>
      $composableBuilder(column: $table.genre, builder: (column) => column);

  GeneratedColumn<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitrate =>
      $composableBuilder(column: $table.bitrate, builder: (column) => column);

  GeneratedColumn<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitDepth =>
      $composableBuilder(column: $table.bitDepth, builder: (column) => column);

  GeneratedColumn<int> get channels =>
      $composableBuilder(column: $table.channels, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<int> get fileSize =>
      $composableBuilder(column: $table.fileSize, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<DateTime> get driveModifiedAt => $composableBuilder(
    column: $table.driveModifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get driveMd5Checksum => $composableBuilder(
    column: $table.driveMd5Checksum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get embeddedArtworkPath => $composableBuilder(
    column: $table.embeddedArtworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sidecarFingerprint => $composableBuilder(
    column: $table.sidecarFingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isCached =>
      $composableBuilder(column: $table.isCached, builder: (column) => column);

  GeneratedColumn<bool> get isPinnedOffline => $composableBuilder(
    column: $table.isPinnedOffline,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawMetadataJson => $composableBuilder(
    column: $table.rawMetadataJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> trackSourcesRefs<T extends Object>(
    Expression<T> Function($$TrackSourcesTableAnnotationComposer a) f,
  ) {
    final $$TrackSourcesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.trackSources,
      getReferencedColumn: (t) => t.trackId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TrackSourcesTableAnnotationComposer(
            $db: $db,
            $table: $db.trackSources,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TracksTable,
          TrackRow,
          $$TracksTableFilterComposer,
          $$TracksTableOrderingComposer,
          $$TracksTableAnnotationComposer,
          $$TracksTableCreateCompanionBuilder,
          $$TracksTableUpdateCompanionBuilder,
          (TrackRow, $$TracksTableReferences),
          TrackRow,
          PrefetchHooks Function({bool trackSourcesRefs})
        > {
  $$TracksTableTableManager(_$AppDatabase db, $TracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> driveFileId = const Value.absent(),
                Value<String?> youtubeVideoId = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> normalizedTitle = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> albumName = const Value.absent(),
                Value<String?> albumArtist = const Value.absent(),
                Value<String?> genre = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<int?> discNumber = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<int?> bitDepth = const Value.absent(),
                Value<int?> channels = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<int> fileSize = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<DateTime?> driveModifiedAt = const Value.absent(),
                Value<String?> driveMd5Checksum = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> embeddedArtworkPath = const Value.absent(),
                Value<String?> sidecarFingerprint = const Value.absent(),
                Value<bool> isCached = const Value.absent(),
                Value<bool> isPinnedOffline = const Value.absent(),
                Value<String?> rawMetadataJson = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TracksCompanion(
                id: id,
                driveFileId: driveFileId,
                youtubeVideoId: youtubeVideoId,
                artworkUrl: artworkUrl,
                sourceId: sourceId,
                title: title,
                normalizedTitle: normalizedTitle,
                artistId: artistId,
                artistName: artistName,
                albumId: albumId,
                albumName: albumName,
                albumArtist: albumArtist,
                genre: genre,
                trackNumber: trackNumber,
                discNumber: discNumber,
                year: year,
                durationMs: durationMs,
                bitrate: bitrate,
                sampleRate: sampleRate,
                bitDepth: bitDepth,
                channels: channels,
                format: format,
                fileSize: fileSize,
                mimeType: mimeType,
                driveModifiedAt: driveModifiedAt,
                driveMd5Checksum: driveMd5Checksum,
                localPath: localPath,
                artworkPath: artworkPath,
                embeddedArtworkPath: embeddedArtworkPath,
                sidecarFingerprint: sidecarFingerprint,
                isCached: isCached,
                isPinnedOffline: isPinnedOffline,
                rawMetadataJson: rawMetadataJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> driveFileId = const Value.absent(),
                Value<String?> youtubeVideoId = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                required String sourceId,
                required String title,
                required String normalizedTitle,
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> albumName = const Value.absent(),
                Value<String?> albumArtist = const Value.absent(),
                Value<String?> genre = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<int?> discNumber = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<int?> bitDepth = const Value.absent(),
                Value<int?> channels = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<int> fileSize = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<DateTime?> driveModifiedAt = const Value.absent(),
                Value<String?> driveMd5Checksum = const Value.absent(),
                Value<String?> localPath = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> embeddedArtworkPath = const Value.absent(),
                Value<String?> sidecarFingerprint = const Value.absent(),
                Value<bool> isCached = const Value.absent(),
                Value<bool> isPinnedOffline = const Value.absent(),
                Value<String?> rawMetadataJson = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => TracksCompanion.insert(
                id: id,
                driveFileId: driveFileId,
                youtubeVideoId: youtubeVideoId,
                artworkUrl: artworkUrl,
                sourceId: sourceId,
                title: title,
                normalizedTitle: normalizedTitle,
                artistId: artistId,
                artistName: artistName,
                albumId: albumId,
                albumName: albumName,
                albumArtist: albumArtist,
                genre: genre,
                trackNumber: trackNumber,
                discNumber: discNumber,
                year: year,
                durationMs: durationMs,
                bitrate: bitrate,
                sampleRate: sampleRate,
                bitDepth: bitDepth,
                channels: channels,
                format: format,
                fileSize: fileSize,
                mimeType: mimeType,
                driveModifiedAt: driveModifiedAt,
                driveMd5Checksum: driveMd5Checksum,
                localPath: localPath,
                artworkPath: artworkPath,
                embeddedArtworkPath: embeddedArtworkPath,
                sidecarFingerprint: sidecarFingerprint,
                isCached: isCached,
                isPinnedOffline: isPinnedOffline,
                rawMetadataJson: rawMetadataJson,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TracksTable, TrackRow>(table),
                  $$TracksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackSourcesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (trackSourcesRefs) db.trackSources],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (trackSourcesRefs)
                    await $_getPrefetchedData<
                      TrackRow,
                      $TracksTable,
                      TrackSource
                    >(
                      currentTable: table,
                      referencedTable: $$TracksTableReferences
                          ._trackSourcesRefsTable(db),
                      managerFromTypedResult: (p0) => $$TracksTableReferences(
                        db,
                        table,
                        p0,
                      ).trackSourcesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.trackId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TracksTable,
      TrackRow,
      $$TracksTableFilterComposer,
      $$TracksTableOrderingComposer,
      $$TracksTableAnnotationComposer,
      $$TracksTableCreateCompanionBuilder,
      $$TracksTableUpdateCompanionBuilder,
      (TrackRow, $$TracksTableReferences),
      TrackRow,
      PrefetchHooks Function({bool trackSourcesRefs})
    >;
typedef $$TrackSourcesTableCreateCompanionBuilder =
    TrackSourcesCompanion Function({
      required String sourceId,
      required String trackId,
      Value<int> rowid,
    });
typedef $$TrackSourcesTableUpdateCompanionBuilder =
    TrackSourcesCompanion Function({
      Value<String> sourceId,
      Value<String> trackId,
      Value<int> rowid,
    });

final class $$TrackSourcesTableReferences
    extends BaseReferences<_$AppDatabase, $TrackSourcesTable, TrackSource> {
  $$TrackSourcesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TracksTable _trackIdTable(_$AppDatabase db) =>
      db.tracks.createAlias('track_sources__track_id__tracks__id');

  $$TracksTableProcessedTableManager get trackId {
    final $_column = $_itemColumn<String>('track_id')!;

    final manager = $$TracksTableTableManager(
      $_db,
      $_db.tracks,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_trackIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$TrackSourcesTableFilterComposer
    extends Composer<_$AppDatabase, $TrackSourcesTable> {
  $$TrackSourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  $$TracksTableFilterComposer get trackId {
    final $$TracksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableFilterComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackSourcesTableOrderingComposer
    extends Composer<_$AppDatabase, $TrackSourcesTable> {
  $$TrackSourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  $$TracksTableOrderingComposer get trackId {
    final $$TracksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableOrderingComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackSourcesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TrackSourcesTable> {
  $$TrackSourcesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  $$TracksTableAnnotationComposer get trackId {
    final $$TracksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.trackId,
      referencedTable: $db.tracks,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TracksTableAnnotationComposer(
            $db: $db,
            $table: $db.tracks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TrackSourcesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TrackSourcesTable,
          TrackSource,
          $$TrackSourcesTableFilterComposer,
          $$TrackSourcesTableOrderingComposer,
          $$TrackSourcesTableAnnotationComposer,
          $$TrackSourcesTableCreateCompanionBuilder,
          $$TrackSourcesTableUpdateCompanionBuilder,
          (TrackSource, $$TrackSourcesTableReferences),
          TrackSource,
          PrefetchHooks Function({bool trackId})
        > {
  $$TrackSourcesTableTableManager(_$AppDatabase db, $TrackSourcesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TrackSourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TrackSourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TrackSourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> sourceId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TrackSourcesCompanion(
                sourceId: sourceId,
                trackId: trackId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String sourceId,
                required String trackId,
                Value<int> rowid = const Value.absent(),
              }) => TrackSourcesCompanion.insert(
                sourceId: sourceId,
                trackId: trackId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TrackSourcesTable, TrackSource>(table),
                  $$TrackSourcesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({trackId = false}) {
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
                    if (trackId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.trackId,
                        referencedTable: $$TrackSourcesTableReferences
                            ._trackIdTable(db),
                        referencedColumn: $$TrackSourcesTableReferences
                            ._trackIdTable(db)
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

typedef $$TrackSourcesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TrackSourcesTable,
      TrackSource,
      $$TrackSourcesTableFilterComposer,
      $$TrackSourcesTableOrderingComposer,
      $$TrackSourcesTableAnnotationComposer,
      $$TrackSourcesTableCreateCompanionBuilder,
      $$TrackSourcesTableUpdateCompanionBuilder,
      (TrackSource, $$TrackSourcesTableReferences),
      TrackSource,
      PrefetchHooks Function({bool trackId})
    >;
typedef $$PlaylistsTableCreateCompanionBuilder = PlaylistsCompanion Function({
  required String id,
  required String name,
  Value<String?> description,
  Value<String?> artworkPath,
  Value<String?> youtubePlaylistId,
  Value<int> trackCount,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$PlaylistsTableUpdateCompanionBuilder = PlaylistsCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String?> description,
  Value<String?> artworkPath,
  Value<String?> youtubePlaylistId,
  Value<int> trackCount,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

final class $$PlaylistsTableReferences
    extends BaseReferences<_$AppDatabase, $PlaylistsTable, PlaylistRow> {
  $$PlaylistsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$PlaylistImportJobsTable, List<ImportJobRow>>
  _playlistImportJobsRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.playlistImportJobs,
        aliasName: 'playlists__id__playlist_import_jobs__playlist_id',
      );

  $$PlaylistImportJobsTableProcessedTableManager get playlistImportJobsRefs {
    final manager = $$PlaylistImportJobsTableTableManager(
      $_db,
      $_db.playlistImportJobs,
    ).filter((f) => f.playlistId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _playlistImportJobsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $PlaylistUnavailableEntriesTable,
    List<UnavailablePlaylistRow>
  >
  _playlistUnavailableEntriesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.playlistUnavailableEntries,
        aliasName: 'playlists__id__playlist_unavailable_entries__playlist_id',
      );

  $$PlaylistUnavailableEntriesTableProcessedTableManager
  get playlistUnavailableEntriesRefs {
    final manager = $$PlaylistUnavailableEntriesTableTableManager(
      $_db,
      $_db.playlistUnavailableEntries,
    ).filter((f) => f.playlistId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _playlistUnavailableEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PlaylistsTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableFilterComposer({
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

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get youtubePlaylistId => $composableBuilder(
    column: $table.youtubePlaylistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> playlistImportJobsRefs(
    Expression<bool> Function($$PlaylistImportJobsTableFilterComposer f) f,
  ) {
    final $$PlaylistImportJobsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.playlistImportJobs,
      getReferencedColumn: (t) => t.playlistId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistImportJobsTableFilterComposer(
            $db: $db,
            $table: $db.playlistImportJobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> playlistUnavailableEntriesRefs(
    Expression<bool> Function($$PlaylistUnavailableEntriesTableFilterComposer f)
    f,
  ) {
    final $$PlaylistUnavailableEntriesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.playlistUnavailableEntries,
          getReferencedColumn: (t) => t.playlistId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PlaylistUnavailableEntriesTableFilterComposer(
                $db: $db,
                $table: $db.playlistUnavailableEntries,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PlaylistsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableOrderingComposer({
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

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get youtubePlaylistId => $composableBuilder(
    column: $table.youtubePlaylistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaylistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistsTable> {
  $$PlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get youtubePlaylistId => $composableBuilder(
    column: $table.youtubePlaylistId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  Expression<T> playlistImportJobsRefs<T extends Object>(
    Expression<T> Function($$PlaylistImportJobsTableAnnotationComposer a) f,
  ) {
    final $$PlaylistImportJobsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.playlistImportJobs,
          getReferencedColumn: (t) => t.playlistId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PlaylistImportJobsTableAnnotationComposer(
                $db: $db,
                $table: $db.playlistImportJobs,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> playlistUnavailableEntriesRefs<T extends Object>(
    Expression<T> Function(
      $$PlaylistUnavailableEntriesTableAnnotationComposer a,
    )
    f,
  ) {
    final $$PlaylistUnavailableEntriesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.playlistUnavailableEntries,
          getReferencedColumn: (t) => t.playlistId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PlaylistUnavailableEntriesTableAnnotationComposer(
                $db: $db,
                $table: $db.playlistUnavailableEntries,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PlaylistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistsTable,
          PlaylistRow,
          $$PlaylistsTableFilterComposer,
          $$PlaylistsTableOrderingComposer,
          $$PlaylistsTableAnnotationComposer,
          $$PlaylistsTableCreateCompanionBuilder,
          $$PlaylistsTableUpdateCompanionBuilder,
          (PlaylistRow, $$PlaylistsTableReferences),
          PlaylistRow,
          PrefetchHooks Function({
            bool playlistImportJobsRefs,
            bool playlistUnavailableEntriesRefs,
          })
        > {
  $$PlaylistsTableTableManager(_$AppDatabase db, $PlaylistsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> youtubePlaylistId = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion(
                id: id,
                name: name,
                description: description,
                artworkPath: artworkPath,
                youtubePlaylistId: youtubePlaylistId,
                trackCount: trackCount,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String?> description = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> youtubePlaylistId = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlaylistsCompanion.insert(
                id: id,
                name: name,
                description: description,
                artworkPath: artworkPath,
                youtubePlaylistId: youtubePlaylistId,
                trackCount: trackCount,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistsTable, PlaylistRow>(table),
                  $$PlaylistsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                playlistImportJobsRefs = false,
                playlistUnavailableEntriesRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (playlistImportJobsRefs) db.playlistImportJobs,
                    if (playlistUnavailableEntriesRefs)
                      db.playlistUnavailableEntries,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (playlistImportJobsRefs)
                        await $_getPrefetchedData<
                          PlaylistRow,
                          $PlaylistsTable,
                          ImportJobRow
                        >(
                          currentTable: table,
                          referencedTable: $$PlaylistsTableReferences
                              ._playlistImportJobsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PlaylistsTableReferences(
                                db,
                                table,
                                p0,
                              ).playlistImportJobsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.playlistId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (playlistUnavailableEntriesRefs)
                        await $_getPrefetchedData<
                          PlaylistRow,
                          $PlaylistsTable,
                          UnavailablePlaylistRow
                        >(
                          currentTable: table,
                          referencedTable: $$PlaylistsTableReferences
                              ._playlistUnavailableEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PlaylistsTableReferences(
                                db,
                                table,
                                p0,
                              ).playlistUnavailableEntriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.playlistId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistsTable,
      PlaylistRow,
      $$PlaylistsTableFilterComposer,
      $$PlaylistsTableOrderingComposer,
      $$PlaylistsTableAnnotationComposer,
      $$PlaylistsTableCreateCompanionBuilder,
      $$PlaylistsTableUpdateCompanionBuilder,
      (PlaylistRow, $$PlaylistsTableReferences),
      PlaylistRow,
      PrefetchHooks Function({
        bool playlistImportJobsRefs,
        bool playlistUnavailableEntriesRefs,
      })
    >;
typedef $$PlaylistTracksTableCreateCompanionBuilder =
    PlaylistTracksCompanion Function({
      required String id,
      required String playlistId,
      required String trackId,
      required int sortOrder,
      required DateTime addedAt,
      Value<int> rowid,
    });
typedef $$PlaylistTracksTableUpdateCompanionBuilder =
    PlaylistTracksCompanion Function({
      Value<String> id,
      Value<String> playlistId,
      Value<String> trackId,
      Value<int> sortOrder,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$PlaylistTracksTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistTracksTable> {
  $$PlaylistTracksTableFilterComposer({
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

  ColumnFilters<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaylistTracksTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistTracksTable> {
  $$PlaylistTracksTableOrderingComposer({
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

  ColumnOrderings<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaylistTracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistTracksTable> {
  $$PlaylistTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$PlaylistTracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistTracksTable,
          PlaylistTrack,
          $$PlaylistTracksTableFilterComposer,
          $$PlaylistTracksTableOrderingComposer,
          $$PlaylistTracksTableAnnotationComposer,
          $$PlaylistTracksTableCreateCompanionBuilder,
          $$PlaylistTracksTableUpdateCompanionBuilder,
          (
            PlaylistTrack,
            BaseReferences<_$AppDatabase, $PlaylistTracksTable, PlaylistTrack>,
          ),
          PlaylistTrack,
          PrefetchHooks Function()
        > {
  $$PlaylistTracksTableTableManager(
    _$AppDatabase db,
    $PlaylistTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> playlistId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistTracksCompanion(
                id: id,
                playlistId: playlistId,
                trackId: trackId,
                sortOrder: sortOrder,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String playlistId,
                required String trackId,
                required int sortOrder,
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlaylistTracksCompanion.insert(
                id: id,
                playlistId: playlistId,
                trackId: trackId,
                sortOrder: sortOrder,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistTracksTable, PlaylistTrack>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlaylistTracksTable,
                    PlaylistTrack
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaylistTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistTracksTable,
      PlaylistTrack,
      $$PlaylistTracksTableFilterComposer,
      $$PlaylistTracksTableOrderingComposer,
      $$PlaylistTracksTableAnnotationComposer,
      $$PlaylistTracksTableCreateCompanionBuilder,
      $$PlaylistTracksTableUpdateCompanionBuilder,
      (
        PlaylistTrack,
        BaseReferences<_$AppDatabase, $PlaylistTracksTable, PlaylistTrack>,
      ),
      PlaylistTrack,
      PrefetchHooks Function()
    >;
typedef $$FavoritesTableCreateCompanionBuilder = FavoritesCompanion Function({
  required String id,
  required String trackId,
  required DateTime addedAt,
  Value<int> rowid,
});
typedef $$FavoritesTableUpdateCompanionBuilder = FavoritesCompanion Function({
  Value<String> id,
  Value<String> trackId,
  Value<DateTime> addedAt,
  Value<int> rowid,
});

class $$FavoritesTableFilterComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$FavoritesTableOrderingComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$FavoritesTableAnnotationComposer
    extends Composer<_$AppDatabase, $FavoritesTable> {
  $$FavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$FavoritesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $FavoritesTable,
          Favorite,
          $$FavoritesTableFilterComposer,
          $$FavoritesTableOrderingComposer,
          $$FavoritesTableAnnotationComposer,
          $$FavoritesTableCreateCompanionBuilder,
          $$FavoritesTableUpdateCompanionBuilder,
          (Favorite, BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>),
          Favorite,
          PrefetchHooks Function()
        > {
  $$FavoritesTableTableManager(_$AppDatabase db, $FavoritesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => FavoritesCompanion(
                id: id,
                trackId: trackId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => FavoritesCompanion.insert(
                id: id,
                trackId: trackId,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$FavoritesTable, Favorite>(table),
                  BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>(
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

typedef $$FavoritesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $FavoritesTable,
      Favorite,
      $$FavoritesTableFilterComposer,
      $$FavoritesTableOrderingComposer,
      $$FavoritesTableAnnotationComposer,
      $$FavoritesTableCreateCompanionBuilder,
      $$FavoritesTableUpdateCompanionBuilder,
      (Favorite, BaseReferences<_$AppDatabase, $FavoritesTable, Favorite>),
      Favorite,
      PrefetchHooks Function()
    >;
typedef $$AlbumFavoritesTableCreateCompanionBuilder =
    AlbumFavoritesCompanion Function({
      required String source,
      required String albumId,
      required String browseId,
      required String title,
      Value<String?> artist,
      Value<int?> year,
      Value<String?> artworkPath,
      Value<String?> artworkUrl,
      required DateTime addedAt,
      Value<int> rowid,
    });
typedef $$AlbumFavoritesTableUpdateCompanionBuilder =
    AlbumFavoritesCompanion Function({
      Value<String> source,
      Value<String> albumId,
      Value<String> browseId,
      Value<String> title,
      Value<String?> artist,
      Value<int?> year,
      Value<String?> artworkPath,
      Value<String?> artworkUrl,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$AlbumFavoritesTableFilterComposer
    extends Composer<_$AppDatabase, $AlbumFavoritesTable> {
  $$AlbumFavoritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get browseId => $composableBuilder(
    column: $table.browseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlbumFavoritesTableOrderingComposer
    extends Composer<_$AppDatabase, $AlbumFavoritesTable> {
  $$AlbumFavoritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get browseId => $composableBuilder(
    column: $table.browseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlbumFavoritesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AlbumFavoritesTable> {
  $$AlbumFavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get browseId =>
      $composableBuilder(column: $table.browseId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$AlbumFavoritesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AlbumFavoritesTable,
          AlbumFavoriteRow,
          $$AlbumFavoritesTableFilterComposer,
          $$AlbumFavoritesTableOrderingComposer,
          $$AlbumFavoritesTableAnnotationComposer,
          $$AlbumFavoritesTableCreateCompanionBuilder,
          $$AlbumFavoritesTableUpdateCompanionBuilder,
          (
            AlbumFavoriteRow,
            BaseReferences<
              _$AppDatabase,
              $AlbumFavoritesTable,
              AlbumFavoriteRow
            >,
          ),
          AlbumFavoriteRow,
          PrefetchHooks Function()
        > {
  $$AlbumFavoritesTableTableManager(
    _$AppDatabase db,
    $AlbumFavoritesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlbumFavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlbumFavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlbumFavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> source = const Value.absent(),
                Value<String> albumId = const Value.absent(),
                Value<String> browseId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumFavoritesCompanion(
                source: source,
                albumId: albumId,
                browseId: browseId,
                title: title,
                artist: artist,
                year: year,
                artworkPath: artworkPath,
                artworkUrl: artworkUrl,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String source,
                required String albumId,
                required String browseId,
                required String title,
                Value<String?> artist = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => AlbumFavoritesCompanion.insert(
                source: source,
                albumId: albumId,
                browseId: browseId,
                title: title,
                artist: artist,
                year: year,
                artworkPath: artworkPath,
                artworkUrl: artworkUrl,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlbumFavoritesTable, AlbumFavoriteRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AlbumFavoritesTable,
                    AlbumFavoriteRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlbumFavoritesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AlbumFavoritesTable,
      AlbumFavoriteRow,
      $$AlbumFavoritesTableFilterComposer,
      $$AlbumFavoritesTableOrderingComposer,
      $$AlbumFavoritesTableAnnotationComposer,
      $$AlbumFavoritesTableCreateCompanionBuilder,
      $$AlbumFavoritesTableUpdateCompanionBuilder,
      (
        AlbumFavoriteRow,
        BaseReferences<_$AppDatabase, $AlbumFavoritesTable, AlbumFavoriteRow>,
      ),
      AlbumFavoriteRow,
      PrefetchHooks Function()
    >;
typedef $$YouTubeLibraryCollectionsTableCreateCompanionBuilder =
    YouTubeLibraryCollectionsCompanion Function({
      required String category,
      required String browseId,
      Value<String?> albumPlaylistId,
      required String title,
      Value<String?> subtitle,
      Value<String?> artworkUrl,
      required DateTime addedAt,
      Value<int> rowid,
    });
typedef $$YouTubeLibraryCollectionsTableUpdateCompanionBuilder =
    YouTubeLibraryCollectionsCompanion Function({
      Value<String> category,
      Value<String> browseId,
      Value<String?> albumPlaylistId,
      Value<String> title,
      Value<String?> subtitle,
      Value<String?> artworkUrl,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$YouTubeLibraryCollectionsTableFilterComposer
    extends Composer<_$AppDatabase, $YouTubeLibraryCollectionsTable> {
  $$YouTubeLibraryCollectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get browseId => $composableBuilder(
    column: $table.browseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumPlaylistId => $composableBuilder(
    column: $table.albumPlaylistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$YouTubeLibraryCollectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $YouTubeLibraryCollectionsTable> {
  $$YouTubeLibraryCollectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get category => $composableBuilder(
    column: $table.category,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get browseId => $composableBuilder(
    column: $table.browseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumPlaylistId => $composableBuilder(
    column: $table.albumPlaylistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$YouTubeLibraryCollectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $YouTubeLibraryCollectionsTable> {
  $$YouTubeLibraryCollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get category =>
      $composableBuilder(column: $table.category, builder: (column) => column);

  GeneratedColumn<String> get browseId =>
      $composableBuilder(column: $table.browseId, builder: (column) => column);

  GeneratedColumn<String> get albumPlaylistId => $composableBuilder(
    column: $table.albumPlaylistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get subtitle =>
      $composableBuilder(column: $table.subtitle, builder: (column) => column);

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$YouTubeLibraryCollectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $YouTubeLibraryCollectionsTable,
          YouTubeLibraryCollection,
          $$YouTubeLibraryCollectionsTableFilterComposer,
          $$YouTubeLibraryCollectionsTableOrderingComposer,
          $$YouTubeLibraryCollectionsTableAnnotationComposer,
          $$YouTubeLibraryCollectionsTableCreateCompanionBuilder,
          $$YouTubeLibraryCollectionsTableUpdateCompanionBuilder,
          (
            YouTubeLibraryCollection,
            BaseReferences<
              _$AppDatabase,
              $YouTubeLibraryCollectionsTable,
              YouTubeLibraryCollection
            >,
          ),
          YouTubeLibraryCollection,
          PrefetchHooks Function()
        > {
  $$YouTubeLibraryCollectionsTableTableManager(
    _$AppDatabase db,
    $YouTubeLibraryCollectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$YouTubeLibraryCollectionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$YouTubeLibraryCollectionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$YouTubeLibraryCollectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> category = const Value.absent(),
                Value<String> browseId = const Value.absent(),
                Value<String?> albumPlaylistId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> subtitle = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => YouTubeLibraryCollectionsCompanion(
                category: category,
                browseId: browseId,
                albumPlaylistId: albumPlaylistId,
                title: title,
                subtitle: subtitle,
                artworkUrl: artworkUrl,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String category,
                required String browseId,
                Value<String?> albumPlaylistId = const Value.absent(),
                required String title,
                Value<String?> subtitle = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => YouTubeLibraryCollectionsCompanion.insert(
                category: category,
                browseId: browseId,
                albumPlaylistId: albumPlaylistId,
                title: title,
                subtitle: subtitle,
                artworkUrl: artworkUrl,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $YouTubeLibraryCollectionsTable,
                    YouTubeLibraryCollection
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $YouTubeLibraryCollectionsTable,
                    YouTubeLibraryCollection
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$YouTubeLibraryCollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $YouTubeLibraryCollectionsTable,
      YouTubeLibraryCollection,
      $$YouTubeLibraryCollectionsTableFilterComposer,
      $$YouTubeLibraryCollectionsTableOrderingComposer,
      $$YouTubeLibraryCollectionsTableAnnotationComposer,
      $$YouTubeLibraryCollectionsTableCreateCompanionBuilder,
      $$YouTubeLibraryCollectionsTableUpdateCompanionBuilder,
      (
        YouTubeLibraryCollection,
        BaseReferences<
          _$AppDatabase,
          $YouTubeLibraryCollectionsTable,
          YouTubeLibraryCollection
        >,
      ),
      YouTubeLibraryCollection,
      PrefetchHooks Function()
    >;
typedef $$RecentlyPlayedTableCreateCompanionBuilder =
    RecentlyPlayedCompanion Function({
      required String id,
      required String trackId,
      required DateTime playedAt,
      Value<int> playbackDurationMs,
      Value<bool> completed,
      Value<int> rowid,
    });
typedef $$RecentlyPlayedTableUpdateCompanionBuilder =
    RecentlyPlayedCompanion Function({
      Value<String> id,
      Value<String> trackId,
      Value<DateTime> playedAt,
      Value<int> playbackDurationMs,
      Value<bool> completed,
      Value<int> rowid,
    });

class $$RecentlyPlayedTableFilterComposer
    extends Composer<_$AppDatabase, $RecentlyPlayedTable> {
  $$RecentlyPlayedTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get playedAt => $composableBuilder(
    column: $table.playedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playbackDurationMs => $composableBuilder(
    column: $table.playbackDurationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecentlyPlayedTableOrderingComposer
    extends Composer<_$AppDatabase, $RecentlyPlayedTable> {
  $$RecentlyPlayedTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get playedAt => $composableBuilder(
    column: $table.playedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playbackDurationMs => $composableBuilder(
    column: $table.playbackDurationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecentlyPlayedTableAnnotationComposer
    extends Composer<_$AppDatabase, $RecentlyPlayedTable> {
  $$RecentlyPlayedTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<DateTime> get playedAt =>
      $composableBuilder(column: $table.playedAt, builder: (column) => column);

  GeneratedColumn<int> get playbackDurationMs => $composableBuilder(
    column: $table.playbackDurationMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);
}

class $$RecentlyPlayedTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $RecentlyPlayedTable,
          RecentlyPlayedData,
          $$RecentlyPlayedTableFilterComposer,
          $$RecentlyPlayedTableOrderingComposer,
          $$RecentlyPlayedTableAnnotationComposer,
          $$RecentlyPlayedTableCreateCompanionBuilder,
          $$RecentlyPlayedTableUpdateCompanionBuilder,
          (
            RecentlyPlayedData,
            BaseReferences<
              _$AppDatabase,
              $RecentlyPlayedTable,
              RecentlyPlayedData
            >,
          ),
          RecentlyPlayedData,
          PrefetchHooks Function()
        > {
  $$RecentlyPlayedTableTableManager(
    _$AppDatabase db,
    $RecentlyPlayedTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecentlyPlayedTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecentlyPlayedTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecentlyPlayedTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<DateTime> playedAt = const Value.absent(),
                Value<int> playbackDurationMs = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecentlyPlayedCompanion(
                id: id,
                trackId: trackId,
                playedAt: playedAt,
                playbackDurationMs: playbackDurationMs,
                completed: completed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                required DateTime playedAt,
                Value<int> playbackDurationMs = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecentlyPlayedCompanion.insert(
                id: id,
                trackId: trackId,
                playedAt: playedAt,
                playbackDurationMs: playbackDurationMs,
                completed: completed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecentlyPlayedTable, RecentlyPlayedData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $RecentlyPlayedTable,
                    RecentlyPlayedData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecentlyPlayedTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $RecentlyPlayedTable,
      RecentlyPlayedData,
      $$RecentlyPlayedTableFilterComposer,
      $$RecentlyPlayedTableOrderingComposer,
      $$RecentlyPlayedTableAnnotationComposer,
      $$RecentlyPlayedTableCreateCompanionBuilder,
      $$RecentlyPlayedTableUpdateCompanionBuilder,
      (
        RecentlyPlayedData,
        BaseReferences<_$AppDatabase, $RecentlyPlayedTable, RecentlyPlayedData>,
      ),
      RecentlyPlayedData,
      PrefetchHooks Function()
    >;
typedef $$PlaybackQueueTableCreateCompanionBuilder =
    PlaybackQueueCompanion Function({
      required String id,
      required String trackId,
      required int sortOrder,
      required DateTime addedAt,
      Value<int> rowid,
    });
typedef $$PlaybackQueueTableUpdateCompanionBuilder =
    PlaybackQueueCompanion Function({
      Value<String> id,
      Value<String> trackId,
      Value<int> sortOrder,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$PlaybackQueueTableFilterComposer
    extends Composer<_$AppDatabase, $PlaybackQueueTable> {
  $$PlaybackQueueTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaybackQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaybackQueueTable> {
  $$PlaybackQueueTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaybackQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaybackQueueTable> {
  $$PlaybackQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$PlaybackQueueTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaybackQueueTable,
          PlaybackQueueData,
          $$PlaybackQueueTableFilterComposer,
          $$PlaybackQueueTableOrderingComposer,
          $$PlaybackQueueTableAnnotationComposer,
          $$PlaybackQueueTableCreateCompanionBuilder,
          $$PlaybackQueueTableUpdateCompanionBuilder,
          (
            PlaybackQueueData,
            BaseReferences<
              _$AppDatabase,
              $PlaybackQueueTable,
              PlaybackQueueData
            >,
          ),
          PlaybackQueueData,
          PrefetchHooks Function()
        > {
  $$PlaybackQueueTableTableManager(_$AppDatabase db, $PlaybackQueueTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaybackQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaybackQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaybackQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaybackQueueCompanion(
                id: id,
                trackId: trackId,
                sortOrder: sortOrder,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                required int sortOrder,
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlaybackQueueCompanion.insert(
                id: id,
                trackId: trackId,
                sortOrder: sortOrder,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaybackQueueTable, PlaybackQueueData>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlaybackQueueTable,
                    PlaybackQueueData
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaybackQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaybackQueueTable,
      PlaybackQueueData,
      $$PlaybackQueueTableFilterComposer,
      $$PlaybackQueueTableOrderingComposer,
      $$PlaybackQueueTableAnnotationComposer,
      $$PlaybackQueueTableCreateCompanionBuilder,
      $$PlaybackQueueTableUpdateCompanionBuilder,
      (
        PlaybackQueueData,
        BaseReferences<_$AppDatabase, $PlaybackQueueTable, PlaybackQueueData>,
      ),
      PlaybackQueueData,
      PrefetchHooks Function()
    >;
typedef $$CacheEntriesTableCreateCompanionBuilder =
    CacheEntriesCompanion Function({
      required String id,
      required String trackId,
      required String driveFileId,
      required String localPath,
      required int fileSize,
      required String state,
      Value<bool> isPinnedOffline,
      Value<DateTime?> downloadedAt,
      required DateTime lastAccessedAt,
      Value<String?> checksum,
      Value<String?> driveVersion,
      Value<int> rowid,
    });
typedef $$CacheEntriesTableUpdateCompanionBuilder =
    CacheEntriesCompanion Function({
      Value<String> id,
      Value<String> trackId,
      Value<String> driveFileId,
      Value<String> localPath,
      Value<int> fileSize,
      Value<String> state,
      Value<bool> isPinnedOffline,
      Value<DateTime?> downloadedAt,
      Value<DateTime> lastAccessedAt,
      Value<String?> checksum,
      Value<String?> driveVersion,
      Value<int> rowid,
    });

class $$CacheEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $CacheEntriesTable> {
  $$CacheEntriesTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPinnedOffline => $composableBuilder(
    column: $table.isPinnedOffline,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastAccessedAt => $composableBuilder(
    column: $table.lastAccessedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveVersion => $composableBuilder(
    column: $table.driveVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CacheEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $CacheEntriesTable> {
  $$CacheEntriesTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get state => $composableBuilder(
    column: $table.state,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPinnedOffline => $composableBuilder(
    column: $table.isPinnedOffline,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastAccessedAt => $composableBuilder(
    column: $table.lastAccessedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get checksum => $composableBuilder(
    column: $table.checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveVersion => $composableBuilder(
    column: $table.driveVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CacheEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CacheEntriesTable> {
  $$CacheEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<int> get fileSize =>
      $composableBuilder(column: $table.fileSize, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<bool> get isPinnedOffline => $composableBuilder(
    column: $table.isPinnedOffline,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastAccessedAt => $composableBuilder(
    column: $table.lastAccessedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get checksum =>
      $composableBuilder(column: $table.checksum, builder: (column) => column);

  GeneratedColumn<String> get driveVersion => $composableBuilder(
    column: $table.driveVersion,
    builder: (column) => column,
  );
}

class $$CacheEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CacheEntriesTable,
          CacheEntry,
          $$CacheEntriesTableFilterComposer,
          $$CacheEntriesTableOrderingComposer,
          $$CacheEntriesTableAnnotationComposer,
          $$CacheEntriesTableCreateCompanionBuilder,
          $$CacheEntriesTableUpdateCompanionBuilder,
          (
            CacheEntry,
            BaseReferences<_$AppDatabase, $CacheEntriesTable, CacheEntry>,
          ),
          CacheEntry,
          PrefetchHooks Function()
        > {
  $$CacheEntriesTableTableManager(_$AppDatabase db, $CacheEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CacheEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CacheEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CacheEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> driveFileId = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<int> fileSize = const Value.absent(),
                Value<String> state = const Value.absent(),
                Value<bool> isPinnedOffline = const Value.absent(),
                Value<DateTime?> downloadedAt = const Value.absent(),
                Value<DateTime> lastAccessedAt = const Value.absent(),
                Value<String?> checksum = const Value.absent(),
                Value<String?> driveVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CacheEntriesCompanion(
                id: id,
                trackId: trackId,
                driveFileId: driveFileId,
                localPath: localPath,
                fileSize: fileSize,
                state: state,
                isPinnedOffline: isPinnedOffline,
                downloadedAt: downloadedAt,
                lastAccessedAt: lastAccessedAt,
                checksum: checksum,
                driveVersion: driveVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                required String driveFileId,
                required String localPath,
                required int fileSize,
                required String state,
                Value<bool> isPinnedOffline = const Value.absent(),
                Value<DateTime?> downloadedAt = const Value.absent(),
                required DateTime lastAccessedAt,
                Value<String?> checksum = const Value.absent(),
                Value<String?> driveVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CacheEntriesCompanion.insert(
                id: id,
                trackId: trackId,
                driveFileId: driveFileId,
                localPath: localPath,
                fileSize: fileSize,
                state: state,
                isPinnedOffline: isPinnedOffline,
                downloadedAt: downloadedAt,
                lastAccessedAt: lastAccessedAt,
                checksum: checksum,
                driveVersion: driveVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CacheEntriesTable, CacheEntry>(table),
                  BaseReferences<_$AppDatabase, $CacheEntriesTable, CacheEntry>(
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

typedef $$CacheEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CacheEntriesTable,
      CacheEntry,
      $$CacheEntriesTableFilterComposer,
      $$CacheEntriesTableOrderingComposer,
      $$CacheEntriesTableAnnotationComposer,
      $$CacheEntriesTableCreateCompanionBuilder,
      $$CacheEntriesTableUpdateCompanionBuilder,
      (
        CacheEntry,
        BaseReferences<_$AppDatabase, $CacheEntriesTable, CacheEntry>,
      ),
      CacheEntry,
      PrefetchHooks Function()
    >;
typedef $$DownloadedCollectionsTableCreateCompanionBuilder =
    DownloadedCollectionsCompanion Function({
      required String id,
      required String title,
      required bool isAlbum,
      Value<String?> albumSource,
      Value<String?> albumId,
      Value<String?> albumBrowseId,
      Value<String?> artist,
      Value<int?> year,
      Value<String?> artworkPath,
      Value<String?> artworkUrl,
      required String trackIdsJson,
      Value<int> rowid,
    });
typedef $$DownloadedCollectionsTableUpdateCompanionBuilder =
    DownloadedCollectionsCompanion Function({
      Value<String> id,
      Value<String> title,
      Value<bool> isAlbum,
      Value<String?> albumSource,
      Value<String?> albumId,
      Value<String?> albumBrowseId,
      Value<String?> artist,
      Value<int?> year,
      Value<String?> artworkPath,
      Value<String?> artworkUrl,
      Value<String> trackIdsJson,
      Value<int> rowid,
    });

class $$DownloadedCollectionsTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadedCollectionsTable> {
  $$DownloadedCollectionsTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAlbum => $composableBuilder(
    column: $table.isAlbum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumSource => $composableBuilder(
    column: $table.albumSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumBrowseId => $composableBuilder(
    column: $table.albumBrowseId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackIdsJson => $composableBuilder(
    column: $table.trackIdsJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadedCollectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadedCollectionsTable> {
  $$DownloadedCollectionsTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAlbum => $composableBuilder(
    column: $table.isAlbum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumSource => $composableBuilder(
    column: $table.albumSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumBrowseId => $composableBuilder(
    column: $table.albumBrowseId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackIdsJson => $composableBuilder(
    column: $table.trackIdsJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadedCollectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadedCollectionsTable> {
  $$DownloadedCollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<bool> get isAlbum =>
      $composableBuilder(column: $table.isAlbum, builder: (column) => column);

  GeneratedColumn<String> get albumSource => $composableBuilder(
    column: $table.albumSource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get albumBrowseId => $composableBuilder(
    column: $table.albumBrowseId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get artworkPath => $composableBuilder(
    column: $table.artworkPath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artworkUrl => $composableBuilder(
    column: $table.artworkUrl,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trackIdsJson => $composableBuilder(
    column: $table.trackIdsJson,
    builder: (column) => column,
  );
}

class $$DownloadedCollectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadedCollectionsTable,
          DownloadedCollectionRow,
          $$DownloadedCollectionsTableFilterComposer,
          $$DownloadedCollectionsTableOrderingComposer,
          $$DownloadedCollectionsTableAnnotationComposer,
          $$DownloadedCollectionsTableCreateCompanionBuilder,
          $$DownloadedCollectionsTableUpdateCompanionBuilder,
          (
            DownloadedCollectionRow,
            BaseReferences<
              _$AppDatabase,
              $DownloadedCollectionsTable,
              DownloadedCollectionRow
            >,
          ),
          DownloadedCollectionRow,
          PrefetchHooks Function()
        > {
  $$DownloadedCollectionsTableTableManager(
    _$AppDatabase db,
    $DownloadedCollectionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadedCollectionsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$DownloadedCollectionsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DownloadedCollectionsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<bool> isAlbum = const Value.absent(),
                Value<String?> albumSource = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> albumBrowseId = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                Value<String> trackIdsJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadedCollectionsCompanion(
                id: id,
                title: title,
                isAlbum: isAlbum,
                albumSource: albumSource,
                albumId: albumId,
                albumBrowseId: albumBrowseId,
                artist: artist,
                year: year,
                artworkPath: artworkPath,
                artworkUrl: artworkUrl,
                trackIdsJson: trackIdsJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String title,
                required bool isAlbum,
                Value<String?> albumSource = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> albumBrowseId = const Value.absent(),
                Value<String?> artist = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> artworkPath = const Value.absent(),
                Value<String?> artworkUrl = const Value.absent(),
                required String trackIdsJson,
                Value<int> rowid = const Value.absent(),
              }) => DownloadedCollectionsCompanion.insert(
                id: id,
                title: title,
                isAlbum: isAlbum,
                albumSource: albumSource,
                albumId: albumId,
                albumBrowseId: albumBrowseId,
                artist: artist,
                year: year,
                artworkPath: artworkPath,
                artworkUrl: artworkUrl,
                trackIdsJson: trackIdsJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $DownloadedCollectionsTable,
                    DownloadedCollectionRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DownloadedCollectionsTable,
                    DownloadedCollectionRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadedCollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadedCollectionsTable,
      DownloadedCollectionRow,
      $$DownloadedCollectionsTableFilterComposer,
      $$DownloadedCollectionsTableOrderingComposer,
      $$DownloadedCollectionsTableAnnotationComposer,
      $$DownloadedCollectionsTableCreateCompanionBuilder,
      $$DownloadedCollectionsTableUpdateCompanionBuilder,
      (
        DownloadedCollectionRow,
        BaseReferences<
          _$AppDatabase,
          $DownloadedCollectionsTable,
          DownloadedCollectionRow
        >,
      ),
      DownloadedCollectionRow,
      PrefetchHooks Function()
    >;
typedef $$SyncRunsTableCreateCompanionBuilder = SyncRunsCompanion Function({
  required String id,
  required String sourceId,
  Value<String?> rootFolderId,
  Value<String?> rootFolderName,
  required DateTime startedAt,
  Value<DateTime?> updatedAt,
  Value<DateTime?> lastCheckpointAt,
  Value<DateTime?> completedAt,
  required String status,
  Value<String?> phase,
  Value<String?> currentFile,
  Value<String?> errorMessage,
  Value<double> progressPercent,
  Value<int> filesDiscovered,
  Value<int> filesProcessed,
  Value<int> filesAdded,
  Value<int> filesUpdated,
  Value<int> filesRemoved,
  Value<int> errorsCount,
  Value<bool> forceSync,
  Value<bool> discoveryCompleted,
  Value<String?> pendingFoldersJson,
  Value<String?> visitedFoldersJson,
  Value<int> rowid,
});
typedef $$SyncRunsTableUpdateCompanionBuilder = SyncRunsCompanion Function({
  Value<String> id,
  Value<String> sourceId,
  Value<String?> rootFolderId,
  Value<String?> rootFolderName,
  Value<DateTime> startedAt,
  Value<DateTime?> updatedAt,
  Value<DateTime?> lastCheckpointAt,
  Value<DateTime?> completedAt,
  Value<String> status,
  Value<String?> phase,
  Value<String?> currentFile,
  Value<String?> errorMessage,
  Value<double> progressPercent,
  Value<int> filesDiscovered,
  Value<int> filesProcessed,
  Value<int> filesAdded,
  Value<int> filesUpdated,
  Value<int> filesRemoved,
  Value<int> errorsCount,
  Value<bool> forceSync,
  Value<bool> discoveryCompleted,
  Value<String?> pendingFoldersJson,
  Value<String?> visitedFoldersJson,
  Value<int> rowid,
});

class $$SyncRunsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncRunsTable> {
  $$SyncRunsTableFilterComposer({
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

  ColumnFilters<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rootFolderId => $composableBuilder(
    column: $table.rootFolderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rootFolderName => $composableBuilder(
    column: $table.rootFolderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastCheckpointAt => $composableBuilder(
    column: $table.lastCheckpointAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get phase => $composableBuilder(
    column: $table.phase,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get currentFile => $composableBuilder(
    column: $table.currentFile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get progressPercent => $composableBuilder(
    column: $table.progressPercent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get filesDiscovered => $composableBuilder(
    column: $table.filesDiscovered,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get filesProcessed => $composableBuilder(
    column: $table.filesProcessed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get filesAdded => $composableBuilder(
    column: $table.filesAdded,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get filesUpdated => $composableBuilder(
    column: $table.filesUpdated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get filesRemoved => $composableBuilder(
    column: $table.filesRemoved,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get errorsCount => $composableBuilder(
    column: $table.errorsCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get forceSync => $composableBuilder(
    column: $table.forceSync,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get discoveryCompleted => $composableBuilder(
    column: $table.discoveryCompleted,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pendingFoldersJson => $composableBuilder(
    column: $table.pendingFoldersJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get visitedFoldersJson => $composableBuilder(
    column: $table.visitedFoldersJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncRunsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncRunsTable> {
  $$SyncRunsTableOrderingComposer({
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

  ColumnOrderings<String> get sourceId => $composableBuilder(
    column: $table.sourceId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rootFolderId => $composableBuilder(
    column: $table.rootFolderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rootFolderName => $composableBuilder(
    column: $table.rootFolderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastCheckpointAt => $composableBuilder(
    column: $table.lastCheckpointAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get phase => $composableBuilder(
    column: $table.phase,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get currentFile => $composableBuilder(
    column: $table.currentFile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get progressPercent => $composableBuilder(
    column: $table.progressPercent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get filesDiscovered => $composableBuilder(
    column: $table.filesDiscovered,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get filesProcessed => $composableBuilder(
    column: $table.filesProcessed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get filesAdded => $composableBuilder(
    column: $table.filesAdded,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get filesUpdated => $composableBuilder(
    column: $table.filesUpdated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get filesRemoved => $composableBuilder(
    column: $table.filesRemoved,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get errorsCount => $composableBuilder(
    column: $table.errorsCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get forceSync => $composableBuilder(
    column: $table.forceSync,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get discoveryCompleted => $composableBuilder(
    column: $table.discoveryCompleted,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pendingFoldersJson => $composableBuilder(
    column: $table.pendingFoldersJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get visitedFoldersJson => $composableBuilder(
    column: $table.visitedFoldersJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncRunsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncRunsTable> {
  $$SyncRunsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get rootFolderId => $composableBuilder(
    column: $table.rootFolderId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rootFolderName => $composableBuilder(
    column: $table.rootFolderName,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastCheckpointAt => $composableBuilder(
    column: $table.lastCheckpointAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get phase =>
      $composableBuilder(column: $table.phase, builder: (column) => column);

  GeneratedColumn<String> get currentFile => $composableBuilder(
    column: $table.currentFile,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<double> get progressPercent => $composableBuilder(
    column: $table.progressPercent,
    builder: (column) => column,
  );

  GeneratedColumn<int> get filesDiscovered => $composableBuilder(
    column: $table.filesDiscovered,
    builder: (column) => column,
  );

  GeneratedColumn<int> get filesProcessed => $composableBuilder(
    column: $table.filesProcessed,
    builder: (column) => column,
  );

  GeneratedColumn<int> get filesAdded => $composableBuilder(
    column: $table.filesAdded,
    builder: (column) => column,
  );

  GeneratedColumn<int> get filesUpdated => $composableBuilder(
    column: $table.filesUpdated,
    builder: (column) => column,
  );

  GeneratedColumn<int> get filesRemoved => $composableBuilder(
    column: $table.filesRemoved,
    builder: (column) => column,
  );

  GeneratedColumn<int> get errorsCount => $composableBuilder(
    column: $table.errorsCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get forceSync =>
      $composableBuilder(column: $table.forceSync, builder: (column) => column);

  GeneratedColumn<bool> get discoveryCompleted => $composableBuilder(
    column: $table.discoveryCompleted,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pendingFoldersJson => $composableBuilder(
    column: $table.pendingFoldersJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get visitedFoldersJson => $composableBuilder(
    column: $table.visitedFoldersJson,
    builder: (column) => column,
  );
}

class $$SyncRunsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncRunsTable,
          SyncRunRow,
          $$SyncRunsTableFilterComposer,
          $$SyncRunsTableOrderingComposer,
          $$SyncRunsTableAnnotationComposer,
          $$SyncRunsTableCreateCompanionBuilder,
          $$SyncRunsTableUpdateCompanionBuilder,
          (
            SyncRunRow,
            BaseReferences<_$AppDatabase, $SyncRunsTable, SyncRunRow>,
          ),
          SyncRunRow,
          PrefetchHooks Function()
        > {
  $$SyncRunsTableTableManager(_$AppDatabase db, $SyncRunsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncRunsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncRunsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncRunsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceId = const Value.absent(),
                Value<String?> rootFolderId = const Value.absent(),
                Value<String?> rootFolderName = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<DateTime?> lastCheckpointAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> phase = const Value.absent(),
                Value<String?> currentFile = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<double> progressPercent = const Value.absent(),
                Value<int> filesDiscovered = const Value.absent(),
                Value<int> filesProcessed = const Value.absent(),
                Value<int> filesAdded = const Value.absent(),
                Value<int> filesUpdated = const Value.absent(),
                Value<int> filesRemoved = const Value.absent(),
                Value<int> errorsCount = const Value.absent(),
                Value<bool> forceSync = const Value.absent(),
                Value<bool> discoveryCompleted = const Value.absent(),
                Value<String?> pendingFoldersJson = const Value.absent(),
                Value<String?> visitedFoldersJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncRunsCompanion(
                id: id,
                sourceId: sourceId,
                rootFolderId: rootFolderId,
                rootFolderName: rootFolderName,
                startedAt: startedAt,
                updatedAt: updatedAt,
                lastCheckpointAt: lastCheckpointAt,
                completedAt: completedAt,
                status: status,
                phase: phase,
                currentFile: currentFile,
                errorMessage: errorMessage,
                progressPercent: progressPercent,
                filesDiscovered: filesDiscovered,
                filesProcessed: filesProcessed,
                filesAdded: filesAdded,
                filesUpdated: filesUpdated,
                filesRemoved: filesRemoved,
                errorsCount: errorsCount,
                forceSync: forceSync,
                discoveryCompleted: discoveryCompleted,
                pendingFoldersJson: pendingFoldersJson,
                visitedFoldersJson: visitedFoldersJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceId,
                Value<String?> rootFolderId = const Value.absent(),
                Value<String?> rootFolderName = const Value.absent(),
                required DateTime startedAt,
                Value<DateTime?> updatedAt = const Value.absent(),
                Value<DateTime?> lastCheckpointAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                required String status,
                Value<String?> phase = const Value.absent(),
                Value<String?> currentFile = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<double> progressPercent = const Value.absent(),
                Value<int> filesDiscovered = const Value.absent(),
                Value<int> filesProcessed = const Value.absent(),
                Value<int> filesAdded = const Value.absent(),
                Value<int> filesUpdated = const Value.absent(),
                Value<int> filesRemoved = const Value.absent(),
                Value<int> errorsCount = const Value.absent(),
                Value<bool> forceSync = const Value.absent(),
                Value<bool> discoveryCompleted = const Value.absent(),
                Value<String?> pendingFoldersJson = const Value.absent(),
                Value<String?> visitedFoldersJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncRunsCompanion.insert(
                id: id,
                sourceId: sourceId,
                rootFolderId: rootFolderId,
                rootFolderName: rootFolderName,
                startedAt: startedAt,
                updatedAt: updatedAt,
                lastCheckpointAt: lastCheckpointAt,
                completedAt: completedAt,
                status: status,
                phase: phase,
                currentFile: currentFile,
                errorMessage: errorMessage,
                progressPercent: progressPercent,
                filesDiscovered: filesDiscovered,
                filesProcessed: filesProcessed,
                filesAdded: filesAdded,
                filesUpdated: filesUpdated,
                filesRemoved: filesRemoved,
                errorsCount: errorsCount,
                forceSync: forceSync,
                discoveryCompleted: discoveryCompleted,
                pendingFoldersJson: pendingFoldersJson,
                visitedFoldersJson: visitedFoldersJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncRunsTable, SyncRunRow>(table),
                  BaseReferences<_$AppDatabase, $SyncRunsTable, SyncRunRow>(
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

typedef $$SyncRunsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncRunsTable,
      SyncRunRow,
      $$SyncRunsTableFilterComposer,
      $$SyncRunsTableOrderingComposer,
      $$SyncRunsTableAnnotationComposer,
      $$SyncRunsTableCreateCompanionBuilder,
      $$SyncRunsTableUpdateCompanionBuilder,
      (SyncRunRow, BaseReferences<_$AppDatabase, $SyncRunsTable, SyncRunRow>),
      SyncRunRow,
      PrefetchHooks Function()
    >;
typedef $$DiscoveredFilesTableCreateCompanionBuilder =
    DiscoveredFilesCompanion Function({
      required String id,
      required String syncRunId,
      required String driveFileId,
      required String name,
      required String mimeType,
      Value<int> size,
      required DateTime modifiedTime,
      Value<String?> md5Checksum,
      Value<String?> parentFolderId,
      Value<bool> isLrc,
      Value<bool> isProcessed,
      Value<String?> processStatus,
      Value<DateTime?> processedAt,
      Value<int> rowid,
    });
typedef $$DiscoveredFilesTableUpdateCompanionBuilder =
    DiscoveredFilesCompanion Function({
      Value<String> id,
      Value<String> syncRunId,
      Value<String> driveFileId,
      Value<String> name,
      Value<String> mimeType,
      Value<int> size,
      Value<DateTime> modifiedTime,
      Value<String?> md5Checksum,
      Value<String?> parentFolderId,
      Value<bool> isLrc,
      Value<bool> isProcessed,
      Value<String?> processStatus,
      Value<DateTime?> processedAt,
      Value<int> rowid,
    });

class $$DiscoveredFilesTableFilterComposer
    extends Composer<_$AppDatabase, $DiscoveredFilesTable> {
  $$DiscoveredFilesTableFilterComposer({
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

  ColumnFilters<String> get syncRunId => $composableBuilder(
    column: $table.syncRunId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get modifiedTime => $composableBuilder(
    column: $table.modifiedTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get md5Checksum => $composableBuilder(
    column: $table.md5Checksum,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get parentFolderId => $composableBuilder(
    column: $table.parentFolderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isLrc => $composableBuilder(
    column: $table.isLrc,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isProcessed => $composableBuilder(
    column: $table.isProcessed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get processStatus => $composableBuilder(
    column: $table.processStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get processedAt => $composableBuilder(
    column: $table.processedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DiscoveredFilesTableOrderingComposer
    extends Composer<_$AppDatabase, $DiscoveredFilesTable> {
  $$DiscoveredFilesTableOrderingComposer({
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

  ColumnOrderings<String> get syncRunId => $composableBuilder(
    column: $table.syncRunId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get modifiedTime => $composableBuilder(
    column: $table.modifiedTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get md5Checksum => $composableBuilder(
    column: $table.md5Checksum,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get parentFolderId => $composableBuilder(
    column: $table.parentFolderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isLrc => $composableBuilder(
    column: $table.isLrc,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isProcessed => $composableBuilder(
    column: $table.isProcessed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get processStatus => $composableBuilder(
    column: $table.processStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get processedAt => $composableBuilder(
    column: $table.processedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DiscoveredFilesTableAnnotationComposer
    extends Composer<_$AppDatabase, $DiscoveredFilesTable> {
  $$DiscoveredFilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncRunId =>
      $composableBuilder(column: $table.syncRunId, builder: (column) => column);

  GeneratedColumn<String> get driveFileId => $composableBuilder(
    column: $table.driveFileId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<DateTime> get modifiedTime => $composableBuilder(
    column: $table.modifiedTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get md5Checksum => $composableBuilder(
    column: $table.md5Checksum,
    builder: (column) => column,
  );

  GeneratedColumn<String> get parentFolderId => $composableBuilder(
    column: $table.parentFolderId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isLrc =>
      $composableBuilder(column: $table.isLrc, builder: (column) => column);

  GeneratedColumn<bool> get isProcessed => $composableBuilder(
    column: $table.isProcessed,
    builder: (column) => column,
  );

  GeneratedColumn<String> get processStatus => $composableBuilder(
    column: $table.processStatus,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get processedAt => $composableBuilder(
    column: $table.processedAt,
    builder: (column) => column,
  );
}

class $$DiscoveredFilesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DiscoveredFilesTable,
          DiscoveredFileRow,
          $$DiscoveredFilesTableFilterComposer,
          $$DiscoveredFilesTableOrderingComposer,
          $$DiscoveredFilesTableAnnotationComposer,
          $$DiscoveredFilesTableCreateCompanionBuilder,
          $$DiscoveredFilesTableUpdateCompanionBuilder,
          (
            DiscoveredFileRow,
            BaseReferences<
              _$AppDatabase,
              $DiscoveredFilesTable,
              DiscoveredFileRow
            >,
          ),
          DiscoveredFileRow,
          PrefetchHooks Function()
        > {
  $$DiscoveredFilesTableTableManager(
    _$AppDatabase db,
    $DiscoveredFilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DiscoveredFilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DiscoveredFilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DiscoveredFilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> syncRunId = const Value.absent(),
                Value<String> driveFileId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> mimeType = const Value.absent(),
                Value<int> size = const Value.absent(),
                Value<DateTime> modifiedTime = const Value.absent(),
                Value<String?> md5Checksum = const Value.absent(),
                Value<String?> parentFolderId = const Value.absent(),
                Value<bool> isLrc = const Value.absent(),
                Value<bool> isProcessed = const Value.absent(),
                Value<String?> processStatus = const Value.absent(),
                Value<DateTime?> processedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DiscoveredFilesCompanion(
                id: id,
                syncRunId: syncRunId,
                driveFileId: driveFileId,
                name: name,
                mimeType: mimeType,
                size: size,
                modifiedTime: modifiedTime,
                md5Checksum: md5Checksum,
                parentFolderId: parentFolderId,
                isLrc: isLrc,
                isProcessed: isProcessed,
                processStatus: processStatus,
                processedAt: processedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String syncRunId,
                required String driveFileId,
                required String name,
                required String mimeType,
                Value<int> size = const Value.absent(),
                required DateTime modifiedTime,
                Value<String?> md5Checksum = const Value.absent(),
                Value<String?> parentFolderId = const Value.absent(),
                Value<bool> isLrc = const Value.absent(),
                Value<bool> isProcessed = const Value.absent(),
                Value<String?> processStatus = const Value.absent(),
                Value<DateTime?> processedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DiscoveredFilesCompanion.insert(
                id: id,
                syncRunId: syncRunId,
                driveFileId: driveFileId,
                name: name,
                mimeType: mimeType,
                size: size,
                modifiedTime: modifiedTime,
                md5Checksum: md5Checksum,
                parentFolderId: parentFolderId,
                isLrc: isLrc,
                isProcessed: isProcessed,
                processStatus: processStatus,
                processedAt: processedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DiscoveredFilesTable, DiscoveredFileRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DiscoveredFilesTable,
                    DiscoveredFileRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DiscoveredFilesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DiscoveredFilesTable,
      DiscoveredFileRow,
      $$DiscoveredFilesTableFilterComposer,
      $$DiscoveredFilesTableOrderingComposer,
      $$DiscoveredFilesTableAnnotationComposer,
      $$DiscoveredFilesTableCreateCompanionBuilder,
      $$DiscoveredFilesTableUpdateCompanionBuilder,
      (
        DiscoveredFileRow,
        BaseReferences<_$AppDatabase, $DiscoveredFilesTable, DiscoveredFileRow>,
      ),
      DiscoveredFileRow,
      PrefetchHooks Function()
    >;
typedef $$SyncErrorsTableCreateCompanionBuilder = SyncErrorsCompanion Function({
  required String id,
  required String syncRunId,
  Value<String?> fileId,
  Value<String?> fileName,
  required String errorMessage,
  required String errorType,
  required DateTime occurredAt,
  Value<int> rowid,
});
typedef $$SyncErrorsTableUpdateCompanionBuilder = SyncErrorsCompanion Function({
  Value<String> id,
  Value<String> syncRunId,
  Value<String?> fileId,
  Value<String?> fileName,
  Value<String> errorMessage,
  Value<String> errorType,
  Value<DateTime> occurredAt,
  Value<int> rowid,
});

class $$SyncErrorsTableFilterComposer
    extends Composer<_$AppDatabase, $SyncErrorsTable> {
  $$SyncErrorsTableFilterComposer({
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

  ColumnFilters<String> get syncRunId => $composableBuilder(
    column: $table.syncRunId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileId => $composableBuilder(
    column: $table.fileId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorType => $composableBuilder(
    column: $table.errorType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SyncErrorsTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncErrorsTable> {
  $$SyncErrorsTableOrderingComposer({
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

  ColumnOrderings<String> get syncRunId => $composableBuilder(
    column: $table.syncRunId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileId => $composableBuilder(
    column: $table.fileId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorType => $composableBuilder(
    column: $table.errorType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SyncErrorsTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncErrorsTable> {
  $$SyncErrorsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get syncRunId =>
      $composableBuilder(column: $table.syncRunId, builder: (column) => column);

  GeneratedColumn<String> get fileId =>
      $composableBuilder(column: $table.fileId, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorType =>
      $composableBuilder(column: $table.errorType, builder: (column) => column);

  GeneratedColumn<DateTime> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );
}

class $$SyncErrorsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SyncErrorsTable,
          SyncError,
          $$SyncErrorsTableFilterComposer,
          $$SyncErrorsTableOrderingComposer,
          $$SyncErrorsTableAnnotationComposer,
          $$SyncErrorsTableCreateCompanionBuilder,
          $$SyncErrorsTableUpdateCompanionBuilder,
          (
            SyncError,
            BaseReferences<_$AppDatabase, $SyncErrorsTable, SyncError>,
          ),
          SyncError,
          PrefetchHooks Function()
        > {
  $$SyncErrorsTableTableManager(_$AppDatabase db, $SyncErrorsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncErrorsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncErrorsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncErrorsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> syncRunId = const Value.absent(),
                Value<String?> fileId = const Value.absent(),
                Value<String?> fileName = const Value.absent(),
                Value<String> errorMessage = const Value.absent(),
                Value<String> errorType = const Value.absent(),
                Value<DateTime> occurredAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SyncErrorsCompanion(
                id: id,
                syncRunId: syncRunId,
                fileId: fileId,
                fileName: fileName,
                errorMessage: errorMessage,
                errorType: errorType,
                occurredAt: occurredAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String syncRunId,
                Value<String?> fileId = const Value.absent(),
                Value<String?> fileName = const Value.absent(),
                required String errorMessage,
                required String errorType,
                required DateTime occurredAt,
                Value<int> rowid = const Value.absent(),
              }) => SyncErrorsCompanion.insert(
                id: id,
                syncRunId: syncRunId,
                fileId: fileId,
                fileName: fileName,
                errorMessage: errorMessage,
                errorType: errorType,
                occurredAt: occurredAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$SyncErrorsTable, SyncError>(table),
                  BaseReferences<_$AppDatabase, $SyncErrorsTable, SyncError>(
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

typedef $$SyncErrorsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SyncErrorsTable,
      SyncError,
      $$SyncErrorsTableFilterComposer,
      $$SyncErrorsTableOrderingComposer,
      $$SyncErrorsTableAnnotationComposer,
      $$SyncErrorsTableCreateCompanionBuilder,
      $$SyncErrorsTableUpdateCompanionBuilder,
      (SyncError, BaseReferences<_$AppDatabase, $SyncErrorsTable, SyncError>),
      SyncError,
      PrefetchHooks Function()
    >;
typedef $$ArtworksTableCreateCompanionBuilder = ArtworksCompanion Function({
  required String id,
  required String artworkKey,
  required String localPath,
  Value<String?> mimeType,
  Value<int?> width,
  Value<int?> height,
  Value<String?> dominantColorHex,
  required DateTime createdAt,
  Value<int> rowid,
});
typedef $$ArtworksTableUpdateCompanionBuilder = ArtworksCompanion Function({
  Value<String> id,
  Value<String> artworkKey,
  Value<String> localPath,
  Value<String?> mimeType,
  Value<int?> width,
  Value<int?> height,
  Value<String?> dominantColorHex,
  Value<DateTime> createdAt,
  Value<int> rowid,
});

class $$ArtworksTableFilterComposer
    extends Composer<_$AppDatabase, $ArtworksTable> {
  $$ArtworksTableFilterComposer({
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

  ColumnFilters<String> get artworkKey => $composableBuilder(
    column: $table.artworkKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get dominantColorHex => $composableBuilder(
    column: $table.dominantColorHex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ArtworksTableOrderingComposer
    extends Composer<_$AppDatabase, $ArtworksTable> {
  $$ArtworksTableOrderingComposer({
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

  ColumnOrderings<String> get artworkKey => $composableBuilder(
    column: $table.artworkKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mimeType => $composableBuilder(
    column: $table.mimeType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dominantColorHex => $composableBuilder(
    column: $table.dominantColorHex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ArtworksTableAnnotationComposer
    extends Composer<_$AppDatabase, $ArtworksTable> {
  $$ArtworksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get artworkKey => $composableBuilder(
    column: $table.artworkKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get mimeType =>
      $composableBuilder(column: $table.mimeType, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<String> get dominantColorHex => $composableBuilder(
    column: $table.dominantColorHex,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$ArtworksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ArtworksTable,
          Artwork,
          $$ArtworksTableFilterComposer,
          $$ArtworksTableOrderingComposer,
          $$ArtworksTableAnnotationComposer,
          $$ArtworksTableCreateCompanionBuilder,
          $$ArtworksTableUpdateCompanionBuilder,
          (Artwork, BaseReferences<_$AppDatabase, $ArtworksTable, Artwork>),
          Artwork,
          PrefetchHooks Function()
        > {
  $$ArtworksTableTableManager(_$AppDatabase db, $ArtworksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ArtworksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ArtworksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ArtworksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> artworkKey = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<String?> mimeType = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<String?> dominantColorHex = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ArtworksCompanion(
                id: id,
                artworkKey: artworkKey,
                localPath: localPath,
                mimeType: mimeType,
                width: width,
                height: height,
                dominantColorHex: dominantColorHex,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String artworkKey,
                required String localPath,
                Value<String?> mimeType = const Value.absent(),
                Value<int?> width = const Value.absent(),
                Value<int?> height = const Value.absent(),
                Value<String?> dominantColorHex = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => ArtworksCompanion.insert(
                id: id,
                artworkKey: artworkKey,
                localPath: localPath,
                mimeType: mimeType,
                width: width,
                height: height,
                dominantColorHex: dominantColorHex,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ArtworksTable, Artwork>(table),
                  BaseReferences<_$AppDatabase, $ArtworksTable, Artwork>(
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

typedef $$ArtworksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ArtworksTable,
      Artwork,
      $$ArtworksTableFilterComposer,
      $$ArtworksTableOrderingComposer,
      $$ArtworksTableAnnotationComposer,
      $$ArtworksTableCreateCompanionBuilder,
      $$ArtworksTableUpdateCompanionBuilder,
      (Artwork, BaseReferences<_$AppDatabase, $ArtworksTable, Artwork>),
      Artwork,
      PrefetchHooks Function()
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          AppSetting,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSetting,
            BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
          ),
          AppSetting,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSetting>(table),
                  BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>(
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

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      AppSetting,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSetting,
        BaseReferences<_$AppDatabase, $AppSettingsTable, AppSetting>,
      ),
      AppSetting,
      PrefetchHooks Function()
    >;
typedef $$PlaybackStatesTableCreateCompanionBuilder =
    PlaybackStatesCompanion Function({
      required String id,
      Value<String?> currentTrackId,
      Value<int> positionMs,
      Value<int> durationMs,
      Value<bool> isPlaying,
      Value<bool> shuffleMode,
      Value<String> repeatMode,
      Value<int> queueIndex,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$PlaybackStatesTableUpdateCompanionBuilder =
    PlaybackStatesCompanion Function({
      Value<String> id,
      Value<String?> currentTrackId,
      Value<int> positionMs,
      Value<int> durationMs,
      Value<bool> isPlaying,
      Value<bool> shuffleMode,
      Value<String> repeatMode,
      Value<int> queueIndex,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$PlaybackStatesTableFilterComposer
    extends Composer<_$AppDatabase, $PlaybackStatesTable> {
  $$PlaybackStatesTableFilterComposer({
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

  ColumnFilters<String> get currentTrackId => $composableBuilder(
    column: $table.currentTrackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isPlaying => $composableBuilder(
    column: $table.isPlaying,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get shuffleMode => $composableBuilder(
    column: $table.shuffleMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repeatMode => $composableBuilder(
    column: $table.repeatMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get queueIndex => $composableBuilder(
    column: $table.queueIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlaybackStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaybackStatesTable> {
  $$PlaybackStatesTableOrderingComposer({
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

  ColumnOrderings<String> get currentTrackId => $composableBuilder(
    column: $table.currentTrackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isPlaying => $composableBuilder(
    column: $table.isPlaying,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get shuffleMode => $composableBuilder(
    column: $table.shuffleMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repeatMode => $composableBuilder(
    column: $table.repeatMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get queueIndex => $composableBuilder(
    column: $table.queueIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlaybackStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaybackStatesTable> {
  $$PlaybackStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get currentTrackId => $composableBuilder(
    column: $table.currentTrackId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get positionMs => $composableBuilder(
    column: $table.positionMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isPlaying =>
      $composableBuilder(column: $table.isPlaying, builder: (column) => column);

  GeneratedColumn<bool> get shuffleMode => $composableBuilder(
    column: $table.shuffleMode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repeatMode => $composableBuilder(
    column: $table.repeatMode,
    builder: (column) => column,
  );

  GeneratedColumn<int> get queueIndex => $composableBuilder(
    column: $table.queueIndex,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$PlaybackStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaybackStatesTable,
          PlaybackState,
          $$PlaybackStatesTableFilterComposer,
          $$PlaybackStatesTableOrderingComposer,
          $$PlaybackStatesTableAnnotationComposer,
          $$PlaybackStatesTableCreateCompanionBuilder,
          $$PlaybackStatesTableUpdateCompanionBuilder,
          (
            PlaybackState,
            BaseReferences<_$AppDatabase, $PlaybackStatesTable, PlaybackState>,
          ),
          PlaybackState,
          PrefetchHooks Function()
        > {
  $$PlaybackStatesTableTableManager(
    _$AppDatabase db,
    $PlaybackStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaybackStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaybackStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaybackStatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> currentTrackId = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isPlaying = const Value.absent(),
                Value<bool> shuffleMode = const Value.absent(),
                Value<String> repeatMode = const Value.absent(),
                Value<int> queueIndex = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaybackStatesCompanion(
                id: id,
                currentTrackId: currentTrackId,
                positionMs: positionMs,
                durationMs: durationMs,
                isPlaying: isPlaying,
                shuffleMode: shuffleMode,
                repeatMode: repeatMode,
                queueIndex: queueIndex,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> currentTrackId = const Value.absent(),
                Value<int> positionMs = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<bool> isPlaying = const Value.absent(),
                Value<bool> shuffleMode = const Value.absent(),
                Value<String> repeatMode = const Value.absent(),
                Value<int> queueIndex = const Value.absent(),
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => PlaybackStatesCompanion.insert(
                id: id,
                currentTrackId: currentTrackId,
                positionMs: positionMs,
                durationMs: durationMs,
                isPlaying: isPlaying,
                shuffleMode: shuffleMode,
                repeatMode: repeatMode,
                queueIndex: queueIndex,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaybackStatesTable, PlaybackState>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PlaybackStatesTable,
                    PlaybackState
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlaybackStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaybackStatesTable,
      PlaybackState,
      $$PlaybackStatesTableFilterComposer,
      $$PlaybackStatesTableOrderingComposer,
      $$PlaybackStatesTableAnnotationComposer,
      $$PlaybackStatesTableCreateCompanionBuilder,
      $$PlaybackStatesTableUpdateCompanionBuilder,
      (
        PlaybackState,
        BaseReferences<_$AppDatabase, $PlaybackStatesTable, PlaybackState>,
      ),
      PlaybackState,
      PrefetchHooks Function()
    >;
typedef $$LyricsTableCreateCompanionBuilder = LyricsCompanion Function({
  required String id,
  required String trackId,
  required String source,
  Value<bool> isSynchronized,
  Value<String?> rawText,
  Value<int> offsetMs,
  required DateTime createdAt,
  required DateTime updatedAt,
  Value<int> rowid,
});
typedef $$LyricsTableUpdateCompanionBuilder = LyricsCompanion Function({
  Value<String> id,
  Value<String> trackId,
  Value<String> source,
  Value<bool> isSynchronized,
  Value<String?> rawText,
  Value<int> offsetMs,
  Value<DateTime> createdAt,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$LyricsTableFilterComposer
    extends Composer<_$AppDatabase, $LyricsTable> {
  $$LyricsTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isSynchronized => $composableBuilder(
    column: $table.isSynchronized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawText => $composableBuilder(
    column: $table.rawText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get offsetMs => $composableBuilder(
    column: $table.offsetMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LyricsTableOrderingComposer
    extends Composer<_$AppDatabase, $LyricsTable> {
  $$LyricsTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isSynchronized => $composableBuilder(
    column: $table.isSynchronized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawText => $composableBuilder(
    column: $table.rawText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get offsetMs => $composableBuilder(
    column: $table.offsetMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LyricsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LyricsTable> {
  $$LyricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<bool> get isSynchronized => $composableBuilder(
    column: $table.isSynchronized,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawText =>
      $composableBuilder(column: $table.rawText, builder: (column) => column);

  GeneratedColumn<int> get offsetMs =>
      $composableBuilder(column: $table.offsetMs, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LyricsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LyricsTable,
          LyricRow,
          $$LyricsTableFilterComposer,
          $$LyricsTableOrderingComposer,
          $$LyricsTableAnnotationComposer,
          $$LyricsTableCreateCompanionBuilder,
          $$LyricsTableUpdateCompanionBuilder,
          (LyricRow, BaseReferences<_$AppDatabase, $LyricsTable, LyricRow>),
          LyricRow,
          PrefetchHooks Function()
        > {
  $$LyricsTableTableManager(_$AppDatabase db, $LyricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LyricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LyricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LyricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<bool> isSynchronized = const Value.absent(),
                Value<String?> rawText = const Value.absent(),
                Value<int> offsetMs = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LyricsCompanion(
                id: id,
                trackId: trackId,
                source: source,
                isSynchronized: isSynchronized,
                rawText: rawText,
                offsetMs: offsetMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String trackId,
                required String source,
                Value<bool> isSynchronized = const Value.absent(),
                Value<String?> rawText = const Value.absent(),
                Value<int> offsetMs = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LyricsCompanion.insert(
                id: id,
                trackId: trackId,
                source: source,
                isSynchronized: isSynchronized,
                rawText: rawText,
                offsetMs: offsetMs,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LyricsTable, LyricRow>(table),
                  BaseReferences<_$AppDatabase, $LyricsTable, LyricRow>(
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

typedef $$LyricsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LyricsTable,
      LyricRow,
      $$LyricsTableFilterComposer,
      $$LyricsTableOrderingComposer,
      $$LyricsTableAnnotationComposer,
      $$LyricsTableCreateCompanionBuilder,
      $$LyricsTableUpdateCompanionBuilder,
      (LyricRow, BaseReferences<_$AppDatabase, $LyricsTable, LyricRow>),
      LyricRow,
      PrefetchHooks Function()
    >;
typedef $$OnlineLyricsTableCreateCompanionBuilder =
    OnlineLyricsCompanion Function({
      required String trackId,
      required String source,
      required String metadataKey,
      required String rawText,
      Value<int> rowid,
    });
typedef $$OnlineLyricsTableUpdateCompanionBuilder =
    OnlineLyricsCompanion Function({
      Value<String> trackId,
      Value<String> source,
      Value<String> metadataKey,
      Value<String> rawText,
      Value<int> rowid,
    });

class $$OnlineLyricsTableFilterComposer
    extends Composer<_$AppDatabase, $OnlineLyricsTable> {
  $$OnlineLyricsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataKey => $composableBuilder(
    column: $table.metadataKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawText => $composableBuilder(
    column: $table.rawText,
    builder: (column) => ColumnFilters(column),
  );
}

class $$OnlineLyricsTableOrderingComposer
    extends Composer<_$AppDatabase, $OnlineLyricsTable> {
  $$OnlineLyricsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get source => $composableBuilder(
    column: $table.source,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataKey => $composableBuilder(
    column: $table.metadataKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawText => $composableBuilder(
    column: $table.rawText,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$OnlineLyricsTableAnnotationComposer
    extends Composer<_$AppDatabase, $OnlineLyricsTable> {
  $$OnlineLyricsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get metadataKey => $composableBuilder(
    column: $table.metadataKey,
    builder: (column) => column,
  );

  GeneratedColumn<String> get rawText =>
      $composableBuilder(column: $table.rawText, builder: (column) => column);
}

class $$OnlineLyricsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $OnlineLyricsTable,
          OnlineLyricRow,
          $$OnlineLyricsTableFilterComposer,
          $$OnlineLyricsTableOrderingComposer,
          $$OnlineLyricsTableAnnotationComposer,
          $$OnlineLyricsTableCreateCompanionBuilder,
          $$OnlineLyricsTableUpdateCompanionBuilder,
          (
            OnlineLyricRow,
            BaseReferences<_$AppDatabase, $OnlineLyricsTable, OnlineLyricRow>,
          ),
          OnlineLyricRow,
          PrefetchHooks Function()
        > {
  $$OnlineLyricsTableTableManager(_$AppDatabase db, $OnlineLyricsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$OnlineLyricsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$OnlineLyricsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$OnlineLyricsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> source = const Value.absent(),
                Value<String> metadataKey = const Value.absent(),
                Value<String> rawText = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => OnlineLyricsCompanion(
                trackId: trackId,
                source: source,
                metadataKey: metadataKey,
                rawText: rawText,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String source,
                required String metadataKey,
                required String rawText,
                Value<int> rowid = const Value.absent(),
              }) => OnlineLyricsCompanion.insert(
                trackId: trackId,
                source: source,
                metadataKey: metadataKey,
                rawText: rawText,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$OnlineLyricsTable, OnlineLyricRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $OnlineLyricsTable,
                    OnlineLyricRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$OnlineLyricsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $OnlineLyricsTable,
      OnlineLyricRow,
      $$OnlineLyricsTableFilterComposer,
      $$OnlineLyricsTableOrderingComposer,
      $$OnlineLyricsTableAnnotationComposer,
      $$OnlineLyricsTableCreateCompanionBuilder,
      $$OnlineLyricsTableUpdateCompanionBuilder,
      (
        OnlineLyricRow,
        BaseReferences<_$AppDatabase, $OnlineLyricsTable, OnlineLyricRow>,
      ),
      OnlineLyricRow,
      PrefetchHooks Function()
    >;
typedef $$LyricLinesTableCreateCompanionBuilder = LyricLinesCompanion Function({
  required String id,
  required String lyricsId,
  required int timestampMs,
  required String content,
  required int sequence,
  Value<int> rowid,
});
typedef $$LyricLinesTableUpdateCompanionBuilder = LyricLinesCompanion Function({
  Value<String> id,
  Value<String> lyricsId,
  Value<int> timestampMs,
  Value<String> content,
  Value<int> sequence,
  Value<int> rowid,
});

class $$LyricLinesTableFilterComposer
    extends Composer<_$AppDatabase, $LyricLinesTable> {
  $$LyricLinesTableFilterComposer({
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

  ColumnFilters<String> get lyricsId => $composableBuilder(
    column: $table.lyricsId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LyricLinesTableOrderingComposer
    extends Composer<_$AppDatabase, $LyricLinesTable> {
  $$LyricLinesTableOrderingComposer({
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

  ColumnOrderings<String> get lyricsId => $composableBuilder(
    column: $table.lyricsId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sequence => $composableBuilder(
    column: $table.sequence,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LyricLinesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LyricLinesTable> {
  $$LyricLinesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get lyricsId =>
      $composableBuilder(column: $table.lyricsId, builder: (column) => column);

  GeneratedColumn<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get sequence =>
      $composableBuilder(column: $table.sequence, builder: (column) => column);
}

class $$LyricLinesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LyricLinesTable,
          LyricLineRow,
          $$LyricLinesTableFilterComposer,
          $$LyricLinesTableOrderingComposer,
          $$LyricLinesTableAnnotationComposer,
          $$LyricLinesTableCreateCompanionBuilder,
          $$LyricLinesTableUpdateCompanionBuilder,
          (
            LyricLineRow,
            BaseReferences<_$AppDatabase, $LyricLinesTable, LyricLineRow>,
          ),
          LyricLineRow,
          PrefetchHooks Function()
        > {
  $$LyricLinesTableTableManager(_$AppDatabase db, $LyricLinesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LyricLinesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LyricLinesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LyricLinesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> lyricsId = const Value.absent(),
                Value<int> timestampMs = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int> sequence = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LyricLinesCompanion(
                id: id,
                lyricsId: lyricsId,
                timestampMs: timestampMs,
                content: content,
                sequence: sequence,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String lyricsId,
                required int timestampMs,
                required String content,
                required int sequence,
                Value<int> rowid = const Value.absent(),
              }) => LyricLinesCompanion.insert(
                id: id,
                lyricsId: lyricsId,
                timestampMs: timestampMs,
                content: content,
                sequence: sequence,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LyricLinesTable, LyricLineRow>(table),
                  BaseReferences<_$AppDatabase, $LyricLinesTable, LyricLineRow>(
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

typedef $$LyricLinesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LyricLinesTable,
      LyricLineRow,
      $$LyricLinesTableFilterComposer,
      $$LyricLinesTableOrderingComposer,
      $$LyricLinesTableAnnotationComposer,
      $$LyricLinesTableCreateCompanionBuilder,
      $$LyricLinesTableUpdateCompanionBuilder,
      (
        LyricLineRow,
        BaseReferences<_$AppDatabase, $LyricLinesTable, LyricLineRow>,
      ),
      LyricLineRow,
      PrefetchHooks Function()
    >;
typedef $$LyricWordsTableCreateCompanionBuilder = LyricWordsCompanion Function({
  required String id,
  required String lineId,
  required int wordIndex,
  required String content,
  required int startMs,
  required int endMs,
  Value<int> rowid,
});
typedef $$LyricWordsTableUpdateCompanionBuilder = LyricWordsCompanion Function({
  Value<String> id,
  Value<String> lineId,
  Value<int> wordIndex,
  Value<String> content,
  Value<int> startMs,
  Value<int> endMs,
  Value<int> rowid,
});

class $$LyricWordsTableFilterComposer
    extends Composer<_$AppDatabase, $LyricWordsTable> {
  $$LyricWordsTableFilterComposer({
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

  ColumnFilters<String> get lineId => $composableBuilder(
    column: $table.lineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get wordIndex => $composableBuilder(
    column: $table.wordIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LyricWordsTableOrderingComposer
    extends Composer<_$AppDatabase, $LyricWordsTable> {
  $$LyricWordsTableOrderingComposer({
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

  ColumnOrderings<String> get lineId => $composableBuilder(
    column: $table.lineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get wordIndex => $composableBuilder(
    column: $table.wordIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startMs => $composableBuilder(
    column: $table.startMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endMs => $composableBuilder(
    column: $table.endMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LyricWordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LyricWordsTable> {
  $$LyricWordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get lineId =>
      $composableBuilder(column: $table.lineId, builder: (column) => column);

  GeneratedColumn<int> get wordIndex =>
      $composableBuilder(column: $table.wordIndex, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<int> get startMs =>
      $composableBuilder(column: $table.startMs, builder: (column) => column);

  GeneratedColumn<int> get endMs =>
      $composableBuilder(column: $table.endMs, builder: (column) => column);
}

class $$LyricWordsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LyricWordsTable,
          LyricWordRow,
          $$LyricWordsTableFilterComposer,
          $$LyricWordsTableOrderingComposer,
          $$LyricWordsTableAnnotationComposer,
          $$LyricWordsTableCreateCompanionBuilder,
          $$LyricWordsTableUpdateCompanionBuilder,
          (
            LyricWordRow,
            BaseReferences<_$AppDatabase, $LyricWordsTable, LyricWordRow>,
          ),
          LyricWordRow,
          PrefetchHooks Function()
        > {
  $$LyricWordsTableTableManager(_$AppDatabase db, $LyricWordsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LyricWordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LyricWordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LyricWordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> lineId = const Value.absent(),
                Value<int> wordIndex = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<int> startMs = const Value.absent(),
                Value<int> endMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LyricWordsCompanion(
                id: id,
                lineId: lineId,
                wordIndex: wordIndex,
                content: content,
                startMs: startMs,
                endMs: endMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String lineId,
                required int wordIndex,
                required String content,
                required int startMs,
                required int endMs,
                Value<int> rowid = const Value.absent(),
              }) => LyricWordsCompanion.insert(
                id: id,
                lineId: lineId,
                wordIndex: wordIndex,
                content: content,
                startMs: startMs,
                endMs: endMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LyricWordsTable, LyricWordRow>(table),
                  BaseReferences<_$AppDatabase, $LyricWordsTable, LyricWordRow>(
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

typedef $$LyricWordsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LyricWordsTable,
      LyricWordRow,
      $$LyricWordsTableFilterComposer,
      $$LyricWordsTableOrderingComposer,
      $$LyricWordsTableAnnotationComposer,
      $$LyricWordsTableCreateCompanionBuilder,
      $$LyricWordsTableUpdateCompanionBuilder,
      (
        LyricWordRow,
        BaseReferences<_$AppDatabase, $LyricWordsTable, LyricWordRow>,
      ),
      LyricWordRow,
      PrefetchHooks Function()
    >;
typedef $$LastFmAccountsTableCreateCompanionBuilder =
    LastFmAccountsCompanion Function({
      required String id,
      required String username,
      Value<String?> realName,
      Value<String?> avatarUrl,
      required String profileUrl,
      Value<int> scrobbleCount,
      required String status,
      Value<DateTime?> lastSyncedAt,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<int> rowid,
    });
typedef $$LastFmAccountsTableUpdateCompanionBuilder =
    LastFmAccountsCompanion Function({
      Value<String> id,
      Value<String> username,
      Value<String?> realName,
      Value<String?> avatarUrl,
      Value<String> profileUrl,
      Value<int> scrobbleCount,
      Value<String> status,
      Value<DateTime?> lastSyncedAt,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LastFmAccountsTableFilterComposer
    extends Composer<_$AppDatabase, $LastFmAccountsTable> {
  $$LastFmAccountsTableFilterComposer({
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

  ColumnFilters<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get realName => $composableBuilder(
    column: $table.realName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get avatarUrl => $composableBuilder(
    column: $table.avatarUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get profileUrl => $composableBuilder(
    column: $table.profileUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get scrobbleCount => $composableBuilder(
    column: $table.scrobbleCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LastFmAccountsTableOrderingComposer
    extends Composer<_$AppDatabase, $LastFmAccountsTable> {
  $$LastFmAccountsTableOrderingComposer({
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

  ColumnOrderings<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get realName => $composableBuilder(
    column: $table.realName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get avatarUrl => $composableBuilder(
    column: $table.avatarUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get profileUrl => $composableBuilder(
    column: $table.profileUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get scrobbleCount => $composableBuilder(
    column: $table.scrobbleCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LastFmAccountsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LastFmAccountsTable> {
  $$LastFmAccountsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get realName =>
      $composableBuilder(column: $table.realName, builder: (column) => column);

  GeneratedColumn<String> get avatarUrl =>
      $composableBuilder(column: $table.avatarUrl, builder: (column) => column);

  GeneratedColumn<String> get profileUrl => $composableBuilder(
    column: $table.profileUrl,
    builder: (column) => column,
  );

  GeneratedColumn<int> get scrobbleCount => $composableBuilder(
    column: $table.scrobbleCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
    column: $table.lastSyncedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LastFmAccountsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LastFmAccountsTable,
          LastFmAccountRow,
          $$LastFmAccountsTableFilterComposer,
          $$LastFmAccountsTableOrderingComposer,
          $$LastFmAccountsTableAnnotationComposer,
          $$LastFmAccountsTableCreateCompanionBuilder,
          $$LastFmAccountsTableUpdateCompanionBuilder,
          (
            LastFmAccountRow,
            BaseReferences<
              _$AppDatabase,
              $LastFmAccountsTable,
              LastFmAccountRow
            >,
          ),
          LastFmAccountRow,
          PrefetchHooks Function()
        > {
  $$LastFmAccountsTableTableManager(
    _$AppDatabase db,
    $LastFmAccountsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LastFmAccountsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LastFmAccountsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LastFmAccountsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> username = const Value.absent(),
                Value<String?> realName = const Value.absent(),
                Value<String?> avatarUrl = const Value.absent(),
                Value<String> profileUrl = const Value.absent(),
                Value<int> scrobbleCount = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LastFmAccountsCompanion(
                id: id,
                username: username,
                realName: realName,
                avatarUrl: avatarUrl,
                profileUrl: profileUrl,
                scrobbleCount: scrobbleCount,
                status: status,
                lastSyncedAt: lastSyncedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String username,
                Value<String?> realName = const Value.absent(),
                Value<String?> avatarUrl = const Value.absent(),
                required String profileUrl,
                Value<int> scrobbleCount = const Value.absent(),
                required String status,
                Value<DateTime?> lastSyncedAt = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<int> rowid = const Value.absent(),
              }) => LastFmAccountsCompanion.insert(
                id: id,
                username: username,
                realName: realName,
                avatarUrl: avatarUrl,
                profileUrl: profileUrl,
                scrobbleCount: scrobbleCount,
                status: status,
                lastSyncedAt: lastSyncedAt,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LastFmAccountsTable, LastFmAccountRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LastFmAccountsTable,
                    LastFmAccountRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LastFmAccountsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LastFmAccountsTable,
      LastFmAccountRow,
      $$LastFmAccountsTableFilterComposer,
      $$LastFmAccountsTableOrderingComposer,
      $$LastFmAccountsTableAnnotationComposer,
      $$LastFmAccountsTableCreateCompanionBuilder,
      $$LastFmAccountsTableUpdateCompanionBuilder,
      (
        LastFmAccountRow,
        BaseReferences<_$AppDatabase, $LastFmAccountsTable, LastFmAccountRow>,
      ),
      LastFmAccountRow,
      PrefetchHooks Function()
    >;
typedef $$PendingScrobblesTableCreateCompanionBuilder =
    PendingScrobblesCompanion Function({
      required String id,
      Value<String?> trackId,
      required String trackTitle,
      required String artistName,
      Value<String?> albumName,
      Value<String?> albumArtist,
      Value<int> durationMs,
      required int timestamp,
      required String status,
      Value<int> attempts,
      Value<DateTime?> lastAttemptAt,
      Value<String?> errorMessage,
      required DateTime createdAt,
      Value<int> rowid,
    });
typedef $$PendingScrobblesTableUpdateCompanionBuilder =
    PendingScrobblesCompanion Function({
      Value<String> id,
      Value<String?> trackId,
      Value<String> trackTitle,
      Value<String> artistName,
      Value<String?> albumName,
      Value<String?> albumArtist,
      Value<int> durationMs,
      Value<int> timestamp,
      Value<String> status,
      Value<int> attempts,
      Value<DateTime?> lastAttemptAt,
      Value<String?> errorMessage,
      Value<DateTime> createdAt,
      Value<int> rowid,
    });

class $$PendingScrobblesTableFilterComposer
    extends Composer<_$AppDatabase, $PendingScrobblesTable> {
  $$PendingScrobblesTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackTitle => $composableBuilder(
    column: $table.trackTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastAttemptAt => $composableBuilder(
    column: $table.lastAttemptAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingScrobblesTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingScrobblesTable> {
  $$PendingScrobblesTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackTitle => $composableBuilder(
    column: $table.trackTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastAttemptAt => $composableBuilder(
    column: $table.lastAttemptAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingScrobblesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingScrobblesTable> {
  $$PendingScrobblesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get trackTitle => $composableBuilder(
    column: $table.trackTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get albumName =>
      $composableBuilder(column: $table.albumName, builder: (column) => column);

  GeneratedColumn<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<DateTime> get lastAttemptAt => $composableBuilder(
    column: $table.lastAttemptAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$PendingScrobblesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingScrobblesTable,
          PendingScrobbleRow,
          $$PendingScrobblesTableFilterComposer,
          $$PendingScrobblesTableOrderingComposer,
          $$PendingScrobblesTableAnnotationComposer,
          $$PendingScrobblesTableCreateCompanionBuilder,
          $$PendingScrobblesTableUpdateCompanionBuilder,
          (
            PendingScrobbleRow,
            BaseReferences<
              _$AppDatabase,
              $PendingScrobblesTable,
              PendingScrobbleRow
            >,
          ),
          PendingScrobbleRow,
          PrefetchHooks Function()
        > {
  $$PendingScrobblesTableTableManager(
    _$AppDatabase db,
    $PendingScrobblesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingScrobblesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingScrobblesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingScrobblesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> trackId = const Value.absent(),
                Value<String> trackTitle = const Value.absent(),
                Value<String> artistName = const Value.absent(),
                Value<String?> albumName = const Value.absent(),
                Value<String?> albumArtist = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> lastAttemptAt = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingScrobblesCompanion(
                id: id,
                trackId: trackId,
                trackTitle: trackTitle,
                artistName: artistName,
                albumName: albumName,
                albumArtist: albumArtist,
                durationMs: durationMs,
                timestamp: timestamp,
                status: status,
                attempts: attempts,
                lastAttemptAt: lastAttemptAt,
                errorMessage: errorMessage,
                createdAt: createdAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> trackId = const Value.absent(),
                required String trackTitle,
                required String artistName,
                Value<String?> albumName = const Value.absent(),
                Value<String?> albumArtist = const Value.absent(),
                Value<int> durationMs = const Value.absent(),
                required int timestamp,
                required String status,
                Value<int> attempts = const Value.absent(),
                Value<DateTime?> lastAttemptAt = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                required DateTime createdAt,
                Value<int> rowid = const Value.absent(),
              }) => PendingScrobblesCompanion.insert(
                id: id,
                trackId: trackId,
                trackTitle: trackTitle,
                artistName: artistName,
                albumName: albumName,
                albumArtist: albumArtist,
                durationMs: durationMs,
                timestamp: timestamp,
                status: status,
                attempts: attempts,
                lastAttemptAt: lastAttemptAt,
                errorMessage: errorMessage,
                createdAt: createdAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingScrobblesTable, PendingScrobbleRow>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingScrobblesTable,
                    PendingScrobbleRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingScrobblesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingScrobblesTable,
      PendingScrobbleRow,
      $$PendingScrobblesTableFilterComposer,
      $$PendingScrobblesTableOrderingComposer,
      $$PendingScrobblesTableAnnotationComposer,
      $$PendingScrobblesTableCreateCompanionBuilder,
      $$PendingScrobblesTableUpdateCompanionBuilder,
      (
        PendingScrobbleRow,
        BaseReferences<
          _$AppDatabase,
          $PendingScrobblesTable,
          PendingScrobbleRow
        >,
      ),
      PendingScrobbleRow,
      PrefetchHooks Function()
    >;
typedef $$ScrobbleHistoryTableCreateCompanionBuilder =
    ScrobbleHistoryCompanion Function({
      required String id,
      Value<String?> trackId,
      required String trackTitle,
      required String artistName,
      Value<String?> albumName,
      required int timestamp,
      required DateTime scrobbledAt,
      Value<int> rowid,
    });
typedef $$ScrobbleHistoryTableUpdateCompanionBuilder =
    ScrobbleHistoryCompanion Function({
      Value<String> id,
      Value<String?> trackId,
      Value<String> trackTitle,
      Value<String> artistName,
      Value<String?> albumName,
      Value<int> timestamp,
      Value<DateTime> scrobbledAt,
      Value<int> rowid,
    });

class $$ScrobbleHistoryTableFilterComposer
    extends Composer<_$AppDatabase, $ScrobbleHistoryTable> {
  $$ScrobbleHistoryTableFilterComposer({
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

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackTitle => $composableBuilder(
    column: $table.trackTitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scrobbledAt => $composableBuilder(
    column: $table.scrobbledAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ScrobbleHistoryTableOrderingComposer
    extends Composer<_$AppDatabase, $ScrobbleHistoryTable> {
  $$ScrobbleHistoryTableOrderingComposer({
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

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackTitle => $composableBuilder(
    column: $table.trackTitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestamp => $composableBuilder(
    column: $table.timestamp,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scrobbledAt => $composableBuilder(
    column: $table.scrobbledAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ScrobbleHistoryTableAnnotationComposer
    extends Composer<_$AppDatabase, $ScrobbleHistoryTable> {
  $$ScrobbleHistoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get trackTitle => $composableBuilder(
    column: $table.trackTitle,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get albumName =>
      $composableBuilder(column: $table.albumName, builder: (column) => column);

  GeneratedColumn<int> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<DateTime> get scrobbledAt => $composableBuilder(
    column: $table.scrobbledAt,
    builder: (column) => column,
  );
}

class $$ScrobbleHistoryTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ScrobbleHistoryTable,
          ScrobbleHistoryRow,
          $$ScrobbleHistoryTableFilterComposer,
          $$ScrobbleHistoryTableOrderingComposer,
          $$ScrobbleHistoryTableAnnotationComposer,
          $$ScrobbleHistoryTableCreateCompanionBuilder,
          $$ScrobbleHistoryTableUpdateCompanionBuilder,
          (
            ScrobbleHistoryRow,
            BaseReferences<
              _$AppDatabase,
              $ScrobbleHistoryTable,
              ScrobbleHistoryRow
            >,
          ),
          ScrobbleHistoryRow,
          PrefetchHooks Function()
        > {
  $$ScrobbleHistoryTableTableManager(
    _$AppDatabase db,
    $ScrobbleHistoryTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScrobbleHistoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScrobbleHistoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScrobbleHistoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> trackId = const Value.absent(),
                Value<String> trackTitle = const Value.absent(),
                Value<String> artistName = const Value.absent(),
                Value<String?> albumName = const Value.absent(),
                Value<int> timestamp = const Value.absent(),
                Value<DateTime> scrobbledAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScrobbleHistoryCompanion(
                id: id,
                trackId: trackId,
                trackTitle: trackTitle,
                artistName: artistName,
                albumName: albumName,
                timestamp: timestamp,
                scrobbledAt: scrobbledAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> trackId = const Value.absent(),
                required String trackTitle,
                required String artistName,
                Value<String?> albumName = const Value.absent(),
                required int timestamp,
                required DateTime scrobbledAt,
                Value<int> rowid = const Value.absent(),
              }) => ScrobbleHistoryCompanion.insert(
                id: id,
                trackId: trackId,
                trackTitle: trackTitle,
                artistName: artistName,
                albumName: albumName,
                timestamp: timestamp,
                scrobbledAt: scrobbledAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScrobbleHistoryTable, ScrobbleHistoryRow>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $ScrobbleHistoryTable,
                    ScrobbleHistoryRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ScrobbleHistoryTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ScrobbleHistoryTable,
      ScrobbleHistoryRow,
      $$ScrobbleHistoryTableFilterComposer,
      $$ScrobbleHistoryTableOrderingComposer,
      $$ScrobbleHistoryTableAnnotationComposer,
      $$ScrobbleHistoryTableCreateCompanionBuilder,
      $$ScrobbleHistoryTableUpdateCompanionBuilder,
      (
        ScrobbleHistoryRow,
        BaseReferences<
          _$AppDatabase,
          $ScrobbleHistoryTable,
          ScrobbleHistoryRow
        >,
      ),
      ScrobbleHistoryRow,
      PrefetchHooks Function()
    >;
typedef $$PendingListenBrainzListensTableCreateCompanionBuilder =
    PendingListenBrainzListensCompanion Function({
      required String username,
      required String trackId,
      required int listenedAt,
      required String payload,
      Value<int> rowid,
    });
typedef $$PendingListenBrainzListensTableUpdateCompanionBuilder =
    PendingListenBrainzListensCompanion Function({
      Value<String> username,
      Value<String> trackId,
      Value<int> listenedAt,
      Value<String> payload,
      Value<int> rowid,
    });

class $$PendingListenBrainzListensTableFilterComposer
    extends Composer<_$AppDatabase, $PendingListenBrainzListensTable> {
  $$PendingListenBrainzListensTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get listenedAt => $composableBuilder(
    column: $table.listenedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingListenBrainzListensTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingListenBrainzListensTable> {
  $$PendingListenBrainzListensTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get listenedAt => $composableBuilder(
    column: $table.listenedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingListenBrainzListensTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingListenBrainzListensTable> {
  $$PendingListenBrainzListensTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get listenedAt => $composableBuilder(
    column: $table.listenedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);
}

class $$PendingListenBrainzListensTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingListenBrainzListensTable,
          PendingListenBrainzListenRow,
          $$PendingListenBrainzListensTableFilterComposer,
          $$PendingListenBrainzListensTableOrderingComposer,
          $$PendingListenBrainzListensTableAnnotationComposer,
          $$PendingListenBrainzListensTableCreateCompanionBuilder,
          $$PendingListenBrainzListensTableUpdateCompanionBuilder,
          (
            PendingListenBrainzListenRow,
            BaseReferences<
              _$AppDatabase,
              $PendingListenBrainzListensTable,
              PendingListenBrainzListenRow
            >,
          ),
          PendingListenBrainzListenRow,
          PrefetchHooks Function()
        > {
  $$PendingListenBrainzListensTableTableManager(
    _$AppDatabase db,
    $PendingListenBrainzListensTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingListenBrainzListensTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PendingListenBrainzListensTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PendingListenBrainzListensTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> username = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> listenedAt = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingListenBrainzListensCompanion(
                username: username,
                trackId: trackId,
                listenedAt: listenedAt,
                payload: payload,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String username,
                required String trackId,
                required int listenedAt,
                required String payload,
                Value<int> rowid = const Value.absent(),
              }) => PendingListenBrainzListensCompanion.insert(
                username: username,
                trackId: trackId,
                listenedAt: listenedAt,
                payload: payload,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $PendingListenBrainzListensTable,
                    PendingListenBrainzListenRow
                  >(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingListenBrainzListensTable,
                    PendingListenBrainzListenRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingListenBrainzListensTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingListenBrainzListensTable,
      PendingListenBrainzListenRow,
      $$PendingListenBrainzListensTableFilterComposer,
      $$PendingListenBrainzListensTableOrderingComposer,
      $$PendingListenBrainzListensTableAnnotationComposer,
      $$PendingListenBrainzListensTableCreateCompanionBuilder,
      $$PendingListenBrainzListensTableUpdateCompanionBuilder,
      (
        PendingListenBrainzListenRow,
        BaseReferences<
          _$AppDatabase,
          $PendingListenBrainzListensTable,
          PendingListenBrainzListenRow
        >,
      ),
      PendingListenBrainzListenRow,
      PrefetchHooks Function()
    >;
typedef $$PlaylistImportJobsTableCreateCompanionBuilder =
    PlaylistImportJobsCompanion Function({
      required String id,
      required String sourceKey,
      Value<String?> spotifyId,
      Value<String?> sourceAccount,
      required String name,
      required String status,
      required String options,
      required DateTime updatedAt,
      Value<String?> playlistId,
      Value<String?> remotePlaylistId,
      Value<String?> remoteOperation,
      Value<String?> remoteSession,
      Value<int> added,
      Value<int> retained,
      Value<int> skipped,
      Value<int> duplicates,
      Value<int> rowid,
    });
typedef $$PlaylistImportJobsTableUpdateCompanionBuilder =
    PlaylistImportJobsCompanion Function({
      Value<String> id,
      Value<String> sourceKey,
      Value<String?> spotifyId,
      Value<String?> sourceAccount,
      Value<String> name,
      Value<String> status,
      Value<String> options,
      Value<DateTime> updatedAt,
      Value<String?> playlistId,
      Value<String?> remotePlaylistId,
      Value<String?> remoteOperation,
      Value<String?> remoteSession,
      Value<int> added,
      Value<int> retained,
      Value<int> skipped,
      Value<int> duplicates,
      Value<int> rowid,
    });

final class $$PlaylistImportJobsTableReferences
    extends
        BaseReferences<_$AppDatabase, $PlaylistImportJobsTable, ImportJobRow> {
  $$PlaylistImportJobsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PlaylistsTable _playlistIdTable(_$AppDatabase db) => db.playlists
      .createAlias('playlist_import_jobs__playlist_id__playlists__id');

  $$PlaylistsTableProcessedTableManager? get playlistId {
    final $_column = $_itemColumn<String>('playlist_id');
    if ($_column == null) return null;
    final manager = $$PlaylistsTableTableManager(
      $_db,
      $_db.playlists,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_playlistIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PlaylistImportEntriesTable, List<ImportEntryRow>>
  _playlistImportEntriesRefsTable(_$AppDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.playlistImportEntries,
        aliasName: 'playlist_import_jobs__id__playlist_import_entries__job_id',
      );

  $$PlaylistImportEntriesTableProcessedTableManager
  get playlistImportEntriesRefs {
    final manager = $$PlaylistImportEntriesTableTableManager(
      $_db,
      $_db.playlistImportEntries,
    ).filter((f) => f.jobId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _playlistImportEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$PlaylistImportJobsTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistImportJobsTable> {
  $$PlaylistImportJobsTableFilterComposer({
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

  ColumnFilters<String> get sourceKey => $composableBuilder(
    column: $table.sourceKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get spotifyId => $composableBuilder(
    column: $table.spotifyId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceAccount => $composableBuilder(
    column: $table.sourceAccount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get options => $composableBuilder(
    column: $table.options,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remotePlaylistId => $composableBuilder(
    column: $table.remotePlaylistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteOperation => $composableBuilder(
    column: $table.remoteOperation,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get remoteSession => $composableBuilder(
    column: $table.remoteSession,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get added => $composableBuilder(
    column: $table.added,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retained => $composableBuilder(
    column: $table.retained,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get duplicates => $composableBuilder(
    column: $table.duplicates,
    builder: (column) => ColumnFilters(column),
  );

  $$PlaylistsTableFilterComposer get playlistId {
    final $$PlaylistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableFilterComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> playlistImportEntriesRefs(
    Expression<bool> Function($$PlaylistImportEntriesTableFilterComposer f) f,
  ) {
    final $$PlaylistImportEntriesTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.playlistImportEntries,
          getReferencedColumn: (t) => t.jobId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PlaylistImportEntriesTableFilterComposer(
                $db: $db,
                $table: $db.playlistImportEntries,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PlaylistImportJobsTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistImportJobsTable> {
  $$PlaylistImportJobsTableOrderingComposer({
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

  ColumnOrderings<String> get sourceKey => $composableBuilder(
    column: $table.sourceKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get spotifyId => $composableBuilder(
    column: $table.spotifyId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceAccount => $composableBuilder(
    column: $table.sourceAccount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get options => $composableBuilder(
    column: $table.options,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remotePlaylistId => $composableBuilder(
    column: $table.remotePlaylistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteOperation => $composableBuilder(
    column: $table.remoteOperation,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get remoteSession => $composableBuilder(
    column: $table.remoteSession,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get added => $composableBuilder(
    column: $table.added,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retained => $composableBuilder(
    column: $table.retained,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get duplicates => $composableBuilder(
    column: $table.duplicates,
    builder: (column) => ColumnOrderings(column),
  );

  $$PlaylistsTableOrderingComposer get playlistId {
    final $$PlaylistsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableOrderingComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistImportJobsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistImportJobsTable> {
  $$PlaylistImportJobsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceKey =>
      $composableBuilder(column: $table.sourceKey, builder: (column) => column);

  GeneratedColumn<String> get spotifyId =>
      $composableBuilder(column: $table.spotifyId, builder: (column) => column);

  GeneratedColumn<String> get sourceAccount => $composableBuilder(
    column: $table.sourceAccount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get options =>
      $composableBuilder(column: $table.options, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get remotePlaylistId => $composableBuilder(
    column: $table.remotePlaylistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteOperation => $composableBuilder(
    column: $table.remoteOperation,
    builder: (column) => column,
  );

  GeneratedColumn<String> get remoteSession => $composableBuilder(
    column: $table.remoteSession,
    builder: (column) => column,
  );

  GeneratedColumn<int> get added =>
      $composableBuilder(column: $table.added, builder: (column) => column);

  GeneratedColumn<int> get retained =>
      $composableBuilder(column: $table.retained, builder: (column) => column);

  GeneratedColumn<int> get skipped =>
      $composableBuilder(column: $table.skipped, builder: (column) => column);

  GeneratedColumn<int> get duplicates => $composableBuilder(
    column: $table.duplicates,
    builder: (column) => column,
  );

  $$PlaylistsTableAnnotationComposer get playlistId {
    final $$PlaylistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableAnnotationComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> playlistImportEntriesRefs<T extends Object>(
    Expression<T> Function($$PlaylistImportEntriesTableAnnotationComposer a) f,
  ) {
    final $$PlaylistImportEntriesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.playlistImportEntries,
          getReferencedColumn: (t) => t.jobId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PlaylistImportEntriesTableAnnotationComposer(
                $db: $db,
                $table: $db.playlistImportEntries,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$PlaylistImportJobsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistImportJobsTable,
          ImportJobRow,
          $$PlaylistImportJobsTableFilterComposer,
          $$PlaylistImportJobsTableOrderingComposer,
          $$PlaylistImportJobsTableAnnotationComposer,
          $$PlaylistImportJobsTableCreateCompanionBuilder,
          $$PlaylistImportJobsTableUpdateCompanionBuilder,
          (ImportJobRow, $$PlaylistImportJobsTableReferences),
          ImportJobRow,
          PrefetchHooks Function({
            bool playlistId,
            bool playlistImportEntriesRefs,
          })
        > {
  $$PlaylistImportJobsTableTableManager(
    _$AppDatabase db,
    $PlaylistImportJobsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistImportJobsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlaylistImportJobsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlaylistImportJobsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> sourceKey = const Value.absent(),
                Value<String?> spotifyId = const Value.absent(),
                Value<String?> sourceAccount = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> options = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<String?> playlistId = const Value.absent(),
                Value<String?> remotePlaylistId = const Value.absent(),
                Value<String?> remoteOperation = const Value.absent(),
                Value<String?> remoteSession = const Value.absent(),
                Value<int> added = const Value.absent(),
                Value<int> retained = const Value.absent(),
                Value<int> skipped = const Value.absent(),
                Value<int> duplicates = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistImportJobsCompanion(
                id: id,
                sourceKey: sourceKey,
                spotifyId: spotifyId,
                sourceAccount: sourceAccount,
                name: name,
                status: status,
                options: options,
                updatedAt: updatedAt,
                playlistId: playlistId,
                remotePlaylistId: remotePlaylistId,
                remoteOperation: remoteOperation,
                remoteSession: remoteSession,
                added: added,
                retained: retained,
                skipped: skipped,
                duplicates: duplicates,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String sourceKey,
                Value<String?> spotifyId = const Value.absent(),
                Value<String?> sourceAccount = const Value.absent(),
                required String name,
                required String status,
                required String options,
                required DateTime updatedAt,
                Value<String?> playlistId = const Value.absent(),
                Value<String?> remotePlaylistId = const Value.absent(),
                Value<String?> remoteOperation = const Value.absent(),
                Value<String?> remoteSession = const Value.absent(),
                Value<int> added = const Value.absent(),
                Value<int> retained = const Value.absent(),
                Value<int> skipped = const Value.absent(),
                Value<int> duplicates = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistImportJobsCompanion.insert(
                id: id,
                sourceKey: sourceKey,
                spotifyId: spotifyId,
                sourceAccount: sourceAccount,
                name: name,
                status: status,
                options: options,
                updatedAt: updatedAt,
                playlistId: playlistId,
                remotePlaylistId: remotePlaylistId,
                remoteOperation: remoteOperation,
                remoteSession: remoteSession,
                added: added,
                retained: retained,
                skipped: skipped,
                duplicates: duplicates,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistImportJobsTable, ImportJobRow>(table),
                  $$PlaylistImportJobsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({playlistId = false, playlistImportEntriesRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (playlistImportEntriesRefs) db.playlistImportEntries,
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
                        if (playlistId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.playlistId,
                            referencedTable: $$PlaylistImportJobsTableReferences
                                ._playlistIdTable(db),
                            referencedColumn:
                                $$PlaylistImportJobsTableReferences
                                    ._playlistIdTable(db)
                                    .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (playlistImportEntriesRefs)
                        await $_getPrefetchedData<
                          ImportJobRow,
                          $PlaylistImportJobsTable,
                          ImportEntryRow
                        >(
                          currentTable: table,
                          referencedTable: $$PlaylistImportJobsTableReferences
                              ._playlistImportEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$PlaylistImportJobsTableReferences(
                                db,
                                table,
                                p0,
                              ).playlistImportEntriesRefs,
                          referencedItemsForCurrentItem: (
                            item,
                            referencedItems,
                          ) => referencedItems.where((e) => e.jobId == item.id),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$PlaylistImportJobsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistImportJobsTable,
      ImportJobRow,
      $$PlaylistImportJobsTableFilterComposer,
      $$PlaylistImportJobsTableOrderingComposer,
      $$PlaylistImportJobsTableAnnotationComposer,
      $$PlaylistImportJobsTableCreateCompanionBuilder,
      $$PlaylistImportJobsTableUpdateCompanionBuilder,
      (ImportJobRow, $$PlaylistImportJobsTableReferences),
      ImportJobRow,
      PrefetchHooks Function({bool playlistId, bool playlistImportEntriesRefs})
    >;
typedef $$PlaylistImportEntriesTableCreateCompanionBuilder =
    PlaylistImportEntriesCompanion Function({
      required String jobId,
      required int ordinal,
      required String song,
      required String status,
      Value<String> candidates,
      Value<String?> selected,
      Value<String?> failure,
      Value<int> rowid,
    });
typedef $$PlaylistImportEntriesTableUpdateCompanionBuilder =
    PlaylistImportEntriesCompanion Function({
      Value<String> jobId,
      Value<int> ordinal,
      Value<String> song,
      Value<String> status,
      Value<String> candidates,
      Value<String?> selected,
      Value<String?> failure,
      Value<int> rowid,
    });

final class $$PlaylistImportEntriesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $PlaylistImportEntriesTable,
          ImportEntryRow
        > {
  $$PlaylistImportEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PlaylistImportJobsTable _jobIdTable(_$AppDatabase db) => db
      .playlistImportJobs
      .createAlias('playlist_import_entries__job_id__playlist_import_jobs__id');

  $$PlaylistImportJobsTableProcessedTableManager get jobId {
    final $_column = $_itemColumn<String>('job_id')!;

    final manager = $$PlaylistImportJobsTableTableManager(
      $_db,
      $_db.playlistImportJobs,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_jobIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PlaylistImportEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistImportEntriesTable> {
  $$PlaylistImportEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get ordinal => $composableBuilder(
    column: $table.ordinal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get song => $composableBuilder(
    column: $table.song,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidates => $composableBuilder(
    column: $table.candidates,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get selected => $composableBuilder(
    column: $table.selected,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get failure => $composableBuilder(
    column: $table.failure,
    builder: (column) => ColumnFilters(column),
  );

  $$PlaylistImportJobsTableFilterComposer get jobId {
    final $$PlaylistImportJobsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.playlistImportJobs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistImportJobsTableFilterComposer(
            $db: $db,
            $table: $db.playlistImportJobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistImportEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistImportEntriesTable> {
  $$PlaylistImportEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get ordinal => $composableBuilder(
    column: $table.ordinal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get song => $composableBuilder(
    column: $table.song,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidates => $composableBuilder(
    column: $table.candidates,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get selected => $composableBuilder(
    column: $table.selected,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get failure => $composableBuilder(
    column: $table.failure,
    builder: (column) => ColumnOrderings(column),
  );

  $$PlaylistImportJobsTableOrderingComposer get jobId {
    final $$PlaylistImportJobsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.jobId,
      referencedTable: $db.playlistImportJobs,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistImportJobsTableOrderingComposer(
            $db: $db,
            $table: $db.playlistImportJobs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistImportEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistImportEntriesTable> {
  $$PlaylistImportEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get ordinal =>
      $composableBuilder(column: $table.ordinal, builder: (column) => column);

  GeneratedColumn<String> get song =>
      $composableBuilder(column: $table.song, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get candidates => $composableBuilder(
    column: $table.candidates,
    builder: (column) => column,
  );

  GeneratedColumn<String> get selected =>
      $composableBuilder(column: $table.selected, builder: (column) => column);

  GeneratedColumn<String> get failure =>
      $composableBuilder(column: $table.failure, builder: (column) => column);

  $$PlaylistImportJobsTableAnnotationComposer get jobId {
    final $$PlaylistImportJobsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.jobId,
          referencedTable: $db.playlistImportJobs,
          getReferencedColumn: (t) => t.id,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$PlaylistImportJobsTableAnnotationComposer(
                $db: $db,
                $table: $db.playlistImportJobs,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return composer;
  }
}

class $$PlaylistImportEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistImportEntriesTable,
          ImportEntryRow,
          $$PlaylistImportEntriesTableFilterComposer,
          $$PlaylistImportEntriesTableOrderingComposer,
          $$PlaylistImportEntriesTableAnnotationComposer,
          $$PlaylistImportEntriesTableCreateCompanionBuilder,
          $$PlaylistImportEntriesTableUpdateCompanionBuilder,
          (ImportEntryRow, $$PlaylistImportEntriesTableReferences),
          ImportEntryRow,
          PrefetchHooks Function({bool jobId})
        > {
  $$PlaylistImportEntriesTableTableManager(
    _$AppDatabase db,
    $PlaylistImportEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistImportEntriesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PlaylistImportEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PlaylistImportEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> jobId = const Value.absent(),
                Value<int> ordinal = const Value.absent(),
                Value<String> song = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> candidates = const Value.absent(),
                Value<String?> selected = const Value.absent(),
                Value<String?> failure = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistImportEntriesCompanion(
                jobId: jobId,
                ordinal: ordinal,
                song: song,
                status: status,
                candidates: candidates,
                selected: selected,
                failure: failure,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String jobId,
                required int ordinal,
                required String song,
                required String status,
                Value<String> candidates = const Value.absent(),
                Value<String?> selected = const Value.absent(),
                Value<String?> failure = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistImportEntriesCompanion.insert(
                jobId: jobId,
                ordinal: ordinal,
                song: song,
                status: status,
                candidates: candidates,
                selected: selected,
                failure: failure,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlaylistImportEntriesTable, ImportEntryRow>(
                    table,
                  ),
                  $$PlaylistImportEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({jobId = false}) {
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
                    if (jobId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.jobId,
                        referencedTable: $$PlaylistImportEntriesTableReferences
                            ._jobIdTable(db),
                        referencedColumn: $$PlaylistImportEntriesTableReferences
                            ._jobIdTable(db)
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

typedef $$PlaylistImportEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistImportEntriesTable,
      ImportEntryRow,
      $$PlaylistImportEntriesTableFilterComposer,
      $$PlaylistImportEntriesTableOrderingComposer,
      $$PlaylistImportEntriesTableAnnotationComposer,
      $$PlaylistImportEntriesTableCreateCompanionBuilder,
      $$PlaylistImportEntriesTableUpdateCompanionBuilder,
      (ImportEntryRow, $$PlaylistImportEntriesTableReferences),
      ImportEntryRow,
      PrefetchHooks Function({bool jobId})
    >;
typedef $$PlaylistUnavailableEntriesTableCreateCompanionBuilder =
    PlaylistUnavailableEntriesCompanion Function({
      required String id,
      required String playlistId,
      required int sortOrder,
      required String song,
      required String reason,
      Value<bool> spotify,
      Value<int> rowid,
    });
typedef $$PlaylistUnavailableEntriesTableUpdateCompanionBuilder =
    PlaylistUnavailableEntriesCompanion Function({
      Value<String> id,
      Value<String> playlistId,
      Value<int> sortOrder,
      Value<String> song,
      Value<String> reason,
      Value<bool> spotify,
      Value<int> rowid,
    });

final class $$PlaylistUnavailableEntriesTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $PlaylistUnavailableEntriesTable,
          UnavailablePlaylistRow
        > {
  $$PlaylistUnavailableEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $PlaylistsTable _playlistIdTable(_$AppDatabase db) => db.playlists
      .createAlias('playlist_unavailable_entries__playlist_id__playlists__id');

  $$PlaylistsTableProcessedTableManager get playlistId {
    final $_column = $_itemColumn<String>('playlist_id')!;

    final manager = $$PlaylistsTableTableManager(
      $_db,
      $_db.playlists,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_playlistIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PlaylistUnavailableEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $PlaylistUnavailableEntriesTable> {
  $$PlaylistUnavailableEntriesTableFilterComposer({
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

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get song => $composableBuilder(
    column: $table.song,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get spotify => $composableBuilder(
    column: $table.spotify,
    builder: (column) => ColumnFilters(column),
  );

  $$PlaylistsTableFilterComposer get playlistId {
    final $$PlaylistsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableFilterComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistUnavailableEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $PlaylistUnavailableEntriesTable> {
  $$PlaylistUnavailableEntriesTableOrderingComposer({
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

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get song => $composableBuilder(
    column: $table.song,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reason => $composableBuilder(
    column: $table.reason,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get spotify => $composableBuilder(
    column: $table.spotify,
    builder: (column) => ColumnOrderings(column),
  );

  $$PlaylistsTableOrderingComposer get playlistId {
    final $$PlaylistsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableOrderingComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistUnavailableEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PlaylistUnavailableEntriesTable> {
  $$PlaylistUnavailableEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get song =>
      $composableBuilder(column: $table.song, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<bool> get spotify =>
      $composableBuilder(column: $table.spotify, builder: (column) => column);

  $$PlaylistsTableAnnotationComposer get playlistId {
    final $$PlaylistsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.playlistId,
      referencedTable: $db.playlists,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PlaylistsTableAnnotationComposer(
            $db: $db,
            $table: $db.playlists,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PlaylistUnavailableEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PlaylistUnavailableEntriesTable,
          UnavailablePlaylistRow,
          $$PlaylistUnavailableEntriesTableFilterComposer,
          $$PlaylistUnavailableEntriesTableOrderingComposer,
          $$PlaylistUnavailableEntriesTableAnnotationComposer,
          $$PlaylistUnavailableEntriesTableCreateCompanionBuilder,
          $$PlaylistUnavailableEntriesTableUpdateCompanionBuilder,
          (UnavailablePlaylistRow, $$PlaylistUnavailableEntriesTableReferences),
          UnavailablePlaylistRow,
          PrefetchHooks Function({bool playlistId})
        > {
  $$PlaylistUnavailableEntriesTableTableManager(
    _$AppDatabase db,
    $PlaylistUnavailableEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlaylistUnavailableEntriesTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$PlaylistUnavailableEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$PlaylistUnavailableEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> playlistId = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> song = const Value.absent(),
                Value<String> reason = const Value.absent(),
                Value<bool> spotify = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistUnavailableEntriesCompanion(
                id: id,
                playlistId: playlistId,
                sortOrder: sortOrder,
                song: song,
                reason: reason,
                spotify: spotify,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String playlistId,
                required int sortOrder,
                required String song,
                required String reason,
                Value<bool> spotify = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PlaylistUnavailableEntriesCompanion.insert(
                id: id,
                playlistId: playlistId,
                sortOrder: sortOrder,
                song: song,
                reason: reason,
                spotify: spotify,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $PlaylistUnavailableEntriesTable,
                    UnavailablePlaylistRow
                  >(table),
                  $$PlaylistUnavailableEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({playlistId = false}) {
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
                    if (playlistId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.playlistId,
                        referencedTable:
                            $$PlaylistUnavailableEntriesTableReferences
                                ._playlistIdTable(db),
                        referencedColumn:
                            $$PlaylistUnavailableEntriesTableReferences
                                ._playlistIdTable(db)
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

typedef $$PlaylistUnavailableEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PlaylistUnavailableEntriesTable,
      UnavailablePlaylistRow,
      $$PlaylistUnavailableEntriesTableFilterComposer,
      $$PlaylistUnavailableEntriesTableOrderingComposer,
      $$PlaylistUnavailableEntriesTableAnnotationComposer,
      $$PlaylistUnavailableEntriesTableCreateCompanionBuilder,
      $$PlaylistUnavailableEntriesTableUpdateCompanionBuilder,
      (UnavailablePlaylistRow, $$PlaylistUnavailableEntriesTableReferences),
      UnavailablePlaylistRow,
      PrefetchHooks Function({bool playlistId})
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$UsersTableTableManager get users =>
      $$UsersTableTableManager(_db, _db.users);
  $$MusicSourcesTableTableManager get musicSources =>
      $$MusicSourcesTableTableManager(_db, _db.musicSources);
  $$DriveFoldersTableTableManager get driveFolders =>
      $$DriveFoldersTableTableManager(_db, _db.driveFolders);
  $$ArtistsTableTableManager get artists =>
      $$ArtistsTableTableManager(_db, _db.artists);
  $$AlbumsTableTableManager get albums =>
      $$AlbumsTableTableManager(_db, _db.albums);
  $$GenresTableTableManager get genres =>
      $$GenresTableTableManager(_db, _db.genres);
  $$TracksTableTableManager get tracks =>
      $$TracksTableTableManager(_db, _db.tracks);
  $$TrackSourcesTableTableManager get trackSources =>
      $$TrackSourcesTableTableManager(_db, _db.trackSources);
  $$PlaylistsTableTableManager get playlists =>
      $$PlaylistsTableTableManager(_db, _db.playlists);
  $$PlaylistTracksTableTableManager get playlistTracks =>
      $$PlaylistTracksTableTableManager(_db, _db.playlistTracks);
  $$FavoritesTableTableManager get favorites =>
      $$FavoritesTableTableManager(_db, _db.favorites);
  $$AlbumFavoritesTableTableManager get albumFavorites =>
      $$AlbumFavoritesTableTableManager(_db, _db.albumFavorites);
  $$YouTubeLibraryCollectionsTableTableManager get youTubeLibraryCollections =>
      $$YouTubeLibraryCollectionsTableTableManager(
        _db,
        _db.youTubeLibraryCollections,
      );
  $$RecentlyPlayedTableTableManager get recentlyPlayed =>
      $$RecentlyPlayedTableTableManager(_db, _db.recentlyPlayed);
  $$PlaybackQueueTableTableManager get playbackQueue =>
      $$PlaybackQueueTableTableManager(_db, _db.playbackQueue);
  $$CacheEntriesTableTableManager get cacheEntries =>
      $$CacheEntriesTableTableManager(_db, _db.cacheEntries);
  $$DownloadedCollectionsTableTableManager get downloadedCollections =>
      $$DownloadedCollectionsTableTableManager(_db, _db.downloadedCollections);
  $$SyncRunsTableTableManager get syncRuns =>
      $$SyncRunsTableTableManager(_db, _db.syncRuns);
  $$DiscoveredFilesTableTableManager get discoveredFiles =>
      $$DiscoveredFilesTableTableManager(_db, _db.discoveredFiles);
  $$SyncErrorsTableTableManager get syncErrors =>
      $$SyncErrorsTableTableManager(_db, _db.syncErrors);
  $$ArtworksTableTableManager get artworks =>
      $$ArtworksTableTableManager(_db, _db.artworks);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
  $$PlaybackStatesTableTableManager get playbackStates =>
      $$PlaybackStatesTableTableManager(_db, _db.playbackStates);
  $$LyricsTableTableManager get lyrics =>
      $$LyricsTableTableManager(_db, _db.lyrics);
  $$OnlineLyricsTableTableManager get onlineLyrics =>
      $$OnlineLyricsTableTableManager(_db, _db.onlineLyrics);
  $$LyricLinesTableTableManager get lyricLines =>
      $$LyricLinesTableTableManager(_db, _db.lyricLines);
  $$LyricWordsTableTableManager get lyricWords =>
      $$LyricWordsTableTableManager(_db, _db.lyricWords);
  $$LastFmAccountsTableTableManager get lastFmAccounts =>
      $$LastFmAccountsTableTableManager(_db, _db.lastFmAccounts);
  $$PendingScrobblesTableTableManager get pendingScrobbles =>
      $$PendingScrobblesTableTableManager(_db, _db.pendingScrobbles);
  $$ScrobbleHistoryTableTableManager get scrobbleHistory =>
      $$ScrobbleHistoryTableTableManager(_db, _db.scrobbleHistory);
  $$PendingListenBrainzListensTableTableManager
  get pendingListenBrainzListens =>
      $$PendingListenBrainzListensTableTableManager(
        _db,
        _db.pendingListenBrainzListens,
      );
  $$PlaylistImportJobsTableTableManager get playlistImportJobs =>
      $$PlaylistImportJobsTableTableManager(_db, _db.playlistImportJobs);
  $$PlaylistImportEntriesTableTableManager get playlistImportEntries =>
      $$PlaylistImportEntriesTableTableManager(_db, _db.playlistImportEntries);
  $$PlaylistUnavailableEntriesTableTableManager
  get playlistUnavailableEntries =>
      $$PlaylistUnavailableEntriesTableTableManager(
        _db,
        _db.playlistUnavailableEntries,
      );
}
