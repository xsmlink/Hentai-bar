// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'db.dart';

// ignore_for_file: type=lint
class $SourcesTable extends Sources with TableInfo<$SourcesTable, SourceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SourcesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _versionMeta =
      const VerificationMeta('version');
  @override
  late final GeneratedColumn<String> version = GeneratedColumn<String>(
      'version', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _apiVersionMeta =
      const VerificationMeta('apiVersion');
  @override
  late final GeneratedColumn<int> apiVersion = GeneratedColumn<int>(
      'api_version', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _mediaKindMeta =
      const VerificationMeta('mediaKind');
  @override
  late final GeneratedColumn<String> mediaKind = GeneratedColumn<String>(
      'media_kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _enabledMeta =
      const VerificationMeta('enabled');
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
      'enabled', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("enabled" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _statsMeta = const VerificationMeta('stats');
  @override
  late final GeneratedColumn<String> stats = GeneratedColumn<String>(
      'stats', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _manifestMeta =
      const VerificationMeta('manifest');
  @override
  late final GeneratedColumn<String> manifest = GeneratedColumn<String>(
      'manifest', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _installedAtMeta =
      const VerificationMeta('installedAt');
  @override
  late final GeneratedColumn<int> installedAt = GeneratedColumn<int>(
      'installed_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        version,
        apiVersion,
        mediaKind,
        enabled,
        stats,
        manifest,
        installedAt,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sources';
  @override
  VerificationContext validateIntegrity(Insertable<SourceRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('version')) {
      context.handle(_versionMeta,
          version.isAcceptableOrUnknown(data['version']!, _versionMeta));
    } else if (isInserting) {
      context.missing(_versionMeta);
    }
    if (data.containsKey('api_version')) {
      context.handle(
          _apiVersionMeta,
          apiVersion.isAcceptableOrUnknown(
              data['api_version']!, _apiVersionMeta));
    }
    if (data.containsKey('media_kind')) {
      context.handle(_mediaKindMeta,
          mediaKind.isAcceptableOrUnknown(data['media_kind']!, _mediaKindMeta));
    } else if (isInserting) {
      context.missing(_mediaKindMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(_enabledMeta,
          enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta));
    }
    if (data.containsKey('stats')) {
      context.handle(
          _statsMeta, stats.isAcceptableOrUnknown(data['stats']!, _statsMeta));
    }
    if (data.containsKey('manifest')) {
      context.handle(_manifestMeta,
          manifest.isAcceptableOrUnknown(data['manifest']!, _manifestMeta));
    }
    if (data.containsKey('installed_at')) {
      context.handle(
          _installedAtMeta,
          installedAt.isAcceptableOrUnknown(
              data['installed_at']!, _installedAtMeta));
    } else if (isInserting) {
      context.missing(_installedAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SourceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SourceRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      version: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}version'])!,
      apiVersion: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}api_version'])!,
      mediaKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}media_kind'])!,
      enabled: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}enabled'])!,
      stats: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stats']),
      manifest: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}manifest']),
      installedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}installed_at'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $SourcesTable createAlias(String alias) {
    return $SourcesTable(attachedDatabase, alias);
  }
}

class SourceRow extends DataClass implements Insertable<SourceRow> {
  final String id;
  final String name;

  /// 插件自身版本（semver 字符串，比较交给 `park_protocol`）。
  final String version;

  /// 协议主版本，v1 恒为 1。
  final int apiVersion;

  /// 该源声明支持的媒体类型，逗号连接（manifest 里是数组，9.1 只给一个字段位）。
  final String mediaKind;

  /// 启用/停用（停用不卸载，保留 store 与 Cookie，`SPEC.md` 16 章「插件更新丢数据」）。
  final bool enabled;

  /// 统计信息 JSON（成功次数、平均耗时等），宿主自己解释。
  final String? stats;

  /// 安装时的 manifest 原文，重装/诊断用。
  final String? manifest;
  final int installedAt;
  final int updatedAt;
  const SourceRow(
      {required this.id,
      required this.name,
      required this.version,
      required this.apiVersion,
      required this.mediaKind,
      required this.enabled,
      this.stats,
      this.manifest,
      required this.installedAt,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['version'] = Variable<String>(version);
    map['api_version'] = Variable<int>(apiVersion);
    map['media_kind'] = Variable<String>(mediaKind);
    map['enabled'] = Variable<bool>(enabled);
    if (!nullToAbsent || stats != null) {
      map['stats'] = Variable<String>(stats);
    }
    if (!nullToAbsent || manifest != null) {
      map['manifest'] = Variable<String>(manifest);
    }
    map['installed_at'] = Variable<int>(installedAt);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  SourcesCompanion toCompanion(bool nullToAbsent) {
    return SourcesCompanion(
      id: Value(id),
      name: Value(name),
      version: Value(version),
      apiVersion: Value(apiVersion),
      mediaKind: Value(mediaKind),
      enabled: Value(enabled),
      stats:
          stats == null && nullToAbsent ? const Value.absent() : Value(stats),
      manifest: manifest == null && nullToAbsent
          ? const Value.absent()
          : Value(manifest),
      installedAt: Value(installedAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory SourceRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SourceRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      version: serializer.fromJson<String>(json['version']),
      apiVersion: serializer.fromJson<int>(json['apiVersion']),
      mediaKind: serializer.fromJson<String>(json['mediaKind']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      stats: serializer.fromJson<String?>(json['stats']),
      manifest: serializer.fromJson<String?>(json['manifest']),
      installedAt: serializer.fromJson<int>(json['installedAt']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'version': serializer.toJson<String>(version),
      'apiVersion': serializer.toJson<int>(apiVersion),
      'mediaKind': serializer.toJson<String>(mediaKind),
      'enabled': serializer.toJson<bool>(enabled),
      'stats': serializer.toJson<String?>(stats),
      'manifest': serializer.toJson<String?>(manifest),
      'installedAt': serializer.toJson<int>(installedAt),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  SourceRow copyWith(
          {String? id,
          String? name,
          String? version,
          int? apiVersion,
          String? mediaKind,
          bool? enabled,
          Value<String?> stats = const Value.absent(),
          Value<String?> manifest = const Value.absent(),
          int? installedAt,
          int? updatedAt}) =>
      SourceRow(
        id: id ?? this.id,
        name: name ?? this.name,
        version: version ?? this.version,
        apiVersion: apiVersion ?? this.apiVersion,
        mediaKind: mediaKind ?? this.mediaKind,
        enabled: enabled ?? this.enabled,
        stats: stats.present ? stats.value : this.stats,
        manifest: manifest.present ? manifest.value : this.manifest,
        installedAt: installedAt ?? this.installedAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  SourceRow copyWithCompanion(SourcesCompanion data) {
    return SourceRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      version: data.version.present ? data.version.value : this.version,
      apiVersion:
          data.apiVersion.present ? data.apiVersion.value : this.apiVersion,
      mediaKind: data.mediaKind.present ? data.mediaKind.value : this.mediaKind,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      stats: data.stats.present ? data.stats.value : this.stats,
      manifest: data.manifest.present ? data.manifest.value : this.manifest,
      installedAt:
          data.installedAt.present ? data.installedAt.value : this.installedAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SourceRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('version: $version, ')
          ..write('apiVersion: $apiVersion, ')
          ..write('mediaKind: $mediaKind, ')
          ..write('enabled: $enabled, ')
          ..write('stats: $stats, ')
          ..write('manifest: $manifest, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, version, apiVersion, mediaKind,
      enabled, stats, manifest, installedAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SourceRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.version == this.version &&
          other.apiVersion == this.apiVersion &&
          other.mediaKind == this.mediaKind &&
          other.enabled == this.enabled &&
          other.stats == this.stats &&
          other.manifest == this.manifest &&
          other.installedAt == this.installedAt &&
          other.updatedAt == this.updatedAt);
}

class SourcesCompanion extends UpdateCompanion<SourceRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> version;
  final Value<int> apiVersion;
  final Value<String> mediaKind;
  final Value<bool> enabled;
  final Value<String?> stats;
  final Value<String?> manifest;
  final Value<int> installedAt;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const SourcesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.version = const Value.absent(),
    this.apiVersion = const Value.absent(),
    this.mediaKind = const Value.absent(),
    this.enabled = const Value.absent(),
    this.stats = const Value.absent(),
    this.manifest = const Value.absent(),
    this.installedAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SourcesCompanion.insert({
    required String id,
    required String name,
    required String version,
    this.apiVersion = const Value.absent(),
    required String mediaKind,
    this.enabled = const Value.absent(),
    this.stats = const Value.absent(),
    this.manifest = const Value.absent(),
    required int installedAt,
    required int updatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        version = Value(version),
        mediaKind = Value(mediaKind),
        installedAt = Value(installedAt),
        updatedAt = Value(updatedAt);
  static Insertable<SourceRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? version,
    Expression<int>? apiVersion,
    Expression<String>? mediaKind,
    Expression<bool>? enabled,
    Expression<String>? stats,
    Expression<String>? manifest,
    Expression<int>? installedAt,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (version != null) 'version': version,
      if (apiVersion != null) 'api_version': apiVersion,
      if (mediaKind != null) 'media_kind': mediaKind,
      if (enabled != null) 'enabled': enabled,
      if (stats != null) 'stats': stats,
      if (manifest != null) 'manifest': manifest,
      if (installedAt != null) 'installed_at': installedAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SourcesCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? version,
      Value<int>? apiVersion,
      Value<String>? mediaKind,
      Value<bool>? enabled,
      Value<String?>? stats,
      Value<String?>? manifest,
      Value<int>? installedAt,
      Value<int>? updatedAt,
      Value<int>? rowid}) {
    return SourcesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      version: version ?? this.version,
      apiVersion: apiVersion ?? this.apiVersion,
      mediaKind: mediaKind ?? this.mediaKind,
      enabled: enabled ?? this.enabled,
      stats: stats ?? this.stats,
      manifest: manifest ?? this.manifest,
      installedAt: installedAt ?? this.installedAt,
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
    if (version.present) {
      map['version'] = Variable<String>(version.value);
    }
    if (apiVersion.present) {
      map['api_version'] = Variable<int>(apiVersion.value);
    }
    if (mediaKind.present) {
      map['media_kind'] = Variable<String>(mediaKind.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (stats.present) {
      map['stats'] = Variable<String>(stats.value);
    }
    if (manifest.present) {
      map['manifest'] = Variable<String>(manifest.value);
    }
    if (installedAt.present) {
      map['installed_at'] = Variable<int>(installedAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SourcesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('version: $version, ')
          ..write('apiVersion: $apiVersion, ')
          ..write('mediaKind: $mediaKind, ')
          ..write('enabled: $enabled, ')
          ..write('stats: $stats, ')
          ..write('manifest: $manifest, ')
          ..write('installedAt: $installedAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $WorksTable extends Works with TableInfo<$WorksTable, WorkRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _sourceIdMeta =
      const VerificationMeta('sourceId');
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
      'source_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _remoteIdMeta =
      const VerificationMeta('remoteId');
  @override
  late final GeneratedColumn<String> remoteId = GeneratedColumn<String>(
      'remote_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
      'author', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _coverMeta = const VerificationMeta('cover');
  @override
  late final GeneratedColumn<String> cover = GeneratedColumn<String>(
      'cover', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _summaryMeta =
      const VerificationMeta('summary');
  @override
  late final GeneratedColumn<String> summary = GeneratedColumn<String>(
      'summary', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _mediaKindMeta =
      const VerificationMeta('mediaKind');
  @override
  late final GeneratedColumn<String> mediaKind = GeneratedColumn<String>(
      'media_kind', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _tagsMeta = const VerificationMeta('tags');
  @override
  late final GeneratedColumn<String> tags = GeneratedColumn<String>(
      'tags', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _extraMeta = const VerificationMeta('extra');
  @override
  late final GeneratedColumn<String> extra = GeneratedColumn<String>(
      'extra', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        sourceId,
        remoteId,
        title,
        author,
        cover,
        summary,
        mediaKind,
        tags,
        extra,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'works';
  @override
  VerificationContext validateIntegrity(Insertable<WorkRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('source_id')) {
      context.handle(_sourceIdMeta,
          sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta));
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('remote_id')) {
      context.handle(_remoteIdMeta,
          remoteId.isAcceptableOrUnknown(data['remote_id']!, _remoteIdMeta));
    } else if (isInserting) {
      context.missing(_remoteIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('author')) {
      context.handle(_authorMeta,
          author.isAcceptableOrUnknown(data['author']!, _authorMeta));
    }
    if (data.containsKey('cover')) {
      context.handle(
          _coverMeta, cover.isAcceptableOrUnknown(data['cover']!, _coverMeta));
    }
    if (data.containsKey('summary')) {
      context.handle(_summaryMeta,
          summary.isAcceptableOrUnknown(data['summary']!, _summaryMeta));
    }
    if (data.containsKey('media_kind')) {
      context.handle(_mediaKindMeta,
          mediaKind.isAcceptableOrUnknown(data['media_kind']!, _mediaKindMeta));
    } else if (isInserting) {
      context.missing(_mediaKindMeta);
    }
    if (data.containsKey('tags')) {
      context.handle(
          _tagsMeta, tags.isAcceptableOrUnknown(data['tags']!, _tagsMeta));
    }
    if (data.containsKey('extra')) {
      context.handle(
          _extraMeta, extra.isAcceptableOrUnknown(data['extra']!, _extraMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {sourceId, remoteId},
      ];
  @override
  WorkRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      sourceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_id'])!,
      remoteId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}remote_id'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      author: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}author']),
      cover: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cover']),
      summary: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}summary']),
      mediaKind: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}media_kind'])!,
      tags: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}tags']),
      extra: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}extra']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $WorksTable createAlias(String alias) {
    return $WorksTable(attachedDatabase, alias);
  }
}

class WorkRow extends DataClass implements Insertable<WorkRow> {
  final int id;

  /// 反查 `sources.id`。
  final String sourceId;

  /// 源侧作品 id（字符串，协议里是 `Work.id`）。
  final String remoteId;
  final String title;
  final String? author;
  final String? cover;
  final String? summary;

  /// `comic` | `novel` | `video`（9.2 的 CHECK 约束见 [customConstraints]）。
  final String mediaKind;

  /// 标签（协议 `Work.tags` 的 JSON 数组字符串）。
  ///
  /// 9.2 的 `works` DDL 没有这一列，但 9.1 的 `works_fts` 要索引 `tags`：contentless
  /// 虚表不存原文，重建索引时只能回表取字段，所以 tags 必须有落点。属于 9.3 允许的
  /// 「加可空列」加法，不破坏任何既有语义。
  final String? tags;

  /// 源特有字段原样保留（协议「未知字段一律透传」）。
  final String? extra;

  /// 源侧最后更新时间（毫秒时间戳，由调用方传入，宿主不自己取时间）。
  final int updatedAt;
  const WorkRow(
      {required this.id,
      required this.sourceId,
      required this.remoteId,
      required this.title,
      this.author,
      this.cover,
      this.summary,
      required this.mediaKind,
      this.tags,
      this.extra,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['source_id'] = Variable<String>(sourceId);
    map['remote_id'] = Variable<String>(remoteId);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || author != null) {
      map['author'] = Variable<String>(author);
    }
    if (!nullToAbsent || cover != null) {
      map['cover'] = Variable<String>(cover);
    }
    if (!nullToAbsent || summary != null) {
      map['summary'] = Variable<String>(summary);
    }
    map['media_kind'] = Variable<String>(mediaKind);
    if (!nullToAbsent || tags != null) {
      map['tags'] = Variable<String>(tags);
    }
    if (!nullToAbsent || extra != null) {
      map['extra'] = Variable<String>(extra);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  WorksCompanion toCompanion(bool nullToAbsent) {
    return WorksCompanion(
      id: Value(id),
      sourceId: Value(sourceId),
      remoteId: Value(remoteId),
      title: Value(title),
      author:
          author == null && nullToAbsent ? const Value.absent() : Value(author),
      cover:
          cover == null && nullToAbsent ? const Value.absent() : Value(cover),
      summary: summary == null && nullToAbsent
          ? const Value.absent()
          : Value(summary),
      mediaKind: Value(mediaKind),
      tags: tags == null && nullToAbsent ? const Value.absent() : Value(tags),
      extra:
          extra == null && nullToAbsent ? const Value.absent() : Value(extra),
      updatedAt: Value(updatedAt),
    );
  }

  factory WorkRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkRow(
      id: serializer.fromJson<int>(json['id']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      remoteId: serializer.fromJson<String>(json['remoteId']),
      title: serializer.fromJson<String>(json['title']),
      author: serializer.fromJson<String?>(json['author']),
      cover: serializer.fromJson<String?>(json['cover']),
      summary: serializer.fromJson<String?>(json['summary']),
      mediaKind: serializer.fromJson<String>(json['mediaKind']),
      tags: serializer.fromJson<String?>(json['tags']),
      extra: serializer.fromJson<String?>(json['extra']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'sourceId': serializer.toJson<String>(sourceId),
      'remoteId': serializer.toJson<String>(remoteId),
      'title': serializer.toJson<String>(title),
      'author': serializer.toJson<String?>(author),
      'cover': serializer.toJson<String?>(cover),
      'summary': serializer.toJson<String?>(summary),
      'mediaKind': serializer.toJson<String>(mediaKind),
      'tags': serializer.toJson<String?>(tags),
      'extra': serializer.toJson<String?>(extra),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  WorkRow copyWith(
          {int? id,
          String? sourceId,
          String? remoteId,
          String? title,
          Value<String?> author = const Value.absent(),
          Value<String?> cover = const Value.absent(),
          Value<String?> summary = const Value.absent(),
          String? mediaKind,
          Value<String?> tags = const Value.absent(),
          Value<String?> extra = const Value.absent(),
          int? updatedAt}) =>
      WorkRow(
        id: id ?? this.id,
        sourceId: sourceId ?? this.sourceId,
        remoteId: remoteId ?? this.remoteId,
        title: title ?? this.title,
        author: author.present ? author.value : this.author,
        cover: cover.present ? cover.value : this.cover,
        summary: summary.present ? summary.value : this.summary,
        mediaKind: mediaKind ?? this.mediaKind,
        tags: tags.present ? tags.value : this.tags,
        extra: extra.present ? extra.value : this.extra,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  WorkRow copyWithCompanion(WorksCompanion data) {
    return WorkRow(
      id: data.id.present ? data.id.value : this.id,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      remoteId: data.remoteId.present ? data.remoteId.value : this.remoteId,
      title: data.title.present ? data.title.value : this.title,
      author: data.author.present ? data.author.value : this.author,
      cover: data.cover.present ? data.cover.value : this.cover,
      summary: data.summary.present ? data.summary.value : this.summary,
      mediaKind: data.mediaKind.present ? data.mediaKind.value : this.mediaKind,
      tags: data.tags.present ? data.tags.value : this.tags,
      extra: data.extra.present ? data.extra.value : this.extra,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkRow(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('remoteId: $remoteId, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('cover: $cover, ')
          ..write('summary: $summary, ')
          ..write('mediaKind: $mediaKind, ')
          ..write('tags: $tags, ')
          ..write('extra: $extra, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, sourceId, remoteId, title, author, cover,
      summary, mediaKind, tags, extra, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkRow &&
          other.id == this.id &&
          other.sourceId == this.sourceId &&
          other.remoteId == this.remoteId &&
          other.title == this.title &&
          other.author == this.author &&
          other.cover == this.cover &&
          other.summary == this.summary &&
          other.mediaKind == this.mediaKind &&
          other.tags == this.tags &&
          other.extra == this.extra &&
          other.updatedAt == this.updatedAt);
}

class WorksCompanion extends UpdateCompanion<WorkRow> {
  final Value<int> id;
  final Value<String> sourceId;
  final Value<String> remoteId;
  final Value<String> title;
  final Value<String?> author;
  final Value<String?> cover;
  final Value<String?> summary;
  final Value<String> mediaKind;
  final Value<String?> tags;
  final Value<String?> extra;
  final Value<int> updatedAt;
  const WorksCompanion({
    this.id = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.remoteId = const Value.absent(),
    this.title = const Value.absent(),
    this.author = const Value.absent(),
    this.cover = const Value.absent(),
    this.summary = const Value.absent(),
    this.mediaKind = const Value.absent(),
    this.tags = const Value.absent(),
    this.extra = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  WorksCompanion.insert({
    this.id = const Value.absent(),
    required String sourceId,
    required String remoteId,
    required String title,
    this.author = const Value.absent(),
    this.cover = const Value.absent(),
    this.summary = const Value.absent(),
    required String mediaKind,
    this.tags = const Value.absent(),
    this.extra = const Value.absent(),
    required int updatedAt,
  })  : sourceId = Value(sourceId),
        remoteId = Value(remoteId),
        title = Value(title),
        mediaKind = Value(mediaKind),
        updatedAt = Value(updatedAt);
  static Insertable<WorkRow> custom({
    Expression<int>? id,
    Expression<String>? sourceId,
    Expression<String>? remoteId,
    Expression<String>? title,
    Expression<String>? author,
    Expression<String>? cover,
    Expression<String>? summary,
    Expression<String>? mediaKind,
    Expression<String>? tags,
    Expression<String>? extra,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (sourceId != null) 'source_id': sourceId,
      if (remoteId != null) 'remote_id': remoteId,
      if (title != null) 'title': title,
      if (author != null) 'author': author,
      if (cover != null) 'cover': cover,
      if (summary != null) 'summary': summary,
      if (mediaKind != null) 'media_kind': mediaKind,
      if (tags != null) 'tags': tags,
      if (extra != null) 'extra': extra,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  WorksCompanion copyWith(
      {Value<int>? id,
      Value<String>? sourceId,
      Value<String>? remoteId,
      Value<String>? title,
      Value<String?>? author,
      Value<String?>? cover,
      Value<String?>? summary,
      Value<String>? mediaKind,
      Value<String?>? tags,
      Value<String?>? extra,
      Value<int>? updatedAt}) {
    return WorksCompanion(
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      remoteId: remoteId ?? this.remoteId,
      title: title ?? this.title,
      author: author ?? this.author,
      cover: cover ?? this.cover,
      summary: summary ?? this.summary,
      mediaKind: mediaKind ?? this.mediaKind,
      tags: tags ?? this.tags,
      extra: extra ?? this.extra,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (remoteId.present) {
      map['remote_id'] = Variable<String>(remoteId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (cover.present) {
      map['cover'] = Variable<String>(cover.value);
    }
    if (summary.present) {
      map['summary'] = Variable<String>(summary.value);
    }
    if (mediaKind.present) {
      map['media_kind'] = Variable<String>(mediaKind.value);
    }
    if (tags.present) {
      map['tags'] = Variable<String>(tags.value);
    }
    if (extra.present) {
      map['extra'] = Variable<String>(extra.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorksCompanion(')
          ..write('id: $id, ')
          ..write('sourceId: $sourceId, ')
          ..write('remoteId: $remoteId, ')
          ..write('title: $title, ')
          ..write('author: $author, ')
          ..write('cover: $cover, ')
          ..write('summary: $summary, ')
          ..write('mediaKind: $mediaKind, ')
          ..write('tags: $tags, ')
          ..write('extra: $extra, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $WorkAliasTable extends WorkAlias
    with TableInfo<$WorkAliasTable, WorkAliasRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $WorkAliasTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _canonicalIdMeta =
      const VerificationMeta('canonicalId');
  @override
  late final GeneratedColumn<int> canonicalId = GeneratedColumn<int>(
      'canonical_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _sourceIdMeta =
      const VerificationMeta('sourceId');
  @override
  late final GeneratedColumn<String> sourceId = GeneratedColumn<String>(
      'source_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _workIdMeta = const VerificationMeta('workId');
  @override
  late final GeneratedColumn<int> workId = GeneratedColumn<int>(
      'work_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _scoreMeta = const VerificationMeta('score');
  @override
  late final GeneratedColumn<double> score = GeneratedColumn<double>(
      'score', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(1.0));
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
      'created_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, canonicalId, sourceId, workId, score, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'work_alias';
  @override
  VerificationContext validateIntegrity(Insertable<WorkAliasRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('canonical_id')) {
      context.handle(
          _canonicalIdMeta,
          canonicalId.isAcceptableOrUnknown(
              data['canonical_id']!, _canonicalIdMeta));
    } else if (isInserting) {
      context.missing(_canonicalIdMeta);
    }
    if (data.containsKey('source_id')) {
      context.handle(_sourceIdMeta,
          sourceId.isAcceptableOrUnknown(data['source_id']!, _sourceIdMeta));
    } else if (isInserting) {
      context.missing(_sourceIdMeta);
    }
    if (data.containsKey('work_id')) {
      context.handle(_workIdMeta,
          workId.isAcceptableOrUnknown(data['work_id']!, _workIdMeta));
    } else if (isInserting) {
      context.missing(_workIdMeta);
    }
    if (data.containsKey('score')) {
      context.handle(
          _scoreMeta, score.isAcceptableOrUnknown(data['score']!, _scoreMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  WorkAliasRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return WorkAliasRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      canonicalId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}canonical_id'])!,
      sourceId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source_id'])!,
      workId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}work_id'])!,
      score: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}score'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $WorkAliasTable createAlias(String alias) {
    return $WorkAliasTable(attachedDatabase, alias);
  }
}

class WorkAliasRow extends DataClass implements Insertable<WorkAliasRow> {
  final int id;

  /// 归并后的规范作品：`works.id`。
  final int canonicalId;

  /// 被归并的条目所在源与 `works.id`。
  final String sourceId;
  final int workId;

  /// 归并置信度 0–1（E5 打分结果，宿主解释）。
  final double score;
  final int createdAt;
  const WorkAliasRow(
      {required this.id,
      required this.canonicalId,
      required this.sourceId,
      required this.workId,
      required this.score,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['canonical_id'] = Variable<int>(canonicalId);
    map['source_id'] = Variable<String>(sourceId);
    map['work_id'] = Variable<int>(workId);
    map['score'] = Variable<double>(score);
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  WorkAliasCompanion toCompanion(bool nullToAbsent) {
    return WorkAliasCompanion(
      id: Value(id),
      canonicalId: Value(canonicalId),
      sourceId: Value(sourceId),
      workId: Value(workId),
      score: Value(score),
      createdAt: Value(createdAt),
    );
  }

  factory WorkAliasRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return WorkAliasRow(
      id: serializer.fromJson<int>(json['id']),
      canonicalId: serializer.fromJson<int>(json['canonicalId']),
      sourceId: serializer.fromJson<String>(json['sourceId']),
      workId: serializer.fromJson<int>(json['workId']),
      score: serializer.fromJson<double>(json['score']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'canonicalId': serializer.toJson<int>(canonicalId),
      'sourceId': serializer.toJson<String>(sourceId),
      'workId': serializer.toJson<int>(workId),
      'score': serializer.toJson<double>(score),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  WorkAliasRow copyWith(
          {int? id,
          int? canonicalId,
          String? sourceId,
          int? workId,
          double? score,
          int? createdAt}) =>
      WorkAliasRow(
        id: id ?? this.id,
        canonicalId: canonicalId ?? this.canonicalId,
        sourceId: sourceId ?? this.sourceId,
        workId: workId ?? this.workId,
        score: score ?? this.score,
        createdAt: createdAt ?? this.createdAt,
      );
  WorkAliasRow copyWithCompanion(WorkAliasCompanion data) {
    return WorkAliasRow(
      id: data.id.present ? data.id.value : this.id,
      canonicalId:
          data.canonicalId.present ? data.canonicalId.value : this.canonicalId,
      sourceId: data.sourceId.present ? data.sourceId.value : this.sourceId,
      workId: data.workId.present ? data.workId.value : this.workId,
      score: data.score.present ? data.score.value : this.score,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('WorkAliasRow(')
          ..write('id: $id, ')
          ..write('canonicalId: $canonicalId, ')
          ..write('sourceId: $sourceId, ')
          ..write('workId: $workId, ')
          ..write('score: $score, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, canonicalId, sourceId, workId, score, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is WorkAliasRow &&
          other.id == this.id &&
          other.canonicalId == this.canonicalId &&
          other.sourceId == this.sourceId &&
          other.workId == this.workId &&
          other.score == this.score &&
          other.createdAt == this.createdAt);
}

class WorkAliasCompanion extends UpdateCompanion<WorkAliasRow> {
  final Value<int> id;
  final Value<int> canonicalId;
  final Value<String> sourceId;
  final Value<int> workId;
  final Value<double> score;
  final Value<int> createdAt;
  const WorkAliasCompanion({
    this.id = const Value.absent(),
    this.canonicalId = const Value.absent(),
    this.sourceId = const Value.absent(),
    this.workId = const Value.absent(),
    this.score = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  WorkAliasCompanion.insert({
    this.id = const Value.absent(),
    required int canonicalId,
    required String sourceId,
    required int workId,
    this.score = const Value.absent(),
    required int createdAt,
  })  : canonicalId = Value(canonicalId),
        sourceId = Value(sourceId),
        workId = Value(workId),
        createdAt = Value(createdAt);
  static Insertable<WorkAliasRow> custom({
    Expression<int>? id,
    Expression<int>? canonicalId,
    Expression<String>? sourceId,
    Expression<int>? workId,
    Expression<double>? score,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (canonicalId != null) 'canonical_id': canonicalId,
      if (sourceId != null) 'source_id': sourceId,
      if (workId != null) 'work_id': workId,
      if (score != null) 'score': score,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  WorkAliasCompanion copyWith(
      {Value<int>? id,
      Value<int>? canonicalId,
      Value<String>? sourceId,
      Value<int>? workId,
      Value<double>? score,
      Value<int>? createdAt}) {
    return WorkAliasCompanion(
      id: id ?? this.id,
      canonicalId: canonicalId ?? this.canonicalId,
      sourceId: sourceId ?? this.sourceId,
      workId: workId ?? this.workId,
      score: score ?? this.score,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (canonicalId.present) {
      map['canonical_id'] = Variable<int>(canonicalId.value);
    }
    if (sourceId.present) {
      map['source_id'] = Variable<String>(sourceId.value);
    }
    if (workId.present) {
      map['work_id'] = Variable<int>(workId.value);
    }
    if (score.present) {
      map['score'] = Variable<double>(score.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('WorkAliasCompanion(')
          ..write('id: $id, ')
          ..write('canonicalId: $canonicalId, ')
          ..write('sourceId: $sourceId, ')
          ..write('workId: $workId, ')
          ..write('score: $score, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $ChaptersTable extends Chapters
    with TableInfo<$ChaptersTable, ChapterRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChaptersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _workIdMeta = const VerificationMeta('workId');
  @override
  late final GeneratedColumn<int> workId = GeneratedColumn<int>(
      'work_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _remoteIdMeta =
      const VerificationMeta('remoteId');
  @override
  late final GeneratedColumn<String> remoteId = GeneratedColumn<String>(
      'remote_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _indexMeta = const VerificationMeta('index');
  @override
  late final GeneratedColumn<int> index = GeneratedColumn<int>(
      'index', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _groupMeta = const VerificationMeta('group');
  @override
  late final GeneratedColumn<String> group = GeneratedColumn<String>(
      'group', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _countMeta = const VerificationMeta('count');
  @override
  late final GeneratedColumn<int> count = GeneratedColumn<int>(
      'count', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, workId, remoteId, index, title, group, count, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'chapters';
  @override
  VerificationContext validateIntegrity(Insertable<ChapterRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('work_id')) {
      context.handle(_workIdMeta,
          workId.isAcceptableOrUnknown(data['work_id']!, _workIdMeta));
    } else if (isInserting) {
      context.missing(_workIdMeta);
    }
    if (data.containsKey('remote_id')) {
      context.handle(_remoteIdMeta,
          remoteId.isAcceptableOrUnknown(data['remote_id']!, _remoteIdMeta));
    } else if (isInserting) {
      context.missing(_remoteIdMeta);
    }
    if (data.containsKey('index')) {
      context.handle(
          _indexMeta, index.isAcceptableOrUnknown(data['index']!, _indexMeta));
    } else if (isInserting) {
      context.missing(_indexMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('group')) {
      context.handle(
          _groupMeta, group.isAcceptableOrUnknown(data['group']!, _groupMeta));
    }
    if (data.containsKey('count')) {
      context.handle(
          _countMeta, count.isAcceptableOrUnknown(data['count']!, _countMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
        {workId, remoteId},
      ];
  @override
  ChapterRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ChapterRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      workId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}work_id'])!,
      remoteId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}remote_id'])!,
      index: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}index'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      group: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}group']),
      count: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}count']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $ChaptersTable createAlias(String alias) {
    return $ChaptersTable(attachedDatabase, alias);
  }
}

class ChapterRow extends DataClass implements Insertable<ChapterRow> {
  final int id;
  final int workId;

  /// 源侧章节 id（协议 `Chapter.id`）。
  final String remoteId;

  /// 章节序号，0 起（协议 `Chapter.index`）。
  final int index;
  final String title;

  /// 分组名（`Chapter.group`，可空）。
  final String? group;

  /// 该章条目数（漫画页数 / 视频分片数，`Chapter.count`，可空）。
  final int? count;
  final int updatedAt;
  const ChapterRow(
      {required this.id,
      required this.workId,
      required this.remoteId,
      required this.index,
      required this.title,
      this.group,
      this.count,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['work_id'] = Variable<int>(workId);
    map['remote_id'] = Variable<String>(remoteId);
    map['index'] = Variable<int>(index);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || group != null) {
      map['group'] = Variable<String>(group);
    }
    if (!nullToAbsent || count != null) {
      map['count'] = Variable<int>(count);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ChaptersCompanion toCompanion(bool nullToAbsent) {
    return ChaptersCompanion(
      id: Value(id),
      workId: Value(workId),
      remoteId: Value(remoteId),
      index: Value(index),
      title: Value(title),
      group:
          group == null && nullToAbsent ? const Value.absent() : Value(group),
      count:
          count == null && nullToAbsent ? const Value.absent() : Value(count),
      updatedAt: Value(updatedAt),
    );
  }

  factory ChapterRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ChapterRow(
      id: serializer.fromJson<int>(json['id']),
      workId: serializer.fromJson<int>(json['workId']),
      remoteId: serializer.fromJson<String>(json['remoteId']),
      index: serializer.fromJson<int>(json['index']),
      title: serializer.fromJson<String>(json['title']),
      group: serializer.fromJson<String?>(json['group']),
      count: serializer.fromJson<int?>(json['count']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'workId': serializer.toJson<int>(workId),
      'remoteId': serializer.toJson<String>(remoteId),
      'index': serializer.toJson<int>(index),
      'title': serializer.toJson<String>(title),
      'group': serializer.toJson<String?>(group),
      'count': serializer.toJson<int?>(count),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ChapterRow copyWith(
          {int? id,
          int? workId,
          String? remoteId,
          int? index,
          String? title,
          Value<String?> group = const Value.absent(),
          Value<int?> count = const Value.absent(),
          int? updatedAt}) =>
      ChapterRow(
        id: id ?? this.id,
        workId: workId ?? this.workId,
        remoteId: remoteId ?? this.remoteId,
        index: index ?? this.index,
        title: title ?? this.title,
        group: group.present ? group.value : this.group,
        count: count.present ? count.value : this.count,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  ChapterRow copyWithCompanion(ChaptersCompanion data) {
    return ChapterRow(
      id: data.id.present ? data.id.value : this.id,
      workId: data.workId.present ? data.workId.value : this.workId,
      remoteId: data.remoteId.present ? data.remoteId.value : this.remoteId,
      index: data.index.present ? data.index.value : this.index,
      title: data.title.present ? data.title.value : this.title,
      group: data.group.present ? data.group.value : this.group,
      count: data.count.present ? data.count.value : this.count,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ChapterRow(')
          ..write('id: $id, ')
          ..write('workId: $workId, ')
          ..write('remoteId: $remoteId, ')
          ..write('index: $index, ')
          ..write('title: $title, ')
          ..write('group: $group, ')
          ..write('count: $count, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, workId, remoteId, index, title, group, count, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ChapterRow &&
          other.id == this.id &&
          other.workId == this.workId &&
          other.remoteId == this.remoteId &&
          other.index == this.index &&
          other.title == this.title &&
          other.group == this.group &&
          other.count == this.count &&
          other.updatedAt == this.updatedAt);
}

class ChaptersCompanion extends UpdateCompanion<ChapterRow> {
  final Value<int> id;
  final Value<int> workId;
  final Value<String> remoteId;
  final Value<int> index;
  final Value<String> title;
  final Value<String?> group;
  final Value<int?> count;
  final Value<int> updatedAt;
  const ChaptersCompanion({
    this.id = const Value.absent(),
    this.workId = const Value.absent(),
    this.remoteId = const Value.absent(),
    this.index = const Value.absent(),
    this.title = const Value.absent(),
    this.group = const Value.absent(),
    this.count = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  ChaptersCompanion.insert({
    this.id = const Value.absent(),
    required int workId,
    required String remoteId,
    required int index,
    required String title,
    this.group = const Value.absent(),
    this.count = const Value.absent(),
    required int updatedAt,
  })  : workId = Value(workId),
        remoteId = Value(remoteId),
        index = Value(index),
        title = Value(title),
        updatedAt = Value(updatedAt);
  static Insertable<ChapterRow> custom({
    Expression<int>? id,
    Expression<int>? workId,
    Expression<String>? remoteId,
    Expression<int>? index,
    Expression<String>? title,
    Expression<String>? group,
    Expression<int>? count,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (workId != null) 'work_id': workId,
      if (remoteId != null) 'remote_id': remoteId,
      if (index != null) 'index': index,
      if (title != null) 'title': title,
      if (group != null) 'group': group,
      if (count != null) 'count': count,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  ChaptersCompanion copyWith(
      {Value<int>? id,
      Value<int>? workId,
      Value<String>? remoteId,
      Value<int>? index,
      Value<String>? title,
      Value<String?>? group,
      Value<int?>? count,
      Value<int>? updatedAt}) {
    return ChaptersCompanion(
      id: id ?? this.id,
      workId: workId ?? this.workId,
      remoteId: remoteId ?? this.remoteId,
      index: index ?? this.index,
      title: title ?? this.title,
      group: group ?? this.group,
      count: count ?? this.count,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (workId.present) {
      map['work_id'] = Variable<int>(workId.value);
    }
    if (remoteId.present) {
      map['remote_id'] = Variable<String>(remoteId.value);
    }
    if (index.present) {
      map['index'] = Variable<int>(index.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (group.present) {
      map['group'] = Variable<String>(group.value);
    }
    if (count.present) {
      map['count'] = Variable<int>(count.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChaptersCompanion(')
          ..write('id: $id, ')
          ..write('workId: $workId, ')
          ..write('remoteId: $remoteId, ')
          ..write('index: $index, ')
          ..write('title: $title, ')
          ..write('group: $group, ')
          ..write('count: $count, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $ProgressTable extends Progress
    with TableInfo<$ProgressTable, ProgressRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProgressTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _workIdMeta = const VerificationMeta('workId');
  @override
  late final GeneratedColumn<int> workId = GeneratedColumn<int>(
      'work_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _chapterIdMeta =
      const VerificationMeta('chapterId');
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
      'chapter_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _chapterRemoteIdMeta =
      const VerificationMeta('chapterRemoteId');
  @override
  late final GeneratedColumn<String> chapterRemoteId = GeneratedColumn<String>(
      'chapter_remote_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _charOffsetMeta =
      const VerificationMeta('charOffset');
  @override
  late final GeneratedColumn<int> charOffset = GeneratedColumn<int>(
      'char_offset', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _pageMeta = const VerificationMeta('page');
  @override
  late final GeneratedColumn<int> page = GeneratedColumn<int>(
      'page', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _positionSecMeta =
      const VerificationMeta('positionSec');
  @override
  late final GeneratedColumn<int> positionSec = GeneratedColumn<int>(
      'position_sec', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        workId,
        chapterId,
        chapterRemoteId,
        charOffset,
        page,
        positionSec,
        updatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'progress';
  @override
  VerificationContext validateIntegrity(Insertable<ProgressRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('work_id')) {
      context.handle(_workIdMeta,
          workId.isAcceptableOrUnknown(data['work_id']!, _workIdMeta));
    }
    if (data.containsKey('chapter_id')) {
      context.handle(_chapterIdMeta,
          chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta));
    }
    if (data.containsKey('chapter_remote_id')) {
      context.handle(
          _chapterRemoteIdMeta,
          chapterRemoteId.isAcceptableOrUnknown(
              data['chapter_remote_id']!, _chapterRemoteIdMeta));
    }
    if (data.containsKey('char_offset')) {
      context.handle(
          _charOffsetMeta,
          charOffset.isAcceptableOrUnknown(
              data['char_offset']!, _charOffsetMeta));
    }
    if (data.containsKey('page')) {
      context.handle(
          _pageMeta, page.isAcceptableOrUnknown(data['page']!, _pageMeta));
    }
    if (data.containsKey('position_sec')) {
      context.handle(
          _positionSecMeta,
          positionSec.isAcceptableOrUnknown(
              data['position_sec']!, _positionSecMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {workId};
  @override
  ProgressRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProgressRow(
      workId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}work_id'])!,
      chapterId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}chapter_id']),
      chapterRemoteId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}chapter_remote_id']),
      charOffset: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}char_offset']),
      page: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}page']),
      positionSec: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}position_sec']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $ProgressTable createAlias(String alias) {
    return $ProgressTable(attachedDatabase, alias);
  }
}

class ProgressRow extends DataClass implements Insertable<ProgressRow> {
  final int workId;
  final int? chapterId;

  /// 章节的源侧 id，用于换源/重装后仍能定位（9.3「进度绝不允许丢」）。
  final String? chapterRemoteId;
  final int? charOffset;
  final int? page;
  final int? positionSec;
  final int updatedAt;
  const ProgressRow(
      {required this.workId,
      this.chapterId,
      this.chapterRemoteId,
      this.charOffset,
      this.page,
      this.positionSec,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['work_id'] = Variable<int>(workId);
    if (!nullToAbsent || chapterId != null) {
      map['chapter_id'] = Variable<int>(chapterId);
    }
    if (!nullToAbsent || chapterRemoteId != null) {
      map['chapter_remote_id'] = Variable<String>(chapterRemoteId);
    }
    if (!nullToAbsent || charOffset != null) {
      map['char_offset'] = Variable<int>(charOffset);
    }
    if (!nullToAbsent || page != null) {
      map['page'] = Variable<int>(page);
    }
    if (!nullToAbsent || positionSec != null) {
      map['position_sec'] = Variable<int>(positionSec);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  ProgressCompanion toCompanion(bool nullToAbsent) {
    return ProgressCompanion(
      workId: Value(workId),
      chapterId: chapterId == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterId),
      chapterRemoteId: chapterRemoteId == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterRemoteId),
      charOffset: charOffset == null && nullToAbsent
          ? const Value.absent()
          : Value(charOffset),
      page: page == null && nullToAbsent ? const Value.absent() : Value(page),
      positionSec: positionSec == null && nullToAbsent
          ? const Value.absent()
          : Value(positionSec),
      updatedAt: Value(updatedAt),
    );
  }

  factory ProgressRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProgressRow(
      workId: serializer.fromJson<int>(json['workId']),
      chapterId: serializer.fromJson<int?>(json['chapterId']),
      chapterRemoteId: serializer.fromJson<String?>(json['chapterRemoteId']),
      charOffset: serializer.fromJson<int?>(json['charOffset']),
      page: serializer.fromJson<int?>(json['page']),
      positionSec: serializer.fromJson<int?>(json['positionSec']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'workId': serializer.toJson<int>(workId),
      'chapterId': serializer.toJson<int?>(chapterId),
      'chapterRemoteId': serializer.toJson<String?>(chapterRemoteId),
      'charOffset': serializer.toJson<int?>(charOffset),
      'page': serializer.toJson<int?>(page),
      'positionSec': serializer.toJson<int?>(positionSec),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  ProgressRow copyWith(
          {int? workId,
          Value<int?> chapterId = const Value.absent(),
          Value<String?> chapterRemoteId = const Value.absent(),
          Value<int?> charOffset = const Value.absent(),
          Value<int?> page = const Value.absent(),
          Value<int?> positionSec = const Value.absent(),
          int? updatedAt}) =>
      ProgressRow(
        workId: workId ?? this.workId,
        chapterId: chapterId.present ? chapterId.value : this.chapterId,
        chapterRemoteId: chapterRemoteId.present
            ? chapterRemoteId.value
            : this.chapterRemoteId,
        charOffset: charOffset.present ? charOffset.value : this.charOffset,
        page: page.present ? page.value : this.page,
        positionSec: positionSec.present ? positionSec.value : this.positionSec,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  ProgressRow copyWithCompanion(ProgressCompanion data) {
    return ProgressRow(
      workId: data.workId.present ? data.workId.value : this.workId,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      chapterRemoteId: data.chapterRemoteId.present
          ? data.chapterRemoteId.value
          : this.chapterRemoteId,
      charOffset:
          data.charOffset.present ? data.charOffset.value : this.charOffset,
      page: data.page.present ? data.page.value : this.page,
      positionSec:
          data.positionSec.present ? data.positionSec.value : this.positionSec,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProgressRow(')
          ..write('workId: $workId, ')
          ..write('chapterId: $chapterId, ')
          ..write('chapterRemoteId: $chapterRemoteId, ')
          ..write('charOffset: $charOffset, ')
          ..write('page: $page, ')
          ..write('positionSec: $positionSec, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(workId, chapterId, chapterRemoteId,
      charOffset, page, positionSec, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProgressRow &&
          other.workId == this.workId &&
          other.chapterId == this.chapterId &&
          other.chapterRemoteId == this.chapterRemoteId &&
          other.charOffset == this.charOffset &&
          other.page == this.page &&
          other.positionSec == this.positionSec &&
          other.updatedAt == this.updatedAt);
}

class ProgressCompanion extends UpdateCompanion<ProgressRow> {
  final Value<int> workId;
  final Value<int?> chapterId;
  final Value<String?> chapterRemoteId;
  final Value<int?> charOffset;
  final Value<int?> page;
  final Value<int?> positionSec;
  final Value<int> updatedAt;
  const ProgressCompanion({
    this.workId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.chapterRemoteId = const Value.absent(),
    this.charOffset = const Value.absent(),
    this.page = const Value.absent(),
    this.positionSec = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  ProgressCompanion.insert({
    this.workId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.chapterRemoteId = const Value.absent(),
    this.charOffset = const Value.absent(),
    this.page = const Value.absent(),
    this.positionSec = const Value.absent(),
    required int updatedAt,
  }) : updatedAt = Value(updatedAt);
  static Insertable<ProgressRow> custom({
    Expression<int>? workId,
    Expression<int>? chapterId,
    Expression<String>? chapterRemoteId,
    Expression<int>? charOffset,
    Expression<int>? page,
    Expression<int>? positionSec,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (workId != null) 'work_id': workId,
      if (chapterId != null) 'chapter_id': chapterId,
      if (chapterRemoteId != null) 'chapter_remote_id': chapterRemoteId,
      if (charOffset != null) 'char_offset': charOffset,
      if (page != null) 'page': page,
      if (positionSec != null) 'position_sec': positionSec,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  ProgressCompanion copyWith(
      {Value<int>? workId,
      Value<int?>? chapterId,
      Value<String?>? chapterRemoteId,
      Value<int?>? charOffset,
      Value<int?>? page,
      Value<int?>? positionSec,
      Value<int>? updatedAt}) {
    return ProgressCompanion(
      workId: workId ?? this.workId,
      chapterId: chapterId ?? this.chapterId,
      chapterRemoteId: chapterRemoteId ?? this.chapterRemoteId,
      charOffset: charOffset ?? this.charOffset,
      page: page ?? this.page,
      positionSec: positionSec ?? this.positionSec,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (workId.present) {
      map['work_id'] = Variable<int>(workId.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (chapterRemoteId.present) {
      map['chapter_remote_id'] = Variable<String>(chapterRemoteId.value);
    }
    if (charOffset.present) {
      map['char_offset'] = Variable<int>(charOffset.value);
    }
    if (page.present) {
      map['page'] = Variable<int>(page.value);
    }
    if (positionSec.present) {
      map['position_sec'] = Variable<int>(positionSec.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProgressCompanion(')
          ..write('workId: $workId, ')
          ..write('chapterId: $chapterId, ')
          ..write('chapterRemoteId: $chapterRemoteId, ')
          ..write('charOffset: $charOffset, ')
          ..write('page: $page, ')
          ..write('positionSec: $positionSec, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $FavoritesTable extends Favorites
    with TableInfo<$FavoritesTable, FavoriteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _workIdMeta = const VerificationMeta('workId');
  @override
  late final GeneratedColumn<int> workId = GeneratedColumn<int>(
      'work_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _groupIdMeta =
      const VerificationMeta('groupId');
  @override
  late final GeneratedColumn<String> groupId = GeneratedColumn<String>(
      'group_id', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
      'created_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [workId, groupId, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'favorites';
  @override
  VerificationContext validateIntegrity(Insertable<FavoriteRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('work_id')) {
      context.handle(_workIdMeta,
          workId.isAcceptableOrUnknown(data['work_id']!, _workIdMeta));
    }
    if (data.containsKey('group_id')) {
      context.handle(_groupIdMeta,
          groupId.isAcceptableOrUnknown(data['group_id']!, _groupIdMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {workId};
  @override
  FavoriteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FavoriteRow(
      workId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}work_id'])!,
      groupId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}group_id']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $FavoritesTable createAlias(String alias) {
    return $FavoritesTable(attachedDatabase, alias);
  }
}

class FavoriteRow extends DataClass implements Insertable<FavoriteRow> {
  final int workId;

  /// 收藏分组（UI 分组用，可空 = 默认分组）。
  final String? groupId;
  final int createdAt;
  const FavoriteRow(
      {required this.workId, this.groupId, required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['work_id'] = Variable<int>(workId);
    if (!nullToAbsent || groupId != null) {
      map['group_id'] = Variable<String>(groupId);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  FavoritesCompanion toCompanion(bool nullToAbsent) {
    return FavoritesCompanion(
      workId: Value(workId),
      groupId: groupId == null && nullToAbsent
          ? const Value.absent()
          : Value(groupId),
      createdAt: Value(createdAt),
    );
  }

  factory FavoriteRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FavoriteRow(
      workId: serializer.fromJson<int>(json['workId']),
      groupId: serializer.fromJson<String?>(json['groupId']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'workId': serializer.toJson<int>(workId),
      'groupId': serializer.toJson<String?>(groupId),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  FavoriteRow copyWith(
          {int? workId,
          Value<String?> groupId = const Value.absent(),
          int? createdAt}) =>
      FavoriteRow(
        workId: workId ?? this.workId,
        groupId: groupId.present ? groupId.value : this.groupId,
        createdAt: createdAt ?? this.createdAt,
      );
  FavoriteRow copyWithCompanion(FavoritesCompanion data) {
    return FavoriteRow(
      workId: data.workId.present ? data.workId.value : this.workId,
      groupId: data.groupId.present ? data.groupId.value : this.groupId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FavoriteRow(')
          ..write('workId: $workId, ')
          ..write('groupId: $groupId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(workId, groupId, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FavoriteRow &&
          other.workId == this.workId &&
          other.groupId == this.groupId &&
          other.createdAt == this.createdAt);
}

class FavoritesCompanion extends UpdateCompanion<FavoriteRow> {
  final Value<int> workId;
  final Value<String?> groupId;
  final Value<int> createdAt;
  const FavoritesCompanion({
    this.workId = const Value.absent(),
    this.groupId = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  FavoritesCompanion.insert({
    this.workId = const Value.absent(),
    this.groupId = const Value.absent(),
    required int createdAt,
  }) : createdAt = Value(createdAt);
  static Insertable<FavoriteRow> custom({
    Expression<int>? workId,
    Expression<String>? groupId,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (workId != null) 'work_id': workId,
      if (groupId != null) 'group_id': groupId,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  FavoritesCompanion copyWith(
      {Value<int>? workId, Value<String?>? groupId, Value<int>? createdAt}) {
    return FavoritesCompanion(
      workId: workId ?? this.workId,
      groupId: groupId ?? this.groupId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (workId.present) {
      map['work_id'] = Variable<int>(workId.value);
    }
    if (groupId.present) {
      map['group_id'] = Variable<String>(groupId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FavoritesCompanion(')
          ..write('workId: $workId, ')
          ..write('groupId: $groupId, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads
    with TableInfo<$DownloadsTable, DownloadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _workIdMeta = const VerificationMeta('workId');
  @override
  late final GeneratedColumn<int> workId = GeneratedColumn<int>(
      'work_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _chapterIdMeta =
      const VerificationMeta('chapterId');
  @override
  late final GeneratedColumn<int> chapterId = GeneratedColumn<int>(
      'chapter_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _stateMeta = const VerificationMeta('state');
  @override
  late final GeneratedColumn<String> state = GeneratedColumn<String>(
      'state', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _bytesMeta = const VerificationMeta('bytes');
  @override
  late final GeneratedColumn<int> bytes = GeneratedColumn<int>(
      'bytes', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
      'path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _errorMeta = const VerificationMeta('error');
  @override
  late final GeneratedColumn<String> error = GeneratedColumn<String>(
      'error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, workId, chapterId, state, bytes, path, error, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(Insertable<DownloadRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('work_id')) {
      context.handle(_workIdMeta,
          workId.isAcceptableOrUnknown(data['work_id']!, _workIdMeta));
    } else if (isInserting) {
      context.missing(_workIdMeta);
    }
    if (data.containsKey('chapter_id')) {
      context.handle(_chapterIdMeta,
          chapterId.isAcceptableOrUnknown(data['chapter_id']!, _chapterIdMeta));
    }
    if (data.containsKey('state')) {
      context.handle(
          _stateMeta, state.isAcceptableOrUnknown(data['state']!, _stateMeta));
    } else if (isInserting) {
      context.missing(_stateMeta);
    }
    if (data.containsKey('bytes')) {
      context.handle(
          _bytesMeta, bytes.isAcceptableOrUnknown(data['bytes']!, _bytesMeta));
    }
    if (data.containsKey('path')) {
      context.handle(
          _pathMeta, path.isAcceptableOrUnknown(data['path']!, _pathMeta));
    }
    if (data.containsKey('error')) {
      context.handle(
          _errorMeta, error.isAcceptableOrUnknown(data['error']!, _errorMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  DownloadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      workId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}work_id'])!,
      chapterId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}chapter_id']),
      state: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}state'])!,
      bytes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}bytes'])!,
      path: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}path']),
      error: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}error']),
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }
}

class DownloadRow extends DataClass implements Insertable<DownloadRow> {
  final int id;
  final int workId;
  final int? chapterId;

  /// `queued` | `running` | `paused` | `done` | `failed`（宿主解释，9.2 无 CHECK）。
  final String state;
  final int bytes;

  /// 落盘路径（内部缓存目录，SAF 相关见 16 章）。
  final String? path;

  /// 失败原因（错误码或文本）。
  final String? error;
  final int updatedAt;
  const DownloadRow(
      {required this.id,
      required this.workId,
      this.chapterId,
      required this.state,
      required this.bytes,
      this.path,
      this.error,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['work_id'] = Variable<int>(workId);
    if (!nullToAbsent || chapterId != null) {
      map['chapter_id'] = Variable<int>(chapterId);
    }
    map['state'] = Variable<String>(state);
    map['bytes'] = Variable<int>(bytes);
    if (!nullToAbsent || path != null) {
      map['path'] = Variable<String>(path);
    }
    if (!nullToAbsent || error != null) {
      map['error'] = Variable<String>(error);
    }
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      id: Value(id),
      workId: Value(workId),
      chapterId: chapterId == null && nullToAbsent
          ? const Value.absent()
          : Value(chapterId),
      state: Value(state),
      bytes: Value(bytes),
      path: path == null && nullToAbsent ? const Value.absent() : Value(path),
      error:
          error == null && nullToAbsent ? const Value.absent() : Value(error),
      updatedAt: Value(updatedAt),
    );
  }

  factory DownloadRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadRow(
      id: serializer.fromJson<int>(json['id']),
      workId: serializer.fromJson<int>(json['workId']),
      chapterId: serializer.fromJson<int?>(json['chapterId']),
      state: serializer.fromJson<String>(json['state']),
      bytes: serializer.fromJson<int>(json['bytes']),
      path: serializer.fromJson<String?>(json['path']),
      error: serializer.fromJson<String?>(json['error']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'workId': serializer.toJson<int>(workId),
      'chapterId': serializer.toJson<int?>(chapterId),
      'state': serializer.toJson<String>(state),
      'bytes': serializer.toJson<int>(bytes),
      'path': serializer.toJson<String?>(path),
      'error': serializer.toJson<String?>(error),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  DownloadRow copyWith(
          {int? id,
          int? workId,
          Value<int?> chapterId = const Value.absent(),
          String? state,
          int? bytes,
          Value<String?> path = const Value.absent(),
          Value<String?> error = const Value.absent(),
          int? updatedAt}) =>
      DownloadRow(
        id: id ?? this.id,
        workId: workId ?? this.workId,
        chapterId: chapterId.present ? chapterId.value : this.chapterId,
        state: state ?? this.state,
        bytes: bytes ?? this.bytes,
        path: path.present ? path.value : this.path,
        error: error.present ? error.value : this.error,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  DownloadRow copyWithCompanion(DownloadsCompanion data) {
    return DownloadRow(
      id: data.id.present ? data.id.value : this.id,
      workId: data.workId.present ? data.workId.value : this.workId,
      chapterId: data.chapterId.present ? data.chapterId.value : this.chapterId,
      state: data.state.present ? data.state.value : this.state,
      bytes: data.bytes.present ? data.bytes.value : this.bytes,
      path: data.path.present ? data.path.value : this.path,
      error: data.error.present ? data.error.value : this.error,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRow(')
          ..write('id: $id, ')
          ..write('workId: $workId, ')
          ..write('chapterId: $chapterId, ')
          ..write('state: $state, ')
          ..write('bytes: $bytes, ')
          ..write('path: $path, ')
          ..write('error: $error, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, workId, chapterId, state, bytes, path, error, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadRow &&
          other.id == this.id &&
          other.workId == this.workId &&
          other.chapterId == this.chapterId &&
          other.state == this.state &&
          other.bytes == this.bytes &&
          other.path == this.path &&
          other.error == this.error &&
          other.updatedAt == this.updatedAt);
}

class DownloadsCompanion extends UpdateCompanion<DownloadRow> {
  final Value<int> id;
  final Value<int> workId;
  final Value<int?> chapterId;
  final Value<String> state;
  final Value<int> bytes;
  final Value<String?> path;
  final Value<String?> error;
  final Value<int> updatedAt;
  const DownloadsCompanion({
    this.id = const Value.absent(),
    this.workId = const Value.absent(),
    this.chapterId = const Value.absent(),
    this.state = const Value.absent(),
    this.bytes = const Value.absent(),
    this.path = const Value.absent(),
    this.error = const Value.absent(),
    this.updatedAt = const Value.absent(),
  });
  DownloadsCompanion.insert({
    this.id = const Value.absent(),
    required int workId,
    this.chapterId = const Value.absent(),
    required String state,
    this.bytes = const Value.absent(),
    this.path = const Value.absent(),
    this.error = const Value.absent(),
    required int updatedAt,
  })  : workId = Value(workId),
        state = Value(state),
        updatedAt = Value(updatedAt);
  static Insertable<DownloadRow> custom({
    Expression<int>? id,
    Expression<int>? workId,
    Expression<int>? chapterId,
    Expression<String>? state,
    Expression<int>? bytes,
    Expression<String>? path,
    Expression<String>? error,
    Expression<int>? updatedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (workId != null) 'work_id': workId,
      if (chapterId != null) 'chapter_id': chapterId,
      if (state != null) 'state': state,
      if (bytes != null) 'bytes': bytes,
      if (path != null) 'path': path,
      if (error != null) 'error': error,
      if (updatedAt != null) 'updated_at': updatedAt,
    });
  }

  DownloadsCompanion copyWith(
      {Value<int>? id,
      Value<int>? workId,
      Value<int?>? chapterId,
      Value<String>? state,
      Value<int>? bytes,
      Value<String?>? path,
      Value<String?>? error,
      Value<int>? updatedAt}) {
    return DownloadsCompanion(
      id: id ?? this.id,
      workId: workId ?? this.workId,
      chapterId: chapterId ?? this.chapterId,
      state: state ?? this.state,
      bytes: bytes ?? this.bytes,
      path: path ?? this.path,
      error: error ?? this.error,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (workId.present) {
      map['work_id'] = Variable<int>(workId.value);
    }
    if (chapterId.present) {
      map['chapter_id'] = Variable<int>(chapterId.value);
    }
    if (state.present) {
      map['state'] = Variable<String>(state.value);
    }
    if (bytes.present) {
      map['bytes'] = Variable<int>(bytes.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (error.present) {
      map['error'] = Variable<String>(error.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('id: $id, ')
          ..write('workId: $workId, ')
          ..write('chapterId: $chapterId, ')
          ..write('state: $state, ')
          ..write('bytes: $bytes, ')
          ..write('path: $path, ')
          ..write('error: $error, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }
}

class $HistoryTable extends History with TableInfo<$HistoryTable, HistoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HistoryTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _workIdMeta = const VerificationMeta('workId');
  @override
  late final GeneratedColumn<int> workId = GeneratedColumn<int>(
      'work_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _lastAtMeta = const VerificationMeta('lastAt');
  @override
  late final GeneratedColumn<int> lastAt = GeneratedColumn<int>(
      'last_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [workId, lastAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'history';
  @override
  VerificationContext validateIntegrity(Insertable<HistoryRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('work_id')) {
      context.handle(_workIdMeta,
          workId.isAcceptableOrUnknown(data['work_id']!, _workIdMeta));
    }
    if (data.containsKey('last_at')) {
      context.handle(_lastAtMeta,
          lastAt.isAcceptableOrUnknown(data['last_at']!, _lastAtMeta));
    } else if (isInserting) {
      context.missing(_lastAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {workId};
  @override
  HistoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HistoryRow(
      workId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}work_id'])!,
      lastAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}last_at'])!,
    );
  }

  @override
  $HistoryTable createAlias(String alias) {
    return $HistoryTable(attachedDatabase, alias);
  }
}

class HistoryRow extends DataClass implements Insertable<HistoryRow> {
  final int workId;
  final int lastAt;
  const HistoryRow({required this.workId, required this.lastAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['work_id'] = Variable<int>(workId);
    map['last_at'] = Variable<int>(lastAt);
    return map;
  }

  HistoryCompanion toCompanion(bool nullToAbsent) {
    return HistoryCompanion(
      workId: Value(workId),
      lastAt: Value(lastAt),
    );
  }

  factory HistoryRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HistoryRow(
      workId: serializer.fromJson<int>(json['workId']),
      lastAt: serializer.fromJson<int>(json['lastAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'workId': serializer.toJson<int>(workId),
      'lastAt': serializer.toJson<int>(lastAt),
    };
  }

  HistoryRow copyWith({int? workId, int? lastAt}) => HistoryRow(
        workId: workId ?? this.workId,
        lastAt: lastAt ?? this.lastAt,
      );
  HistoryRow copyWithCompanion(HistoryCompanion data) {
    return HistoryRow(
      workId: data.workId.present ? data.workId.value : this.workId,
      lastAt: data.lastAt.present ? data.lastAt.value : this.lastAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HistoryRow(')
          ..write('workId: $workId, ')
          ..write('lastAt: $lastAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(workId, lastAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HistoryRow &&
          other.workId == this.workId &&
          other.lastAt == this.lastAt);
}

class HistoryCompanion extends UpdateCompanion<HistoryRow> {
  final Value<int> workId;
  final Value<int> lastAt;
  const HistoryCompanion({
    this.workId = const Value.absent(),
    this.lastAt = const Value.absent(),
  });
  HistoryCompanion.insert({
    this.workId = const Value.absent(),
    required int lastAt,
  }) : lastAt = Value(lastAt);
  static Insertable<HistoryRow> custom({
    Expression<int>? workId,
    Expression<int>? lastAt,
  }) {
    return RawValuesInsertable({
      if (workId != null) 'work_id': workId,
      if (lastAt != null) 'last_at': lastAt,
    });
  }

  HistoryCompanion copyWith({Value<int>? workId, Value<int>? lastAt}) {
    return HistoryCompanion(
      workId: workId ?? this.workId,
      lastAt: lastAt ?? this.lastAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (workId.present) {
      map['work_id'] = Variable<int>(workId.value);
    }
    if (lastAt.present) {
      map['last_at'] = Variable<int>(lastAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HistoryCompanion(')
          ..write('workId: $workId, ')
          ..write('lastAt: $lastAt')
          ..write(')'))
        .toString();
  }
}

class $KvTable extends Kv with TableInfo<$KvTable, KvRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KvTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _nsMeta = const VerificationMeta('ns');
  @override
  late final GeneratedColumn<String> ns = GeneratedColumn<String>(
      'ns', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
      'key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<int> updatedAt = GeneratedColumn<int>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [ns, key, value, updatedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'kv';
  @override
  VerificationContext validateIntegrity(Insertable<KvRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('ns')) {
      context.handle(_nsMeta, ns.isAcceptableOrUnknown(data['ns']!, _nsMeta));
    } else if (isInserting) {
      context.missing(_nsMeta);
    }
    if (data.containsKey('key')) {
      context.handle(
          _keyMeta, key.isAcceptableOrUnknown(data['key']!, _keyMeta));
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {ns, key};
  @override
  KvRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KvRow(
      ns: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}ns'])!,
      key: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}key'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}updated_at'])!,
    );
  }

  @override
  $KvTable createAlias(String alias) {
    return $KvTable(attachedDatabase, alias);
  }
}

class KvRow extends DataClass implements Insertable<KvRow> {
  final String ns;
  final String key;
  final String value;
  final int updatedAt;
  const KvRow(
      {required this.ns,
      required this.key,
      required this.value,
      required this.updatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['ns'] = Variable<String>(ns);
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    map['updated_at'] = Variable<int>(updatedAt);
    return map;
  }

  KvCompanion toCompanion(bool nullToAbsent) {
    return KvCompanion(
      ns: Value(ns),
      key: Value(key),
      value: Value(value),
      updatedAt: Value(updatedAt),
    );
  }

  factory KvRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KvRow(
      ns: serializer.fromJson<String>(json['ns']),
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
      updatedAt: serializer.fromJson<int>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'ns': serializer.toJson<String>(ns),
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
      'updatedAt': serializer.toJson<int>(updatedAt),
    };
  }

  KvRow copyWith({String? ns, String? key, String? value, int? updatedAt}) =>
      KvRow(
        ns: ns ?? this.ns,
        key: key ?? this.key,
        value: value ?? this.value,
        updatedAt: updatedAt ?? this.updatedAt,
      );
  KvRow copyWithCompanion(KvCompanion data) {
    return KvRow(
      ns: data.ns.present ? data.ns.value : this.ns,
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KvRow(')
          ..write('ns: $ns, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(ns, key, value, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KvRow &&
          other.ns == this.ns &&
          other.key == this.key &&
          other.value == this.value &&
          other.updatedAt == this.updatedAt);
}

class KvCompanion extends UpdateCompanion<KvRow> {
  final Value<String> ns;
  final Value<String> key;
  final Value<String> value;
  final Value<int> updatedAt;
  final Value<int> rowid;
  const KvCompanion({
    this.ns = const Value.absent(),
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KvCompanion.insert({
    required String ns,
    required String key,
    required String value,
    required int updatedAt,
    this.rowid = const Value.absent(),
  })  : ns = Value(ns),
        key = Value(key),
        value = Value(value),
        updatedAt = Value(updatedAt);
  static Insertable<KvRow> custom({
    Expression<String>? ns,
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (ns != null) 'ns': ns,
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KvCompanion copyWith(
      {Value<String>? ns,
      Value<String>? key,
      Value<String>? value,
      Value<int>? updatedAt,
      Value<int>? rowid}) {
    return KvCompanion(
      ns: ns ?? this.ns,
      key: key ?? this.key,
      value: value ?? this.value,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (ns.present) {
      map['ns'] = Variable<String>(ns.value);
    }
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<int>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KvCompanion(')
          ..write('ns: $ns, ')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$ParkDatabase extends GeneratedDatabase {
  _$ParkDatabase(QueryExecutor e) : super(e);
  $ParkDatabaseManager get managers => $ParkDatabaseManager(this);
  late final $SourcesTable sources = $SourcesTable(this);
  late final $WorksTable works = $WorksTable(this);
  late final $WorkAliasTable workAlias = $WorkAliasTable(this);
  late final $ChaptersTable chapters = $ChaptersTable(this);
  late final $ProgressTable progress = $ProgressTable(this);
  late final $FavoritesTable favorites = $FavoritesTable(this);
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final $HistoryTable history = $HistoryTable(this);
  late final $KvTable kv = $KvTable(this);
  late final Index idxWorksTitle =
      Index('idx_works_title', 'CREATE INDEX idx_works_title ON works (title)');
  late final Index idxWorkAliasCanonical = Index('idx_work_alias_canonical',
      'CREATE INDEX idx_work_alias_canonical ON work_alias (canonical_id)');
  late final Index idxChaptersWorkIndex = Index('idx_chapters_work_index',
      'CREATE INDEX idx_chapters_work_index ON chapters (work_id, "index")');
  late final Index idxDownloadsState = Index('idx_downloads_state',
      'CREATE INDEX idx_downloads_state ON downloads (state)');
  late final Index idxHistoryLast = Index(
      'idx_history_last', 'CREATE INDEX idx_history_last ON history (last_at)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        sources,
        works,
        workAlias,
        chapters,
        progress,
        favorites,
        downloads,
        history,
        kv,
        idxWorksTitle,
        idxWorkAliasCanonical,
        idxChaptersWorkIndex,
        idxDownloadsState,
        idxHistoryLast
      ];
}

typedef $$SourcesTableCreateCompanionBuilder = SourcesCompanion Function({
  required String id,
  required String name,
  required String version,
  Value<int> apiVersion,
  required String mediaKind,
  Value<bool> enabled,
  Value<String?> stats,
  Value<String?> manifest,
  required int installedAt,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$SourcesTableUpdateCompanionBuilder = SourcesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> version,
  Value<int> apiVersion,
  Value<String> mediaKind,
  Value<bool> enabled,
  Value<String?> stats,
  Value<String?> manifest,
  Value<int> installedAt,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$SourcesTableFilterComposer
    extends Composer<_$ParkDatabase, $SourcesTable> {
  $$SourcesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get version => $composableBuilder(
      column: $table.version, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get apiVersion => $composableBuilder(
      column: $table.apiVersion, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mediaKind => $composableBuilder(
      column: $table.mediaKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get stats => $composableBuilder(
      column: $table.stats, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manifest => $composableBuilder(
      column: $table.manifest, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get installedAt => $composableBuilder(
      column: $table.installedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$SourcesTableOrderingComposer
    extends Composer<_$ParkDatabase, $SourcesTable> {
  $$SourcesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get version => $composableBuilder(
      column: $table.version, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get apiVersion => $composableBuilder(
      column: $table.apiVersion, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mediaKind => $composableBuilder(
      column: $table.mediaKind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get enabled => $composableBuilder(
      column: $table.enabled, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get stats => $composableBuilder(
      column: $table.stats, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manifest => $composableBuilder(
      column: $table.manifest, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get installedAt => $composableBuilder(
      column: $table.installedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$SourcesTableAnnotationComposer
    extends Composer<_$ParkDatabase, $SourcesTable> {
  $$SourcesTableAnnotationComposer({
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

  GeneratedColumn<String> get version =>
      $composableBuilder(column: $table.version, builder: (column) => column);

  GeneratedColumn<int> get apiVersion => $composableBuilder(
      column: $table.apiVersion, builder: (column) => column);

  GeneratedColumn<String> get mediaKind =>
      $composableBuilder(column: $table.mediaKind, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<String> get stats =>
      $composableBuilder(column: $table.stats, builder: (column) => column);

  GeneratedColumn<String> get manifest =>
      $composableBuilder(column: $table.manifest, builder: (column) => column);

  GeneratedColumn<int> get installedAt => $composableBuilder(
      column: $table.installedAt, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$SourcesTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $SourcesTable,
    SourceRow,
    $$SourcesTableFilterComposer,
    $$SourcesTableOrderingComposer,
    $$SourcesTableAnnotationComposer,
    $$SourcesTableCreateCompanionBuilder,
    $$SourcesTableUpdateCompanionBuilder,
    (SourceRow, BaseReferences<_$ParkDatabase, $SourcesTable, SourceRow>),
    SourceRow,
    PrefetchHooks Function()> {
  $$SourcesTableTableManager(_$ParkDatabase db, $SourcesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SourcesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SourcesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SourcesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> version = const Value.absent(),
            Value<int> apiVersion = const Value.absent(),
            Value<String> mediaKind = const Value.absent(),
            Value<bool> enabled = const Value.absent(),
            Value<String?> stats = const Value.absent(),
            Value<String?> manifest = const Value.absent(),
            Value<int> installedAt = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              SourcesCompanion(
            id: id,
            name: name,
            version: version,
            apiVersion: apiVersion,
            mediaKind: mediaKind,
            enabled: enabled,
            stats: stats,
            manifest: manifest,
            installedAt: installedAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            required String version,
            Value<int> apiVersion = const Value.absent(),
            required String mediaKind,
            Value<bool> enabled = const Value.absent(),
            Value<String?> stats = const Value.absent(),
            Value<String?> manifest = const Value.absent(),
            required int installedAt,
            required int updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              SourcesCompanion.insert(
            id: id,
            name: name,
            version: version,
            apiVersion: apiVersion,
            mediaKind: mediaKind,
            enabled: enabled,
            stats: stats,
            manifest: manifest,
            installedAt: installedAt,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SourcesTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $SourcesTable,
    SourceRow,
    $$SourcesTableFilterComposer,
    $$SourcesTableOrderingComposer,
    $$SourcesTableAnnotationComposer,
    $$SourcesTableCreateCompanionBuilder,
    $$SourcesTableUpdateCompanionBuilder,
    (SourceRow, BaseReferences<_$ParkDatabase, $SourcesTable, SourceRow>),
    SourceRow,
    PrefetchHooks Function()>;
typedef $$WorksTableCreateCompanionBuilder = WorksCompanion Function({
  Value<int> id,
  required String sourceId,
  required String remoteId,
  required String title,
  Value<String?> author,
  Value<String?> cover,
  Value<String?> summary,
  required String mediaKind,
  Value<String?> tags,
  Value<String?> extra,
  required int updatedAt,
});
typedef $$WorksTableUpdateCompanionBuilder = WorksCompanion Function({
  Value<int> id,
  Value<String> sourceId,
  Value<String> remoteId,
  Value<String> title,
  Value<String?> author,
  Value<String?> cover,
  Value<String?> summary,
  Value<String> mediaKind,
  Value<String?> tags,
  Value<String?> extra,
  Value<int> updatedAt,
});

class $$WorksTableFilterComposer extends Composer<_$ParkDatabase, $WorksTable> {
  $$WorksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceId => $composableBuilder(
      column: $table.sourceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteId => $composableBuilder(
      column: $table.remoteId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get author => $composableBuilder(
      column: $table.author, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cover => $composableBuilder(
      column: $table.cover, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get summary => $composableBuilder(
      column: $table.summary, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get mediaKind => $composableBuilder(
      column: $table.mediaKind, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get extra => $composableBuilder(
      column: $table.extra, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$WorksTableOrderingComposer
    extends Composer<_$ParkDatabase, $WorksTable> {
  $$WorksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceId => $composableBuilder(
      column: $table.sourceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteId => $composableBuilder(
      column: $table.remoteId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get author => $composableBuilder(
      column: $table.author, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cover => $composableBuilder(
      column: $table.cover, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get summary => $composableBuilder(
      column: $table.summary, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get mediaKind => $composableBuilder(
      column: $table.mediaKind, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get tags => $composableBuilder(
      column: $table.tags, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get extra => $composableBuilder(
      column: $table.extra, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$WorksTableAnnotationComposer
    extends Composer<_$ParkDatabase, $WorksTable> {
  $$WorksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<String> get remoteId =>
      $composableBuilder(column: $table.remoteId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get cover =>
      $composableBuilder(column: $table.cover, builder: (column) => column);

  GeneratedColumn<String> get summary =>
      $composableBuilder(column: $table.summary, builder: (column) => column);

  GeneratedColumn<String> get mediaKind =>
      $composableBuilder(column: $table.mediaKind, builder: (column) => column);

  GeneratedColumn<String> get tags =>
      $composableBuilder(column: $table.tags, builder: (column) => column);

  GeneratedColumn<String> get extra =>
      $composableBuilder(column: $table.extra, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$WorksTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $WorksTable,
    WorkRow,
    $$WorksTableFilterComposer,
    $$WorksTableOrderingComposer,
    $$WorksTableAnnotationComposer,
    $$WorksTableCreateCompanionBuilder,
    $$WorksTableUpdateCompanionBuilder,
    (WorkRow, BaseReferences<_$ParkDatabase, $WorksTable, WorkRow>),
    WorkRow,
    PrefetchHooks Function()> {
  $$WorksTableTableManager(_$ParkDatabase db, $WorksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> sourceId = const Value.absent(),
            Value<String> remoteId = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> author = const Value.absent(),
            Value<String?> cover = const Value.absent(),
            Value<String?> summary = const Value.absent(),
            Value<String> mediaKind = const Value.absent(),
            Value<String?> tags = const Value.absent(),
            Value<String?> extra = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
          }) =>
              WorksCompanion(
            id: id,
            sourceId: sourceId,
            remoteId: remoteId,
            title: title,
            author: author,
            cover: cover,
            summary: summary,
            mediaKind: mediaKind,
            tags: tags,
            extra: extra,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String sourceId,
            required String remoteId,
            required String title,
            Value<String?> author = const Value.absent(),
            Value<String?> cover = const Value.absent(),
            Value<String?> summary = const Value.absent(),
            required String mediaKind,
            Value<String?> tags = const Value.absent(),
            Value<String?> extra = const Value.absent(),
            required int updatedAt,
          }) =>
              WorksCompanion.insert(
            id: id,
            sourceId: sourceId,
            remoteId: remoteId,
            title: title,
            author: author,
            cover: cover,
            summary: summary,
            mediaKind: mediaKind,
            tags: tags,
            extra: extra,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$WorksTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $WorksTable,
    WorkRow,
    $$WorksTableFilterComposer,
    $$WorksTableOrderingComposer,
    $$WorksTableAnnotationComposer,
    $$WorksTableCreateCompanionBuilder,
    $$WorksTableUpdateCompanionBuilder,
    (WorkRow, BaseReferences<_$ParkDatabase, $WorksTable, WorkRow>),
    WorkRow,
    PrefetchHooks Function()>;
typedef $$WorkAliasTableCreateCompanionBuilder = WorkAliasCompanion Function({
  Value<int> id,
  required int canonicalId,
  required String sourceId,
  required int workId,
  Value<double> score,
  required int createdAt,
});
typedef $$WorkAliasTableUpdateCompanionBuilder = WorkAliasCompanion Function({
  Value<int> id,
  Value<int> canonicalId,
  Value<String> sourceId,
  Value<int> workId,
  Value<double> score,
  Value<int> createdAt,
});

class $$WorkAliasTableFilterComposer
    extends Composer<_$ParkDatabase, $WorkAliasTable> {
  $$WorkAliasTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get canonicalId => $composableBuilder(
      column: $table.canonicalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sourceId => $composableBuilder(
      column: $table.sourceId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get score => $composableBuilder(
      column: $table.score, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$WorkAliasTableOrderingComposer
    extends Composer<_$ParkDatabase, $WorkAliasTable> {
  $$WorkAliasTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get canonicalId => $composableBuilder(
      column: $table.canonicalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sourceId => $composableBuilder(
      column: $table.sourceId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get score => $composableBuilder(
      column: $table.score, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$WorkAliasTableAnnotationComposer
    extends Composer<_$ParkDatabase, $WorkAliasTable> {
  $$WorkAliasTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get canonicalId => $composableBuilder(
      column: $table.canonicalId, builder: (column) => column);

  GeneratedColumn<String> get sourceId =>
      $composableBuilder(column: $table.sourceId, builder: (column) => column);

  GeneratedColumn<int> get workId =>
      $composableBuilder(column: $table.workId, builder: (column) => column);

  GeneratedColumn<double> get score =>
      $composableBuilder(column: $table.score, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$WorkAliasTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $WorkAliasTable,
    WorkAliasRow,
    $$WorkAliasTableFilterComposer,
    $$WorkAliasTableOrderingComposer,
    $$WorkAliasTableAnnotationComposer,
    $$WorkAliasTableCreateCompanionBuilder,
    $$WorkAliasTableUpdateCompanionBuilder,
    (
      WorkAliasRow,
      BaseReferences<_$ParkDatabase, $WorkAliasTable, WorkAliasRow>
    ),
    WorkAliasRow,
    PrefetchHooks Function()> {
  $$WorkAliasTableTableManager(_$ParkDatabase db, $WorkAliasTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$WorkAliasTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$WorkAliasTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$WorkAliasTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> canonicalId = const Value.absent(),
            Value<String> sourceId = const Value.absent(),
            Value<int> workId = const Value.absent(),
            Value<double> score = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
          }) =>
              WorkAliasCompanion(
            id: id,
            canonicalId: canonicalId,
            sourceId: sourceId,
            workId: workId,
            score: score,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int canonicalId,
            required String sourceId,
            required int workId,
            Value<double> score = const Value.absent(),
            required int createdAt,
          }) =>
              WorkAliasCompanion.insert(
            id: id,
            canonicalId: canonicalId,
            sourceId: sourceId,
            workId: workId,
            score: score,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$WorkAliasTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $WorkAliasTable,
    WorkAliasRow,
    $$WorkAliasTableFilterComposer,
    $$WorkAliasTableOrderingComposer,
    $$WorkAliasTableAnnotationComposer,
    $$WorkAliasTableCreateCompanionBuilder,
    $$WorkAliasTableUpdateCompanionBuilder,
    (
      WorkAliasRow,
      BaseReferences<_$ParkDatabase, $WorkAliasTable, WorkAliasRow>
    ),
    WorkAliasRow,
    PrefetchHooks Function()>;
typedef $$ChaptersTableCreateCompanionBuilder = ChaptersCompanion Function({
  Value<int> id,
  required int workId,
  required String remoteId,
  required int index,
  required String title,
  Value<String?> group,
  Value<int?> count,
  required int updatedAt,
});
typedef $$ChaptersTableUpdateCompanionBuilder = ChaptersCompanion Function({
  Value<int> id,
  Value<int> workId,
  Value<String> remoteId,
  Value<int> index,
  Value<String> title,
  Value<String?> group,
  Value<int?> count,
  Value<int> updatedAt,
});

class $$ChaptersTableFilterComposer
    extends Composer<_$ParkDatabase, $ChaptersTable> {
  $$ChaptersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get remoteId => $composableBuilder(
      column: $table.remoteId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get group => $composableBuilder(
      column: $table.group, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get count => $composableBuilder(
      column: $table.count, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$ChaptersTableOrderingComposer
    extends Composer<_$ParkDatabase, $ChaptersTable> {
  $$ChaptersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get remoteId => $composableBuilder(
      column: $table.remoteId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get index => $composableBuilder(
      column: $table.index, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get group => $composableBuilder(
      column: $table.group, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get count => $composableBuilder(
      column: $table.count, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ChaptersTableAnnotationComposer
    extends Composer<_$ParkDatabase, $ChaptersTable> {
  $$ChaptersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get workId =>
      $composableBuilder(column: $table.workId, builder: (column) => column);

  GeneratedColumn<String> get remoteId =>
      $composableBuilder(column: $table.remoteId, builder: (column) => column);

  GeneratedColumn<int> get index =>
      $composableBuilder(column: $table.index, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get group =>
      $composableBuilder(column: $table.group, builder: (column) => column);

  GeneratedColumn<int> get count =>
      $composableBuilder(column: $table.count, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ChaptersTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $ChaptersTable,
    ChapterRow,
    $$ChaptersTableFilterComposer,
    $$ChaptersTableOrderingComposer,
    $$ChaptersTableAnnotationComposer,
    $$ChaptersTableCreateCompanionBuilder,
    $$ChaptersTableUpdateCompanionBuilder,
    (ChapterRow, BaseReferences<_$ParkDatabase, $ChaptersTable, ChapterRow>),
    ChapterRow,
    PrefetchHooks Function()> {
  $$ChaptersTableTableManager(_$ParkDatabase db, $ChaptersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChaptersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChaptersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChaptersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> workId = const Value.absent(),
            Value<String> remoteId = const Value.absent(),
            Value<int> index = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String?> group = const Value.absent(),
            Value<int?> count = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
          }) =>
              ChaptersCompanion(
            id: id,
            workId: workId,
            remoteId: remoteId,
            index: index,
            title: title,
            group: group,
            count: count,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int workId,
            required String remoteId,
            required int index,
            required String title,
            Value<String?> group = const Value.absent(),
            Value<int?> count = const Value.absent(),
            required int updatedAt,
          }) =>
              ChaptersCompanion.insert(
            id: id,
            workId: workId,
            remoteId: remoteId,
            index: index,
            title: title,
            group: group,
            count: count,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ChaptersTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $ChaptersTable,
    ChapterRow,
    $$ChaptersTableFilterComposer,
    $$ChaptersTableOrderingComposer,
    $$ChaptersTableAnnotationComposer,
    $$ChaptersTableCreateCompanionBuilder,
    $$ChaptersTableUpdateCompanionBuilder,
    (ChapterRow, BaseReferences<_$ParkDatabase, $ChaptersTable, ChapterRow>),
    ChapterRow,
    PrefetchHooks Function()>;
typedef $$ProgressTableCreateCompanionBuilder = ProgressCompanion Function({
  Value<int> workId,
  Value<int?> chapterId,
  Value<String?> chapterRemoteId,
  Value<int?> charOffset,
  Value<int?> page,
  Value<int?> positionSec,
  required int updatedAt,
});
typedef $$ProgressTableUpdateCompanionBuilder = ProgressCompanion Function({
  Value<int> workId,
  Value<int?> chapterId,
  Value<String?> chapterRemoteId,
  Value<int?> charOffset,
  Value<int?> page,
  Value<int?> positionSec,
  Value<int> updatedAt,
});

class $$ProgressTableFilterComposer
    extends Composer<_$ParkDatabase, $ProgressTable> {
  $$ProgressTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get chapterId => $composableBuilder(
      column: $table.chapterId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get chapterRemoteId => $composableBuilder(
      column: $table.chapterRemoteId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get charOffset => $composableBuilder(
      column: $table.charOffset, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get page => $composableBuilder(
      column: $table.page, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get positionSec => $composableBuilder(
      column: $table.positionSec, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$ProgressTableOrderingComposer
    extends Composer<_$ParkDatabase, $ProgressTable> {
  $$ProgressTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get chapterId => $composableBuilder(
      column: $table.chapterId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get chapterRemoteId => $composableBuilder(
      column: $table.chapterRemoteId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get charOffset => $composableBuilder(
      column: $table.charOffset, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get page => $composableBuilder(
      column: $table.page, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get positionSec => $composableBuilder(
      column: $table.positionSec, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$ProgressTableAnnotationComposer
    extends Composer<_$ParkDatabase, $ProgressTable> {
  $$ProgressTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get workId =>
      $composableBuilder(column: $table.workId, builder: (column) => column);

  GeneratedColumn<int> get chapterId =>
      $composableBuilder(column: $table.chapterId, builder: (column) => column);

  GeneratedColumn<String> get chapterRemoteId => $composableBuilder(
      column: $table.chapterRemoteId, builder: (column) => column);

  GeneratedColumn<int> get charOffset => $composableBuilder(
      column: $table.charOffset, builder: (column) => column);

  GeneratedColumn<int> get page =>
      $composableBuilder(column: $table.page, builder: (column) => column);

  GeneratedColumn<int> get positionSec => $composableBuilder(
      column: $table.positionSec, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ProgressTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $ProgressTable,
    ProgressRow,
    $$ProgressTableFilterComposer,
    $$ProgressTableOrderingComposer,
    $$ProgressTableAnnotationComposer,
    $$ProgressTableCreateCompanionBuilder,
    $$ProgressTableUpdateCompanionBuilder,
    (ProgressRow, BaseReferences<_$ParkDatabase, $ProgressTable, ProgressRow>),
    ProgressRow,
    PrefetchHooks Function()> {
  $$ProgressTableTableManager(_$ParkDatabase db, $ProgressTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProgressTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProgressTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProgressTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> workId = const Value.absent(),
            Value<int?> chapterId = const Value.absent(),
            Value<String?> chapterRemoteId = const Value.absent(),
            Value<int?> charOffset = const Value.absent(),
            Value<int?> page = const Value.absent(),
            Value<int?> positionSec = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
          }) =>
              ProgressCompanion(
            workId: workId,
            chapterId: chapterId,
            chapterRemoteId: chapterRemoteId,
            charOffset: charOffset,
            page: page,
            positionSec: positionSec,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> workId = const Value.absent(),
            Value<int?> chapterId = const Value.absent(),
            Value<String?> chapterRemoteId = const Value.absent(),
            Value<int?> charOffset = const Value.absent(),
            Value<int?> page = const Value.absent(),
            Value<int?> positionSec = const Value.absent(),
            required int updatedAt,
          }) =>
              ProgressCompanion.insert(
            workId: workId,
            chapterId: chapterId,
            chapterRemoteId: chapterRemoteId,
            charOffset: charOffset,
            page: page,
            positionSec: positionSec,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ProgressTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $ProgressTable,
    ProgressRow,
    $$ProgressTableFilterComposer,
    $$ProgressTableOrderingComposer,
    $$ProgressTableAnnotationComposer,
    $$ProgressTableCreateCompanionBuilder,
    $$ProgressTableUpdateCompanionBuilder,
    (ProgressRow, BaseReferences<_$ParkDatabase, $ProgressTable, ProgressRow>),
    ProgressRow,
    PrefetchHooks Function()>;
typedef $$FavoritesTableCreateCompanionBuilder = FavoritesCompanion Function({
  Value<int> workId,
  Value<String?> groupId,
  required int createdAt,
});
typedef $$FavoritesTableUpdateCompanionBuilder = FavoritesCompanion Function({
  Value<int> workId,
  Value<String?> groupId,
  Value<int> createdAt,
});

class $$FavoritesTableFilterComposer
    extends Composer<_$ParkDatabase, $FavoritesTable> {
  $$FavoritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get groupId => $composableBuilder(
      column: $table.groupId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$FavoritesTableOrderingComposer
    extends Composer<_$ParkDatabase, $FavoritesTable> {
  $$FavoritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get groupId => $composableBuilder(
      column: $table.groupId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$FavoritesTableAnnotationComposer
    extends Composer<_$ParkDatabase, $FavoritesTable> {
  $$FavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get workId =>
      $composableBuilder(column: $table.workId, builder: (column) => column);

  GeneratedColumn<String> get groupId =>
      $composableBuilder(column: $table.groupId, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$FavoritesTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $FavoritesTable,
    FavoriteRow,
    $$FavoritesTableFilterComposer,
    $$FavoritesTableOrderingComposer,
    $$FavoritesTableAnnotationComposer,
    $$FavoritesTableCreateCompanionBuilder,
    $$FavoritesTableUpdateCompanionBuilder,
    (FavoriteRow, BaseReferences<_$ParkDatabase, $FavoritesTable, FavoriteRow>),
    FavoriteRow,
    PrefetchHooks Function()> {
  $$FavoritesTableTableManager(_$ParkDatabase db, $FavoritesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> workId = const Value.absent(),
            Value<String?> groupId = const Value.absent(),
            Value<int> createdAt = const Value.absent(),
          }) =>
              FavoritesCompanion(
            workId: workId,
            groupId: groupId,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> workId = const Value.absent(),
            Value<String?> groupId = const Value.absent(),
            required int createdAt,
          }) =>
              FavoritesCompanion.insert(
            workId: workId,
            groupId: groupId,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$FavoritesTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $FavoritesTable,
    FavoriteRow,
    $$FavoritesTableFilterComposer,
    $$FavoritesTableOrderingComposer,
    $$FavoritesTableAnnotationComposer,
    $$FavoritesTableCreateCompanionBuilder,
    $$FavoritesTableUpdateCompanionBuilder,
    (FavoriteRow, BaseReferences<_$ParkDatabase, $FavoritesTable, FavoriteRow>),
    FavoriteRow,
    PrefetchHooks Function()>;
typedef $$DownloadsTableCreateCompanionBuilder = DownloadsCompanion Function({
  Value<int> id,
  required int workId,
  Value<int?> chapterId,
  required String state,
  Value<int> bytes,
  Value<String?> path,
  Value<String?> error,
  required int updatedAt,
});
typedef $$DownloadsTableUpdateCompanionBuilder = DownloadsCompanion Function({
  Value<int> id,
  Value<int> workId,
  Value<int?> chapterId,
  Value<String> state,
  Value<int> bytes,
  Value<String?> path,
  Value<String?> error,
  Value<int> updatedAt,
});

class $$DownloadsTableFilterComposer
    extends Composer<_$ParkDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get chapterId => $composableBuilder(
      column: $table.chapterId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get state => $composableBuilder(
      column: $table.state, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get bytes => $composableBuilder(
      column: $table.bytes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$DownloadsTableOrderingComposer
    extends Composer<_$ParkDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get chapterId => $composableBuilder(
      column: $table.chapterId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get state => $composableBuilder(
      column: $table.state, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get bytes => $composableBuilder(
      column: $table.bytes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get path => $composableBuilder(
      column: $table.path, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get error => $composableBuilder(
      column: $table.error, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$DownloadsTableAnnotationComposer
    extends Composer<_$ParkDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get workId =>
      $composableBuilder(column: $table.workId, builder: (column) => column);

  GeneratedColumn<int> get chapterId =>
      $composableBuilder(column: $table.chapterId, builder: (column) => column);

  GeneratedColumn<String> get state =>
      $composableBuilder(column: $table.state, builder: (column) => column);

  GeneratedColumn<int> get bytes =>
      $composableBuilder(column: $table.bytes, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<String> get error =>
      $composableBuilder(column: $table.error, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$DownloadsTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $DownloadsTable,
    DownloadRow,
    $$DownloadsTableFilterComposer,
    $$DownloadsTableOrderingComposer,
    $$DownloadsTableAnnotationComposer,
    $$DownloadsTableCreateCompanionBuilder,
    $$DownloadsTableUpdateCompanionBuilder,
    (DownloadRow, BaseReferences<_$ParkDatabase, $DownloadsTable, DownloadRow>),
    DownloadRow,
    PrefetchHooks Function()> {
  $$DownloadsTableTableManager(_$ParkDatabase db, $DownloadsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> workId = const Value.absent(),
            Value<int?> chapterId = const Value.absent(),
            Value<String> state = const Value.absent(),
            Value<int> bytes = const Value.absent(),
            Value<String?> path = const Value.absent(),
            Value<String?> error = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
          }) =>
              DownloadsCompanion(
            id: id,
            workId: workId,
            chapterId: chapterId,
            state: state,
            bytes: bytes,
            path: path,
            error: error,
            updatedAt: updatedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int workId,
            Value<int?> chapterId = const Value.absent(),
            required String state,
            Value<int> bytes = const Value.absent(),
            Value<String?> path = const Value.absent(),
            Value<String?> error = const Value.absent(),
            required int updatedAt,
          }) =>
              DownloadsCompanion.insert(
            id: id,
            workId: workId,
            chapterId: chapterId,
            state: state,
            bytes: bytes,
            path: path,
            error: error,
            updatedAt: updatedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$DownloadsTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $DownloadsTable,
    DownloadRow,
    $$DownloadsTableFilterComposer,
    $$DownloadsTableOrderingComposer,
    $$DownloadsTableAnnotationComposer,
    $$DownloadsTableCreateCompanionBuilder,
    $$DownloadsTableUpdateCompanionBuilder,
    (DownloadRow, BaseReferences<_$ParkDatabase, $DownloadsTable, DownloadRow>),
    DownloadRow,
    PrefetchHooks Function()>;
typedef $$HistoryTableCreateCompanionBuilder = HistoryCompanion Function({
  Value<int> workId,
  required int lastAt,
});
typedef $$HistoryTableUpdateCompanionBuilder = HistoryCompanion Function({
  Value<int> workId,
  Value<int> lastAt,
});

class $$HistoryTableFilterComposer
    extends Composer<_$ParkDatabase, $HistoryTable> {
  $$HistoryTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get lastAt => $composableBuilder(
      column: $table.lastAt, builder: (column) => ColumnFilters(column));
}

class $$HistoryTableOrderingComposer
    extends Composer<_$ParkDatabase, $HistoryTable> {
  $$HistoryTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get workId => $composableBuilder(
      column: $table.workId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get lastAt => $composableBuilder(
      column: $table.lastAt, builder: (column) => ColumnOrderings(column));
}

class $$HistoryTableAnnotationComposer
    extends Composer<_$ParkDatabase, $HistoryTable> {
  $$HistoryTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get workId =>
      $composableBuilder(column: $table.workId, builder: (column) => column);

  GeneratedColumn<int> get lastAt =>
      $composableBuilder(column: $table.lastAt, builder: (column) => column);
}

class $$HistoryTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $HistoryTable,
    HistoryRow,
    $$HistoryTableFilterComposer,
    $$HistoryTableOrderingComposer,
    $$HistoryTableAnnotationComposer,
    $$HistoryTableCreateCompanionBuilder,
    $$HistoryTableUpdateCompanionBuilder,
    (HistoryRow, BaseReferences<_$ParkDatabase, $HistoryTable, HistoryRow>),
    HistoryRow,
    PrefetchHooks Function()> {
  $$HistoryTableTableManager(_$ParkDatabase db, $HistoryTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HistoryTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HistoryTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HistoryTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> workId = const Value.absent(),
            Value<int> lastAt = const Value.absent(),
          }) =>
              HistoryCompanion(
            workId: workId,
            lastAt: lastAt,
          ),
          createCompanionCallback: ({
            Value<int> workId = const Value.absent(),
            required int lastAt,
          }) =>
              HistoryCompanion.insert(
            workId: workId,
            lastAt: lastAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$HistoryTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $HistoryTable,
    HistoryRow,
    $$HistoryTableFilterComposer,
    $$HistoryTableOrderingComposer,
    $$HistoryTableAnnotationComposer,
    $$HistoryTableCreateCompanionBuilder,
    $$HistoryTableUpdateCompanionBuilder,
    (HistoryRow, BaseReferences<_$ParkDatabase, $HistoryTable, HistoryRow>),
    HistoryRow,
    PrefetchHooks Function()>;
typedef $$KvTableCreateCompanionBuilder = KvCompanion Function({
  required String ns,
  required String key,
  required String value,
  required int updatedAt,
  Value<int> rowid,
});
typedef $$KvTableUpdateCompanionBuilder = KvCompanion Function({
  Value<String> ns,
  Value<String> key,
  Value<String> value,
  Value<int> updatedAt,
  Value<int> rowid,
});

class $$KvTableFilterComposer extends Composer<_$ParkDatabase, $KvTable> {
  $$KvTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get ns => $composableBuilder(
      column: $table.ns, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));
}

class $$KvTableOrderingComposer extends Composer<_$ParkDatabase, $KvTable> {
  $$KvTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get ns => $composableBuilder(
      column: $table.ns, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get key => $composableBuilder(
      column: $table.key, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));
}

class $$KvTableAnnotationComposer extends Composer<_$ParkDatabase, $KvTable> {
  $$KvTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get ns =>
      $composableBuilder(column: $table.ns, builder: (column) => column);

  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  GeneratedColumn<int> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$KvTableTableManager extends RootTableManager<
    _$ParkDatabase,
    $KvTable,
    KvRow,
    $$KvTableFilterComposer,
    $$KvTableOrderingComposer,
    $$KvTableAnnotationComposer,
    $$KvTableCreateCompanionBuilder,
    $$KvTableUpdateCompanionBuilder,
    (KvRow, BaseReferences<_$ParkDatabase, $KvTable, KvRow>),
    KvRow,
    PrefetchHooks Function()> {
  $$KvTableTableManager(_$ParkDatabase db, $KvTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KvTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KvTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KvTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> ns = const Value.absent(),
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> updatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              KvCompanion(
            ns: ns,
            key: key,
            value: value,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String ns,
            required String key,
            required String value,
            required int updatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              KvCompanion.insert(
            ns: ns,
            key: key,
            value: value,
            updatedAt: updatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$KvTableProcessedTableManager = ProcessedTableManager<
    _$ParkDatabase,
    $KvTable,
    KvRow,
    $$KvTableFilterComposer,
    $$KvTableOrderingComposer,
    $$KvTableAnnotationComposer,
    $$KvTableCreateCompanionBuilder,
    $$KvTableUpdateCompanionBuilder,
    (KvRow, BaseReferences<_$ParkDatabase, $KvTable, KvRow>),
    KvRow,
    PrefetchHooks Function()>;

class $ParkDatabaseManager {
  final _$ParkDatabase _db;
  $ParkDatabaseManager(this._db);
  $$SourcesTableTableManager get sources =>
      $$SourcesTableTableManager(_db, _db.sources);
  $$WorksTableTableManager get works =>
      $$WorksTableTableManager(_db, _db.works);
  $$WorkAliasTableTableManager get workAlias =>
      $$WorkAliasTableTableManager(_db, _db.workAlias);
  $$ChaptersTableTableManager get chapters =>
      $$ChaptersTableTableManager(_db, _db.chapters);
  $$ProgressTableTableManager get progress =>
      $$ProgressTableTableManager(_db, _db.progress);
  $$FavoritesTableTableManager get favorites =>
      $$FavoritesTableTableManager(_db, _db.favorites);
  $$DownloadsTableTableManager get downloads =>
      $$DownloadsTableTableManager(_db, _db.downloads);
  $$HistoryTableTableManager get history =>
      $$HistoryTableTableManager(_db, _db.history);
  $$KvTableTableManager get kv => $$KvTableTableManager(_db, _db.kv);
}
