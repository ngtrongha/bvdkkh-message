// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $LocalDepartmentsTable extends LocalDepartments
    with TableInfo<$LocalDepartmentsTable, LocalDepartment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalDepartmentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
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
  static const VerificationMeta _unitTypeMeta = const VerificationMeta(
    'unitType',
  );
  @override
  late final GeneratedColumn<String> unitType = GeneratedColumn<String>(
    'unit_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('khoa'),
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    parentId,
    code,
    name,
    sortOrder,
    unitType,
    description,
    isActive,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_departments';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalDepartment> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('unit_type')) {
      context.handle(
        _unitTypeMeta,
        unitType.isAcceptableOrUnknown(data['unit_type']!, _unitTypeMeta),
      );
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
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalDepartment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalDepartment(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}parent_id'],
      ),
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      unitType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit_type'],
      )!,
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
    );
  }

  @override
  $LocalDepartmentsTable createAlias(String alias) {
    return $LocalDepartmentsTable(attachedDatabase, alias);
  }
}

class LocalDepartment extends DataClass implements Insertable<LocalDepartment> {
  final String id;
  final String? parentId;
  final String code;
  final String name;
  final int sortOrder;
  final String unitType;
  final String description;
  final bool isActive;
  const LocalDepartment({
    required this.id,
    this.parentId,
    required this.code,
    required this.name,
    required this.sortOrder,
    required this.unitType,
    required this.description,
    required this.isActive,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<String>(parentId);
    }
    map['code'] = Variable<String>(code);
    map['name'] = Variable<String>(name);
    map['sort_order'] = Variable<int>(sortOrder);
    map['unit_type'] = Variable<String>(unitType);
    map['description'] = Variable<String>(description);
    map['is_active'] = Variable<bool>(isActive);
    return map;
  }

  LocalDepartmentsCompanion toCompanion(bool nullToAbsent) {
    return LocalDepartmentsCompanion(
      id: Value(id),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      code: Value(code),
      name: Value(name),
      sortOrder: Value(sortOrder),
      unitType: Value(unitType),
      description: Value(description),
      isActive: Value(isActive),
    );
  }

  factory LocalDepartment.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalDepartment(
      id: serializer.fromJson<String>(json['id']),
      parentId: serializer.fromJson<String?>(json['parentId']),
      code: serializer.fromJson<String>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      unitType: serializer.fromJson<String>(json['unitType']),
      description: serializer.fromJson<String>(json['description']),
      isActive: serializer.fromJson<bool>(json['isActive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'parentId': serializer.toJson<String?>(parentId),
      'code': serializer.toJson<String>(code),
      'name': serializer.toJson<String>(name),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'unitType': serializer.toJson<String>(unitType),
      'description': serializer.toJson<String>(description),
      'isActive': serializer.toJson<bool>(isActive),
    };
  }

  LocalDepartment copyWith({
    String? id,
    Value<String?> parentId = const Value.absent(),
    String? code,
    String? name,
    int? sortOrder,
    String? unitType,
    String? description,
    bool? isActive,
  }) => LocalDepartment(
    id: id ?? this.id,
    parentId: parentId.present ? parentId.value : this.parentId,
    code: code ?? this.code,
    name: name ?? this.name,
    sortOrder: sortOrder ?? this.sortOrder,
    unitType: unitType ?? this.unitType,
    description: description ?? this.description,
    isActive: isActive ?? this.isActive,
  );
  LocalDepartment copyWithCompanion(LocalDepartmentsCompanion data) {
    return LocalDepartment(
      id: data.id.present ? data.id.value : this.id,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      unitType: data.unitType.present ? data.unitType.value : this.unitType,
      description: data.description.present
          ? data.description.value
          : this.description,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalDepartment(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('unitType: $unitType, ')
          ..write('description: $description, ')
          ..write('isActive: $isActive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    parentId,
    code,
    name,
    sortOrder,
    unitType,
    description,
    isActive,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalDepartment &&
          other.id == this.id &&
          other.parentId == this.parentId &&
          other.code == this.code &&
          other.name == this.name &&
          other.sortOrder == this.sortOrder &&
          other.unitType == this.unitType &&
          other.description == this.description &&
          other.isActive == this.isActive);
}

class LocalDepartmentsCompanion extends UpdateCompanion<LocalDepartment> {
  final Value<String> id;
  final Value<String?> parentId;
  final Value<String> code;
  final Value<String> name;
  final Value<int> sortOrder;
  final Value<String> unitType;
  final Value<String> description;
  final Value<bool> isActive;
  final Value<int> rowid;
  const LocalDepartmentsCompanion({
    this.id = const Value.absent(),
    this.parentId = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.unitType = const Value.absent(),
    this.description = const Value.absent(),
    this.isActive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalDepartmentsCompanion.insert({
    required String id,
    this.parentId = const Value.absent(),
    required String code,
    required String name,
    this.sortOrder = const Value.absent(),
    this.unitType = const Value.absent(),
    this.description = const Value.absent(),
    this.isActive = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       code = Value(code),
       name = Value(name);
  static Insertable<LocalDepartment> custom({
    Expression<String>? id,
    Expression<String>? parentId,
    Expression<String>? code,
    Expression<String>? name,
    Expression<int>? sortOrder,
    Expression<String>? unitType,
    Expression<String>? description,
    Expression<bool>? isActive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (parentId != null) 'parent_id': parentId,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (unitType != null) 'unit_type': unitType,
      if (description != null) 'description': description,
      if (isActive != null) 'is_active': isActive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalDepartmentsCompanion copyWith({
    Value<String>? id,
    Value<String?>? parentId,
    Value<String>? code,
    Value<String>? name,
    Value<int>? sortOrder,
    Value<String>? unitType,
    Value<String>? description,
    Value<bool>? isActive,
    Value<int>? rowid,
  }) {
    return LocalDepartmentsCompanion(
      id: id ?? this.id,
      parentId: parentId ?? this.parentId,
      code: code ?? this.code,
      name: name ?? this.name,
      sortOrder: sortOrder ?? this.sortOrder,
      unitType: unitType ?? this.unitType,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<String>(parentId.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (unitType.present) {
      map['unit_type'] = Variable<String>(unitType.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalDepartmentsCompanion(')
          ..write('id: $id, ')
          ..write('parentId: $parentId, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('unitType: $unitType, ')
          ..write('description: $description, ')
          ..write('isActive: $isActive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalUsersTable extends LocalUsers
    with TableInfo<$LocalUsersTable, LocalUser> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalUsersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _employeeCodeMeta = const VerificationMeta(
    'employeeCode',
  );
  @override
  late final GeneratedColumn<String> employeeCode = GeneratedColumn<String>(
    'employee_code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _fullNameMeta = const VerificationMeta(
    'fullName',
  );
  @override
  late final GeneratedColumn<String> fullName = GeneratedColumn<String>(
    'full_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fullNameNormalizedMeta =
      const VerificationMeta('fullNameNormalized');
  @override
  late final GeneratedColumn<String> fullNameNormalized =
      GeneratedColumn<String>(
        'full_name_normalized',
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
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _departmentIdMeta = const VerificationMeta(
    'departmentId',
  );
  @override
  late final GeneratedColumn<String> departmentId = GeneratedColumn<String>(
    'department_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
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
  static const VerificationMeta _presenceMeta = const VerificationMeta(
    'presence',
  );
  @override
  late final GeneratedColumn<String> presence = GeneratedColumn<String>(
    'presence',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('offline'),
  );
  static const VerificationMeta _positionIdMeta = const VerificationMeta(
    'positionId',
  );
  @override
  late final GeneratedColumn<String> positionId = GeneratedColumn<String>(
    'position_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _positionNameMeta = const VerificationMeta(
    'positionName',
  );
  @override
  late final GeneratedColumn<String> positionName = GeneratedColumn<String>(
    'position_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _avatarVersionMeta = const VerificationMeta(
    'avatarVersion',
  );
  @override
  late final GeneratedColumn<int> avatarVersion = GeneratedColumn<int>(
    'avatar_version',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    employeeCode,
    fullName,
    fullNameNormalized,
    title,
    departmentId,
    role,
    presence,
    positionId,
    positionName,
    avatarVersion,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_users';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalUser> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('employee_code')) {
      context.handle(
        _employeeCodeMeta,
        employeeCode.isAcceptableOrUnknown(
          data['employee_code']!,
          _employeeCodeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_employeeCodeMeta);
    }
    if (data.containsKey('full_name')) {
      context.handle(
        _fullNameMeta,
        fullName.isAcceptableOrUnknown(data['full_name']!, _fullNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fullNameMeta);
    }
    if (data.containsKey('full_name_normalized')) {
      context.handle(
        _fullNameNormalizedMeta,
        fullNameNormalized.isAcceptableOrUnknown(
          data['full_name_normalized']!,
          _fullNameNormalizedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_fullNameNormalizedMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('department_id')) {
      context.handle(
        _departmentIdMeta,
        departmentId.isAcceptableOrUnknown(
          data['department_id']!,
          _departmentIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_departmentIdMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
        _roleMeta,
        role.isAcceptableOrUnknown(data['role']!, _roleMeta),
      );
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('presence')) {
      context.handle(
        _presenceMeta,
        presence.isAcceptableOrUnknown(data['presence']!, _presenceMeta),
      );
    }
    if (data.containsKey('position_id')) {
      context.handle(
        _positionIdMeta,
        positionId.isAcceptableOrUnknown(data['position_id']!, _positionIdMeta),
      );
    }
    if (data.containsKey('position_name')) {
      context.handle(
        _positionNameMeta,
        positionName.isAcceptableOrUnknown(
          data['position_name']!,
          _positionNameMeta,
        ),
      );
    }
    if (data.containsKey('avatar_version')) {
      context.handle(
        _avatarVersionMeta,
        avatarVersion.isAcceptableOrUnknown(
          data['avatar_version']!,
          _avatarVersionMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalUser map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalUser(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      employeeCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}employee_code'],
      )!,
      fullName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}full_name'],
      )!,
      fullNameNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}full_name_normalized'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      departmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}department_id'],
      )!,
      role: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}role'],
      )!,
      presence: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}presence'],
      )!,
      positionId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}position_id'],
      ),
      positionName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}position_name'],
      )!,
      avatarVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}avatar_version'],
      )!,
    );
  }

  @override
  $LocalUsersTable createAlias(String alias) {
    return $LocalUsersTable(attachedDatabase, alias);
  }
}

class LocalUser extends DataClass implements Insertable<LocalUser> {
  final String id;
  final String employeeCode;
  final String fullName;
  final String fullNameNormalized;
  final String title;
  final String departmentId;
  final String role;
  final String presence;
  final String? positionId;
  final String positionName;
  final int avatarVersion;
  const LocalUser({
    required this.id,
    required this.employeeCode,
    required this.fullName,
    required this.fullNameNormalized,
    required this.title,
    required this.departmentId,
    required this.role,
    required this.presence,
    this.positionId,
    required this.positionName,
    required this.avatarVersion,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['employee_code'] = Variable<String>(employeeCode);
    map['full_name'] = Variable<String>(fullName);
    map['full_name_normalized'] = Variable<String>(fullNameNormalized);
    map['title'] = Variable<String>(title);
    map['department_id'] = Variable<String>(departmentId);
    map['role'] = Variable<String>(role);
    map['presence'] = Variable<String>(presence);
    if (!nullToAbsent || positionId != null) {
      map['position_id'] = Variable<String>(positionId);
    }
    map['position_name'] = Variable<String>(positionName);
    map['avatar_version'] = Variable<int>(avatarVersion);
    return map;
  }

  LocalUsersCompanion toCompanion(bool nullToAbsent) {
    return LocalUsersCompanion(
      id: Value(id),
      employeeCode: Value(employeeCode),
      fullName: Value(fullName),
      fullNameNormalized: Value(fullNameNormalized),
      title: Value(title),
      departmentId: Value(departmentId),
      role: Value(role),
      presence: Value(presence),
      positionId: positionId == null && nullToAbsent
          ? const Value.absent()
          : Value(positionId),
      positionName: Value(positionName),
      avatarVersion: Value(avatarVersion),
    );
  }

  factory LocalUser.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalUser(
      id: serializer.fromJson<String>(json['id']),
      employeeCode: serializer.fromJson<String>(json['employeeCode']),
      fullName: serializer.fromJson<String>(json['fullName']),
      fullNameNormalized: serializer.fromJson<String>(
        json['fullNameNormalized'],
      ),
      title: serializer.fromJson<String>(json['title']),
      departmentId: serializer.fromJson<String>(json['departmentId']),
      role: serializer.fromJson<String>(json['role']),
      presence: serializer.fromJson<String>(json['presence']),
      positionId: serializer.fromJson<String?>(json['positionId']),
      positionName: serializer.fromJson<String>(json['positionName']),
      avatarVersion: serializer.fromJson<int>(json['avatarVersion']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'employeeCode': serializer.toJson<String>(employeeCode),
      'fullName': serializer.toJson<String>(fullName),
      'fullNameNormalized': serializer.toJson<String>(fullNameNormalized),
      'title': serializer.toJson<String>(title),
      'departmentId': serializer.toJson<String>(departmentId),
      'role': serializer.toJson<String>(role),
      'presence': serializer.toJson<String>(presence),
      'positionId': serializer.toJson<String?>(positionId),
      'positionName': serializer.toJson<String>(positionName),
      'avatarVersion': serializer.toJson<int>(avatarVersion),
    };
  }

  LocalUser copyWith({
    String? id,
    String? employeeCode,
    String? fullName,
    String? fullNameNormalized,
    String? title,
    String? departmentId,
    String? role,
    String? presence,
    Value<String?> positionId = const Value.absent(),
    String? positionName,
    int? avatarVersion,
  }) => LocalUser(
    id: id ?? this.id,
    employeeCode: employeeCode ?? this.employeeCode,
    fullName: fullName ?? this.fullName,
    fullNameNormalized: fullNameNormalized ?? this.fullNameNormalized,
    title: title ?? this.title,
    departmentId: departmentId ?? this.departmentId,
    role: role ?? this.role,
    presence: presence ?? this.presence,
    positionId: positionId.present ? positionId.value : this.positionId,
    positionName: positionName ?? this.positionName,
    avatarVersion: avatarVersion ?? this.avatarVersion,
  );
  LocalUser copyWithCompanion(LocalUsersCompanion data) {
    return LocalUser(
      id: data.id.present ? data.id.value : this.id,
      employeeCode: data.employeeCode.present
          ? data.employeeCode.value
          : this.employeeCode,
      fullName: data.fullName.present ? data.fullName.value : this.fullName,
      fullNameNormalized: data.fullNameNormalized.present
          ? data.fullNameNormalized.value
          : this.fullNameNormalized,
      title: data.title.present ? data.title.value : this.title,
      departmentId: data.departmentId.present
          ? data.departmentId.value
          : this.departmentId,
      role: data.role.present ? data.role.value : this.role,
      presence: data.presence.present ? data.presence.value : this.presence,
      positionId: data.positionId.present
          ? data.positionId.value
          : this.positionId,
      positionName: data.positionName.present
          ? data.positionName.value
          : this.positionName,
      avatarVersion: data.avatarVersion.present
          ? data.avatarVersion.value
          : this.avatarVersion,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalUser(')
          ..write('id: $id, ')
          ..write('employeeCode: $employeeCode, ')
          ..write('fullName: $fullName, ')
          ..write('fullNameNormalized: $fullNameNormalized, ')
          ..write('title: $title, ')
          ..write('departmentId: $departmentId, ')
          ..write('role: $role, ')
          ..write('presence: $presence, ')
          ..write('positionId: $positionId, ')
          ..write('positionName: $positionName, ')
          ..write('avatarVersion: $avatarVersion')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    employeeCode,
    fullName,
    fullNameNormalized,
    title,
    departmentId,
    role,
    presence,
    positionId,
    positionName,
    avatarVersion,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalUser &&
          other.id == this.id &&
          other.employeeCode == this.employeeCode &&
          other.fullName == this.fullName &&
          other.fullNameNormalized == this.fullNameNormalized &&
          other.title == this.title &&
          other.departmentId == this.departmentId &&
          other.role == this.role &&
          other.presence == this.presence &&
          other.positionId == this.positionId &&
          other.positionName == this.positionName &&
          other.avatarVersion == this.avatarVersion);
}

class LocalUsersCompanion extends UpdateCompanion<LocalUser> {
  final Value<String> id;
  final Value<String> employeeCode;
  final Value<String> fullName;
  final Value<String> fullNameNormalized;
  final Value<String> title;
  final Value<String> departmentId;
  final Value<String> role;
  final Value<String> presence;
  final Value<String?> positionId;
  final Value<String> positionName;
  final Value<int> avatarVersion;
  final Value<int> rowid;
  const LocalUsersCompanion({
    this.id = const Value.absent(),
    this.employeeCode = const Value.absent(),
    this.fullName = const Value.absent(),
    this.fullNameNormalized = const Value.absent(),
    this.title = const Value.absent(),
    this.departmentId = const Value.absent(),
    this.role = const Value.absent(),
    this.presence = const Value.absent(),
    this.positionId = const Value.absent(),
    this.positionName = const Value.absent(),
    this.avatarVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalUsersCompanion.insert({
    required String id,
    required String employeeCode,
    required String fullName,
    required String fullNameNormalized,
    this.title = const Value.absent(),
    required String departmentId,
    required String role,
    this.presence = const Value.absent(),
    this.positionId = const Value.absent(),
    this.positionName = const Value.absent(),
    this.avatarVersion = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       employeeCode = Value(employeeCode),
       fullName = Value(fullName),
       fullNameNormalized = Value(fullNameNormalized),
       departmentId = Value(departmentId),
       role = Value(role);
  static Insertable<LocalUser> custom({
    Expression<String>? id,
    Expression<String>? employeeCode,
    Expression<String>? fullName,
    Expression<String>? fullNameNormalized,
    Expression<String>? title,
    Expression<String>? departmentId,
    Expression<String>? role,
    Expression<String>? presence,
    Expression<String>? positionId,
    Expression<String>? positionName,
    Expression<int>? avatarVersion,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (employeeCode != null) 'employee_code': employeeCode,
      if (fullName != null) 'full_name': fullName,
      if (fullNameNormalized != null)
        'full_name_normalized': fullNameNormalized,
      if (title != null) 'title': title,
      if (departmentId != null) 'department_id': departmentId,
      if (role != null) 'role': role,
      if (presence != null) 'presence': presence,
      if (positionId != null) 'position_id': positionId,
      if (positionName != null) 'position_name': positionName,
      if (avatarVersion != null) 'avatar_version': avatarVersion,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalUsersCompanion copyWith({
    Value<String>? id,
    Value<String>? employeeCode,
    Value<String>? fullName,
    Value<String>? fullNameNormalized,
    Value<String>? title,
    Value<String>? departmentId,
    Value<String>? role,
    Value<String>? presence,
    Value<String?>? positionId,
    Value<String>? positionName,
    Value<int>? avatarVersion,
    Value<int>? rowid,
  }) {
    return LocalUsersCompanion(
      id: id ?? this.id,
      employeeCode: employeeCode ?? this.employeeCode,
      fullName: fullName ?? this.fullName,
      fullNameNormalized: fullNameNormalized ?? this.fullNameNormalized,
      title: title ?? this.title,
      departmentId: departmentId ?? this.departmentId,
      role: role ?? this.role,
      presence: presence ?? this.presence,
      positionId: positionId ?? this.positionId,
      positionName: positionName ?? this.positionName,
      avatarVersion: avatarVersion ?? this.avatarVersion,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (employeeCode.present) {
      map['employee_code'] = Variable<String>(employeeCode.value);
    }
    if (fullName.present) {
      map['full_name'] = Variable<String>(fullName.value);
    }
    if (fullNameNormalized.present) {
      map['full_name_normalized'] = Variable<String>(fullNameNormalized.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (departmentId.present) {
      map['department_id'] = Variable<String>(departmentId.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (presence.present) {
      map['presence'] = Variable<String>(presence.value);
    }
    if (positionId.present) {
      map['position_id'] = Variable<String>(positionId.value);
    }
    if (positionName.present) {
      map['position_name'] = Variable<String>(positionName.value);
    }
    if (avatarVersion.present) {
      map['avatar_version'] = Variable<int>(avatarVersion.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalUsersCompanion(')
          ..write('id: $id, ')
          ..write('employeeCode: $employeeCode, ')
          ..write('fullName: $fullName, ')
          ..write('fullNameNormalized: $fullNameNormalized, ')
          ..write('title: $title, ')
          ..write('departmentId: $departmentId, ')
          ..write('role: $role, ')
          ..write('presence: $presence, ')
          ..write('positionId: $positionId, ')
          ..write('positionName: $positionName, ')
          ..write('avatarVersion: $avatarVersion, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalConversationsTable extends LocalConversations
    with TableInfo<$LocalConversationsTable, LocalConversation> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalConversationsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _departmentIdMeta = const VerificationMeta(
    'departmentId',
  );
  @override
  late final GeneratedColumn<String> departmentId = GeneratedColumn<String>(
    'department_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _peerUserIdMeta = const VerificationMeta(
    'peerUserId',
  );
  @override
  late final GeneratedColumn<String> peerUserId = GeneratedColumn<String>(
    'peer_user_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isE2eeMeta = const VerificationMeta('isE2ee');
  @override
  late final GeneratedColumn<bool> isE2ee = GeneratedColumn<bool>(
    'is_e2ee',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_e2ee" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastSeqIdMeta = const VerificationMeta(
    'lastSeqId',
  );
  @override
  late final GeneratedColumn<int> lastSeqId = GeneratedColumn<int>(
    'last_seq_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _unreadCountMeta = const VerificationMeta(
    'unreadCount',
  );
  @override
  late final GeneratedColumn<int> unreadCount = GeneratedColumn<int>(
    'unread_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _pinnedMeta = const VerificationMeta('pinned');
  @override
  late final GeneratedColumn<bool> pinned = GeneratedColumn<bool>(
    'pinned',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("pinned" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _hasUrgentUnreadMeta = const VerificationMeta(
    'hasUrgentUnread',
  );
  @override
  late final GeneratedColumn<bool> hasUrgentUnread = GeneratedColumn<bool>(
    'has_urgent_unread',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("has_urgent_unread" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastMessagePreviewMeta =
      const VerificationMeta('lastMessagePreview');
  @override
  late final GeneratedColumn<String> lastMessagePreview =
      GeneratedColumn<String>(
        'last_message_preview',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _lastMessageAtMeta = const VerificationMeta(
    'lastMessageAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastMessageAt =
      GeneratedColumn<DateTime>(
        'last_message_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    type,
    title,
    departmentId,
    peerUserId,
    isE2ee,
    lastSeqId,
    unreadCount,
    pinned,
    hasUrgentUnread,
    lastMessagePreview,
    lastMessageAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_conversations';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalConversation> instance, {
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
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('department_id')) {
      context.handle(
        _departmentIdMeta,
        departmentId.isAcceptableOrUnknown(
          data['department_id']!,
          _departmentIdMeta,
        ),
      );
    }
    if (data.containsKey('peer_user_id')) {
      context.handle(
        _peerUserIdMeta,
        peerUserId.isAcceptableOrUnknown(
          data['peer_user_id']!,
          _peerUserIdMeta,
        ),
      );
    }
    if (data.containsKey('is_e2ee')) {
      context.handle(
        _isE2eeMeta,
        isE2ee.isAcceptableOrUnknown(data['is_e2ee']!, _isE2eeMeta),
      );
    }
    if (data.containsKey('last_seq_id')) {
      context.handle(
        _lastSeqIdMeta,
        lastSeqId.isAcceptableOrUnknown(data['last_seq_id']!, _lastSeqIdMeta),
      );
    }
    if (data.containsKey('unread_count')) {
      context.handle(
        _unreadCountMeta,
        unreadCount.isAcceptableOrUnknown(
          data['unread_count']!,
          _unreadCountMeta,
        ),
      );
    }
    if (data.containsKey('pinned')) {
      context.handle(
        _pinnedMeta,
        pinned.isAcceptableOrUnknown(data['pinned']!, _pinnedMeta),
      );
    }
    if (data.containsKey('has_urgent_unread')) {
      context.handle(
        _hasUrgentUnreadMeta,
        hasUrgentUnread.isAcceptableOrUnknown(
          data['has_urgent_unread']!,
          _hasUrgentUnreadMeta,
        ),
      );
    }
    if (data.containsKey('last_message_preview')) {
      context.handle(
        _lastMessagePreviewMeta,
        lastMessagePreview.isAcceptableOrUnknown(
          data['last_message_preview']!,
          _lastMessagePreviewMeta,
        ),
      );
    }
    if (data.containsKey('last_message_at')) {
      context.handle(
        _lastMessageAtMeta,
        lastMessageAt.isAcceptableOrUnknown(
          data['last_message_at']!,
          _lastMessageAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalConversation map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalConversation(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      type: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}type'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      departmentId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}department_id'],
      ),
      peerUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}peer_user_id'],
      ),
      isE2ee: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_e2ee'],
      )!,
      lastSeqId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_seq_id'],
      )!,
      unreadCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}unread_count'],
      )!,
      pinned: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}pinned'],
      )!,
      hasUrgentUnread: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}has_urgent_unread'],
      )!,
      lastMessagePreview: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_message_preview'],
      ),
      lastMessageAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_message_at'],
      ),
    );
  }

  @override
  $LocalConversationsTable createAlias(String alias) {
    return $LocalConversationsTable(attachedDatabase, alias);
  }
}

class LocalConversation extends DataClass
    implements Insertable<LocalConversation> {
  final String id;
  final String type;
  final String title;
  final String? departmentId;
  final String? peerUserId;
  final bool isE2ee;
  final int lastSeqId;
  final int unreadCount;
  final bool pinned;
  final bool hasUrgentUnread;
  final String? lastMessagePreview;
  final DateTime? lastMessageAt;
  const LocalConversation({
    required this.id,
    required this.type,
    required this.title,
    this.departmentId,
    this.peerUserId,
    required this.isE2ee,
    required this.lastSeqId,
    required this.unreadCount,
    required this.pinned,
    required this.hasUrgentUnread,
    this.lastMessagePreview,
    this.lastMessageAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || departmentId != null) {
      map['department_id'] = Variable<String>(departmentId);
    }
    if (!nullToAbsent || peerUserId != null) {
      map['peer_user_id'] = Variable<String>(peerUserId);
    }
    map['is_e2ee'] = Variable<bool>(isE2ee);
    map['last_seq_id'] = Variable<int>(lastSeqId);
    map['unread_count'] = Variable<int>(unreadCount);
    map['pinned'] = Variable<bool>(pinned);
    map['has_urgent_unread'] = Variable<bool>(hasUrgentUnread);
    if (!nullToAbsent || lastMessagePreview != null) {
      map['last_message_preview'] = Variable<String>(lastMessagePreview);
    }
    if (!nullToAbsent || lastMessageAt != null) {
      map['last_message_at'] = Variable<DateTime>(lastMessageAt);
    }
    return map;
  }

  LocalConversationsCompanion toCompanion(bool nullToAbsent) {
    return LocalConversationsCompanion(
      id: Value(id),
      type: Value(type),
      title: Value(title),
      departmentId: departmentId == null && nullToAbsent
          ? const Value.absent()
          : Value(departmentId),
      peerUserId: peerUserId == null && nullToAbsent
          ? const Value.absent()
          : Value(peerUserId),
      isE2ee: Value(isE2ee),
      lastSeqId: Value(lastSeqId),
      unreadCount: Value(unreadCount),
      pinned: Value(pinned),
      hasUrgentUnread: Value(hasUrgentUnread),
      lastMessagePreview: lastMessagePreview == null && nullToAbsent
          ? const Value.absent()
          : Value(lastMessagePreview),
      lastMessageAt: lastMessageAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastMessageAt),
    );
  }

  factory LocalConversation.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalConversation(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      title: serializer.fromJson<String>(json['title']),
      departmentId: serializer.fromJson<String?>(json['departmentId']),
      peerUserId: serializer.fromJson<String?>(json['peerUserId']),
      isE2ee: serializer.fromJson<bool>(json['isE2ee']),
      lastSeqId: serializer.fromJson<int>(json['lastSeqId']),
      unreadCount: serializer.fromJson<int>(json['unreadCount']),
      pinned: serializer.fromJson<bool>(json['pinned']),
      hasUrgentUnread: serializer.fromJson<bool>(json['hasUrgentUnread']),
      lastMessagePreview: serializer.fromJson<String?>(
        json['lastMessagePreview'],
      ),
      lastMessageAt: serializer.fromJson<DateTime?>(json['lastMessageAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'title': serializer.toJson<String>(title),
      'departmentId': serializer.toJson<String?>(departmentId),
      'peerUserId': serializer.toJson<String?>(peerUserId),
      'isE2ee': serializer.toJson<bool>(isE2ee),
      'lastSeqId': serializer.toJson<int>(lastSeqId),
      'unreadCount': serializer.toJson<int>(unreadCount),
      'pinned': serializer.toJson<bool>(pinned),
      'hasUrgentUnread': serializer.toJson<bool>(hasUrgentUnread),
      'lastMessagePreview': serializer.toJson<String?>(lastMessagePreview),
      'lastMessageAt': serializer.toJson<DateTime?>(lastMessageAt),
    };
  }

  LocalConversation copyWith({
    String? id,
    String? type,
    String? title,
    Value<String?> departmentId = const Value.absent(),
    Value<String?> peerUserId = const Value.absent(),
    bool? isE2ee,
    int? lastSeqId,
    int? unreadCount,
    bool? pinned,
    bool? hasUrgentUnread,
    Value<String?> lastMessagePreview = const Value.absent(),
    Value<DateTime?> lastMessageAt = const Value.absent(),
  }) => LocalConversation(
    id: id ?? this.id,
    type: type ?? this.type,
    title: title ?? this.title,
    departmentId: departmentId.present ? departmentId.value : this.departmentId,
    peerUserId: peerUserId.present ? peerUserId.value : this.peerUserId,
    isE2ee: isE2ee ?? this.isE2ee,
    lastSeqId: lastSeqId ?? this.lastSeqId,
    unreadCount: unreadCount ?? this.unreadCount,
    pinned: pinned ?? this.pinned,
    hasUrgentUnread: hasUrgentUnread ?? this.hasUrgentUnread,
    lastMessagePreview: lastMessagePreview.present
        ? lastMessagePreview.value
        : this.lastMessagePreview,
    lastMessageAt: lastMessageAt.present
        ? lastMessageAt.value
        : this.lastMessageAt,
  );
  LocalConversation copyWithCompanion(LocalConversationsCompanion data) {
    return LocalConversation(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      title: data.title.present ? data.title.value : this.title,
      departmentId: data.departmentId.present
          ? data.departmentId.value
          : this.departmentId,
      peerUserId: data.peerUserId.present
          ? data.peerUserId.value
          : this.peerUserId,
      isE2ee: data.isE2ee.present ? data.isE2ee.value : this.isE2ee,
      lastSeqId: data.lastSeqId.present ? data.lastSeqId.value : this.lastSeqId,
      unreadCount: data.unreadCount.present
          ? data.unreadCount.value
          : this.unreadCount,
      pinned: data.pinned.present ? data.pinned.value : this.pinned,
      hasUrgentUnread: data.hasUrgentUnread.present
          ? data.hasUrgentUnread.value
          : this.hasUrgentUnread,
      lastMessagePreview: data.lastMessagePreview.present
          ? data.lastMessagePreview.value
          : this.lastMessagePreview,
      lastMessageAt: data.lastMessageAt.present
          ? data.lastMessageAt.value
          : this.lastMessageAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalConversation(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('title: $title, ')
          ..write('departmentId: $departmentId, ')
          ..write('peerUserId: $peerUserId, ')
          ..write('isE2ee: $isE2ee, ')
          ..write('lastSeqId: $lastSeqId, ')
          ..write('unreadCount: $unreadCount, ')
          ..write('pinned: $pinned, ')
          ..write('hasUrgentUnread: $hasUrgentUnread, ')
          ..write('lastMessagePreview: $lastMessagePreview, ')
          ..write('lastMessageAt: $lastMessageAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    type,
    title,
    departmentId,
    peerUserId,
    isE2ee,
    lastSeqId,
    unreadCount,
    pinned,
    hasUrgentUnread,
    lastMessagePreview,
    lastMessageAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalConversation &&
          other.id == this.id &&
          other.type == this.type &&
          other.title == this.title &&
          other.departmentId == this.departmentId &&
          other.peerUserId == this.peerUserId &&
          other.isE2ee == this.isE2ee &&
          other.lastSeqId == this.lastSeqId &&
          other.unreadCount == this.unreadCount &&
          other.pinned == this.pinned &&
          other.hasUrgentUnread == this.hasUrgentUnread &&
          other.lastMessagePreview == this.lastMessagePreview &&
          other.lastMessageAt == this.lastMessageAt);
}

class LocalConversationsCompanion extends UpdateCompanion<LocalConversation> {
  final Value<String> id;
  final Value<String> type;
  final Value<String> title;
  final Value<String?> departmentId;
  final Value<String?> peerUserId;
  final Value<bool> isE2ee;
  final Value<int> lastSeqId;
  final Value<int> unreadCount;
  final Value<bool> pinned;
  final Value<bool> hasUrgentUnread;
  final Value<String?> lastMessagePreview;
  final Value<DateTime?> lastMessageAt;
  final Value<int> rowid;
  const LocalConversationsCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.title = const Value.absent(),
    this.departmentId = const Value.absent(),
    this.peerUserId = const Value.absent(),
    this.isE2ee = const Value.absent(),
    this.lastSeqId = const Value.absent(),
    this.unreadCount = const Value.absent(),
    this.pinned = const Value.absent(),
    this.hasUrgentUnread = const Value.absent(),
    this.lastMessagePreview = const Value.absent(),
    this.lastMessageAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalConversationsCompanion.insert({
    required String id,
    required String type,
    required String title,
    this.departmentId = const Value.absent(),
    this.peerUserId = const Value.absent(),
    this.isE2ee = const Value.absent(),
    this.lastSeqId = const Value.absent(),
    this.unreadCount = const Value.absent(),
    this.pinned = const Value.absent(),
    this.hasUrgentUnread = const Value.absent(),
    this.lastMessagePreview = const Value.absent(),
    this.lastMessageAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       type = Value(type),
       title = Value(title);
  static Insertable<LocalConversation> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<String>? title,
    Expression<String>? departmentId,
    Expression<String>? peerUserId,
    Expression<bool>? isE2ee,
    Expression<int>? lastSeqId,
    Expression<int>? unreadCount,
    Expression<bool>? pinned,
    Expression<bool>? hasUrgentUnread,
    Expression<String>? lastMessagePreview,
    Expression<DateTime>? lastMessageAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (title != null) 'title': title,
      if (departmentId != null) 'department_id': departmentId,
      if (peerUserId != null) 'peer_user_id': peerUserId,
      if (isE2ee != null) 'is_e2ee': isE2ee,
      if (lastSeqId != null) 'last_seq_id': lastSeqId,
      if (unreadCount != null) 'unread_count': unreadCount,
      if (pinned != null) 'pinned': pinned,
      if (hasUrgentUnread != null) 'has_urgent_unread': hasUrgentUnread,
      if (lastMessagePreview != null)
        'last_message_preview': lastMessagePreview,
      if (lastMessageAt != null) 'last_message_at': lastMessageAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalConversationsCompanion copyWith({
    Value<String>? id,
    Value<String>? type,
    Value<String>? title,
    Value<String?>? departmentId,
    Value<String?>? peerUserId,
    Value<bool>? isE2ee,
    Value<int>? lastSeqId,
    Value<int>? unreadCount,
    Value<bool>? pinned,
    Value<bool>? hasUrgentUnread,
    Value<String?>? lastMessagePreview,
    Value<DateTime?>? lastMessageAt,
    Value<int>? rowid,
  }) {
    return LocalConversationsCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      title: title ?? this.title,
      departmentId: departmentId ?? this.departmentId,
      peerUserId: peerUserId ?? this.peerUserId,
      isE2ee: isE2ee ?? this.isE2ee,
      lastSeqId: lastSeqId ?? this.lastSeqId,
      unreadCount: unreadCount ?? this.unreadCount,
      pinned: pinned ?? this.pinned,
      hasUrgentUnread: hasUrgentUnread ?? this.hasUrgentUnread,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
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
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (departmentId.present) {
      map['department_id'] = Variable<String>(departmentId.value);
    }
    if (peerUserId.present) {
      map['peer_user_id'] = Variable<String>(peerUserId.value);
    }
    if (isE2ee.present) {
      map['is_e2ee'] = Variable<bool>(isE2ee.value);
    }
    if (lastSeqId.present) {
      map['last_seq_id'] = Variable<int>(lastSeqId.value);
    }
    if (unreadCount.present) {
      map['unread_count'] = Variable<int>(unreadCount.value);
    }
    if (pinned.present) {
      map['pinned'] = Variable<bool>(pinned.value);
    }
    if (hasUrgentUnread.present) {
      map['has_urgent_unread'] = Variable<bool>(hasUrgentUnread.value);
    }
    if (lastMessagePreview.present) {
      map['last_message_preview'] = Variable<String>(lastMessagePreview.value);
    }
    if (lastMessageAt.present) {
      map['last_message_at'] = Variable<DateTime>(lastMessageAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalConversationsCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('title: $title, ')
          ..write('departmentId: $departmentId, ')
          ..write('peerUserId: $peerUserId, ')
          ..write('isE2ee: $isE2ee, ')
          ..write('lastSeqId: $lastSeqId, ')
          ..write('unreadCount: $unreadCount, ')
          ..write('pinned: $pinned, ')
          ..write('hasUrgentUnread: $hasUrgentUnread, ')
          ..write('lastMessagePreview: $lastMessagePreview, ')
          ..write('lastMessageAt: $lastMessageAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalMessagesTable extends LocalMessages
    with TableInfo<$LocalMessagesTable, LocalMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _conversationIdMeta = const VerificationMeta(
    'conversationId',
  );
  @override
  late final GeneratedColumn<String> conversationId = GeneratedColumn<String>(
    'conversation_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _clientMsgIdMeta = const VerificationMeta(
    'clientMsgId',
  );
  @override
  late final GeneratedColumn<String> clientMsgId = GeneratedColumn<String>(
    'client_msg_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _senderIdMeta = const VerificationMeta(
    'senderId',
  );
  @override
  late final GeneratedColumn<String> senderId = GeneratedColumn<String>(
    'sender_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _senderNameMeta = const VerificationMeta(
    'senderName',
  );
  @override
  late final GeneratedColumn<String> senderName = GeneratedColumn<String>(
    'sender_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _seqIdMeta = const VerificationMeta('seqId');
  @override
  late final GeneratedColumn<int> seqId = GeneratedColumn<int>(
    'seq_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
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
  static const VerificationMeta _bodyJsonMeta = const VerificationMeta(
    'bodyJson',
  );
  @override
  late final GeneratedColumn<String> bodyJson = GeneratedColumn<String>(
    'body_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _searchTextMeta = const VerificationMeta(
    'searchText',
  );
  @override
  late final GeneratedColumn<String> searchText = GeneratedColumn<String>(
    'search_text',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _searchNormalizedMeta = const VerificationMeta(
    'searchNormalized',
  );
  @override
  late final GeneratedColumn<String> searchNormalized = GeneratedColumn<String>(
    'search_normalized',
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
  static const VerificationMeta _replyToIdMeta = const VerificationMeta(
    'replyToId',
  );
  @override
  late final GeneratedColumn<String> replyToId = GeneratedColumn<String>(
    'reply_to_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _isUrgentMeta = const VerificationMeta(
    'isUrgent',
  );
  @override
  late final GeneratedColumn<bool> isUrgent = GeneratedColumn<bool>(
    'is_urgent',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_urgent" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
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
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    conversationId,
    clientMsgId,
    senderId,
    senderName,
    seqId,
    kind,
    bodyJson,
    searchText,
    searchNormalized,
    status,
    replyToId,
    isUrgent,
    createdAt,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalMessage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
        _conversationIdMeta,
        conversationId.isAcceptableOrUnknown(
          data['conversation_id']!,
          _conversationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_conversationIdMeta);
    }
    if (data.containsKey('client_msg_id')) {
      context.handle(
        _clientMsgIdMeta,
        clientMsgId.isAcceptableOrUnknown(
          data['client_msg_id']!,
          _clientMsgIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_clientMsgIdMeta);
    }
    if (data.containsKey('sender_id')) {
      context.handle(
        _senderIdMeta,
        senderId.isAcceptableOrUnknown(data['sender_id']!, _senderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_senderIdMeta);
    }
    if (data.containsKey('sender_name')) {
      context.handle(
        _senderNameMeta,
        senderName.isAcceptableOrUnknown(data['sender_name']!, _senderNameMeta),
      );
    } else if (isInserting) {
      context.missing(_senderNameMeta);
    }
    if (data.containsKey('seq_id')) {
      context.handle(
        _seqIdMeta,
        seqId.isAcceptableOrUnknown(data['seq_id']!, _seqIdMeta),
      );
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('body_json')) {
      context.handle(
        _bodyJsonMeta,
        bodyJson.isAcceptableOrUnknown(data['body_json']!, _bodyJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyJsonMeta);
    }
    if (data.containsKey('search_text')) {
      context.handle(
        _searchTextMeta,
        searchText.isAcceptableOrUnknown(data['search_text']!, _searchTextMeta),
      );
    } else if (isInserting) {
      context.missing(_searchTextMeta);
    }
    if (data.containsKey('search_normalized')) {
      context.handle(
        _searchNormalizedMeta,
        searchNormalized.isAcceptableOrUnknown(
          data['search_normalized']!,
          _searchNormalizedMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_searchNormalizedMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('reply_to_id')) {
      context.handle(
        _replyToIdMeta,
        replyToId.isAcceptableOrUnknown(data['reply_to_id']!, _replyToIdMeta),
      );
    }
    if (data.containsKey('is_urgent')) {
      context.handle(
        _isUrgentMeta,
        isUrgent.isAcceptableOrUnknown(data['is_urgent']!, _isUrgentMeta),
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
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalMessage(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      conversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversation_id'],
      )!,
      clientMsgId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_msg_id'],
      )!,
      senderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender_id'],
      )!,
      senderName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}sender_name'],
      )!,
      seqId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seq_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      bodyJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body_json'],
      )!,
      searchText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}search_text'],
      )!,
      searchNormalized: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}search_normalized'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      replyToId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reply_to_id'],
      ),
      isUrgent: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_urgent'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $LocalMessagesTable createAlias(String alias) {
    return $LocalMessagesTable(attachedDatabase, alias);
  }
}

class LocalMessage extends DataClass implements Insertable<LocalMessage> {
  final String id;
  final String conversationId;
  final String clientMsgId;
  final String senderId;
  final String senderName;
  final int seqId;
  final String kind;
  final String bodyJson;
  final String searchText;
  final String searchNormalized;
  final String status;
  final String? replyToId;
  final bool isUrgent;
  final DateTime createdAt;
  final int createdAtMs;
  const LocalMessage({
    required this.id,
    required this.conversationId,
    required this.clientMsgId,
    required this.senderId,
    required this.senderName,
    required this.seqId,
    required this.kind,
    required this.bodyJson,
    required this.searchText,
    required this.searchNormalized,
    required this.status,
    this.replyToId,
    required this.isUrgent,
    required this.createdAt,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conversation_id'] = Variable<String>(conversationId);
    map['client_msg_id'] = Variable<String>(clientMsgId);
    map['sender_id'] = Variable<String>(senderId);
    map['sender_name'] = Variable<String>(senderName);
    map['seq_id'] = Variable<int>(seqId);
    map['kind'] = Variable<String>(kind);
    map['body_json'] = Variable<String>(bodyJson);
    map['search_text'] = Variable<String>(searchText);
    map['search_normalized'] = Variable<String>(searchNormalized);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || replyToId != null) {
      map['reply_to_id'] = Variable<String>(replyToId);
    }
    map['is_urgent'] = Variable<bool>(isUrgent);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  LocalMessagesCompanion toCompanion(bool nullToAbsent) {
    return LocalMessagesCompanion(
      id: Value(id),
      conversationId: Value(conversationId),
      clientMsgId: Value(clientMsgId),
      senderId: Value(senderId),
      senderName: Value(senderName),
      seqId: Value(seqId),
      kind: Value(kind),
      bodyJson: Value(bodyJson),
      searchText: Value(searchText),
      searchNormalized: Value(searchNormalized),
      status: Value(status),
      replyToId: replyToId == null && nullToAbsent
          ? const Value.absent()
          : Value(replyToId),
      isUrgent: Value(isUrgent),
      createdAt: Value(createdAt),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory LocalMessage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalMessage(
      id: serializer.fromJson<String>(json['id']),
      conversationId: serializer.fromJson<String>(json['conversationId']),
      clientMsgId: serializer.fromJson<String>(json['clientMsgId']),
      senderId: serializer.fromJson<String>(json['senderId']),
      senderName: serializer.fromJson<String>(json['senderName']),
      seqId: serializer.fromJson<int>(json['seqId']),
      kind: serializer.fromJson<String>(json['kind']),
      bodyJson: serializer.fromJson<String>(json['bodyJson']),
      searchText: serializer.fromJson<String>(json['searchText']),
      searchNormalized: serializer.fromJson<String>(json['searchNormalized']),
      status: serializer.fromJson<String>(json['status']),
      replyToId: serializer.fromJson<String?>(json['replyToId']),
      isUrgent: serializer.fromJson<bool>(json['isUrgent']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'conversationId': serializer.toJson<String>(conversationId),
      'clientMsgId': serializer.toJson<String>(clientMsgId),
      'senderId': serializer.toJson<String>(senderId),
      'senderName': serializer.toJson<String>(senderName),
      'seqId': serializer.toJson<int>(seqId),
      'kind': serializer.toJson<String>(kind),
      'bodyJson': serializer.toJson<String>(bodyJson),
      'searchText': serializer.toJson<String>(searchText),
      'searchNormalized': serializer.toJson<String>(searchNormalized),
      'status': serializer.toJson<String>(status),
      'replyToId': serializer.toJson<String?>(replyToId),
      'isUrgent': serializer.toJson<bool>(isUrgent),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  LocalMessage copyWith({
    String? id,
    String? conversationId,
    String? clientMsgId,
    String? senderId,
    String? senderName,
    int? seqId,
    String? kind,
    String? bodyJson,
    String? searchText,
    String? searchNormalized,
    String? status,
    Value<String?> replyToId = const Value.absent(),
    bool? isUrgent,
    DateTime? createdAt,
    int? createdAtMs,
  }) => LocalMessage(
    id: id ?? this.id,
    conversationId: conversationId ?? this.conversationId,
    clientMsgId: clientMsgId ?? this.clientMsgId,
    senderId: senderId ?? this.senderId,
    senderName: senderName ?? this.senderName,
    seqId: seqId ?? this.seqId,
    kind: kind ?? this.kind,
    bodyJson: bodyJson ?? this.bodyJson,
    searchText: searchText ?? this.searchText,
    searchNormalized: searchNormalized ?? this.searchNormalized,
    status: status ?? this.status,
    replyToId: replyToId.present ? replyToId.value : this.replyToId,
    isUrgent: isUrgent ?? this.isUrgent,
    createdAt: createdAt ?? this.createdAt,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  LocalMessage copyWithCompanion(LocalMessagesCompanion data) {
    return LocalMessage(
      id: data.id.present ? data.id.value : this.id,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      clientMsgId: data.clientMsgId.present
          ? data.clientMsgId.value
          : this.clientMsgId,
      senderId: data.senderId.present ? data.senderId.value : this.senderId,
      senderName: data.senderName.present
          ? data.senderName.value
          : this.senderName,
      seqId: data.seqId.present ? data.seqId.value : this.seqId,
      kind: data.kind.present ? data.kind.value : this.kind,
      bodyJson: data.bodyJson.present ? data.bodyJson.value : this.bodyJson,
      searchText: data.searchText.present
          ? data.searchText.value
          : this.searchText,
      searchNormalized: data.searchNormalized.present
          ? data.searchNormalized.value
          : this.searchNormalized,
      status: data.status.present ? data.status.value : this.status,
      replyToId: data.replyToId.present ? data.replyToId.value : this.replyToId,
      isUrgent: data.isUrgent.present ? data.isUrgent.value : this.isUrgent,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalMessage(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('clientMsgId: $clientMsgId, ')
          ..write('senderId: $senderId, ')
          ..write('senderName: $senderName, ')
          ..write('seqId: $seqId, ')
          ..write('kind: $kind, ')
          ..write('bodyJson: $bodyJson, ')
          ..write('searchText: $searchText, ')
          ..write('searchNormalized: $searchNormalized, ')
          ..write('status: $status, ')
          ..write('replyToId: $replyToId, ')
          ..write('isUrgent: $isUrgent, ')
          ..write('createdAt: $createdAt, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    conversationId,
    clientMsgId,
    senderId,
    senderName,
    seqId,
    kind,
    bodyJson,
    searchText,
    searchNormalized,
    status,
    replyToId,
    isUrgent,
    createdAt,
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalMessage &&
          other.id == this.id &&
          other.conversationId == this.conversationId &&
          other.clientMsgId == this.clientMsgId &&
          other.senderId == this.senderId &&
          other.senderName == this.senderName &&
          other.seqId == this.seqId &&
          other.kind == this.kind &&
          other.bodyJson == this.bodyJson &&
          other.searchText == this.searchText &&
          other.searchNormalized == this.searchNormalized &&
          other.status == this.status &&
          other.replyToId == this.replyToId &&
          other.isUrgent == this.isUrgent &&
          other.createdAt == this.createdAt &&
          other.createdAtMs == this.createdAtMs);
}

class LocalMessagesCompanion extends UpdateCompanion<LocalMessage> {
  final Value<String> id;
  final Value<String> conversationId;
  final Value<String> clientMsgId;
  final Value<String> senderId;
  final Value<String> senderName;
  final Value<int> seqId;
  final Value<String> kind;
  final Value<String> bodyJson;
  final Value<String> searchText;
  final Value<String> searchNormalized;
  final Value<String> status;
  final Value<String?> replyToId;
  final Value<bool> isUrgent;
  final Value<DateTime> createdAt;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const LocalMessagesCompanion({
    this.id = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.clientMsgId = const Value.absent(),
    this.senderId = const Value.absent(),
    this.senderName = const Value.absent(),
    this.seqId = const Value.absent(),
    this.kind = const Value.absent(),
    this.bodyJson = const Value.absent(),
    this.searchText = const Value.absent(),
    this.searchNormalized = const Value.absent(),
    this.status = const Value.absent(),
    this.replyToId = const Value.absent(),
    this.isUrgent = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalMessagesCompanion.insert({
    required String id,
    required String conversationId,
    required String clientMsgId,
    required String senderId,
    required String senderName,
    this.seqId = const Value.absent(),
    required String kind,
    required String bodyJson,
    required String searchText,
    required String searchNormalized,
    required String status,
    this.replyToId = const Value.absent(),
    this.isUrgent = const Value.absent(),
    required DateTime createdAt,
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       conversationId = Value(conversationId),
       clientMsgId = Value(clientMsgId),
       senderId = Value(senderId),
       senderName = Value(senderName),
       kind = Value(kind),
       bodyJson = Value(bodyJson),
       searchText = Value(searchText),
       searchNormalized = Value(searchNormalized),
       status = Value(status),
       createdAt = Value(createdAt);
  static Insertable<LocalMessage> custom({
    Expression<String>? id,
    Expression<String>? conversationId,
    Expression<String>? clientMsgId,
    Expression<String>? senderId,
    Expression<String>? senderName,
    Expression<int>? seqId,
    Expression<String>? kind,
    Expression<String>? bodyJson,
    Expression<String>? searchText,
    Expression<String>? searchNormalized,
    Expression<String>? status,
    Expression<String>? replyToId,
    Expression<bool>? isUrgent,
    Expression<DateTime>? createdAt,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (conversationId != null) 'conversation_id': conversationId,
      if (clientMsgId != null) 'client_msg_id': clientMsgId,
      if (senderId != null) 'sender_id': senderId,
      if (senderName != null) 'sender_name': senderName,
      if (seqId != null) 'seq_id': seqId,
      if (kind != null) 'kind': kind,
      if (bodyJson != null) 'body_json': bodyJson,
      if (searchText != null) 'search_text': searchText,
      if (searchNormalized != null) 'search_normalized': searchNormalized,
      if (status != null) 'status': status,
      if (replyToId != null) 'reply_to_id': replyToId,
      if (isUrgent != null) 'is_urgent': isUrgent,
      if (createdAt != null) 'created_at': createdAt,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalMessagesCompanion copyWith({
    Value<String>? id,
    Value<String>? conversationId,
    Value<String>? clientMsgId,
    Value<String>? senderId,
    Value<String>? senderName,
    Value<int>? seqId,
    Value<String>? kind,
    Value<String>? bodyJson,
    Value<String>? searchText,
    Value<String>? searchNormalized,
    Value<String>? status,
    Value<String?>? replyToId,
    Value<bool>? isUrgent,
    Value<DateTime>? createdAt,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return LocalMessagesCompanion(
      id: id ?? this.id,
      conversationId: conversationId ?? this.conversationId,
      clientMsgId: clientMsgId ?? this.clientMsgId,
      senderId: senderId ?? this.senderId,
      senderName: senderName ?? this.senderName,
      seqId: seqId ?? this.seqId,
      kind: kind ?? this.kind,
      bodyJson: bodyJson ?? this.bodyJson,
      searchText: searchText ?? this.searchText,
      searchNormalized: searchNormalized ?? this.searchNormalized,
      status: status ?? this.status,
      replyToId: replyToId ?? this.replyToId,
      isUrgent: isUrgent ?? this.isUrgent,
      createdAt: createdAt ?? this.createdAt,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<String>(conversationId.value);
    }
    if (clientMsgId.present) {
      map['client_msg_id'] = Variable<String>(clientMsgId.value);
    }
    if (senderId.present) {
      map['sender_id'] = Variable<String>(senderId.value);
    }
    if (senderName.present) {
      map['sender_name'] = Variable<String>(senderName.value);
    }
    if (seqId.present) {
      map['seq_id'] = Variable<int>(seqId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (bodyJson.present) {
      map['body_json'] = Variable<String>(bodyJson.value);
    }
    if (searchText.present) {
      map['search_text'] = Variable<String>(searchText.value);
    }
    if (searchNormalized.present) {
      map['search_normalized'] = Variable<String>(searchNormalized.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (replyToId.present) {
      map['reply_to_id'] = Variable<String>(replyToId.value);
    }
    if (isUrgent.present) {
      map['is_urgent'] = Variable<bool>(isUrgent.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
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
    return (StringBuffer('LocalMessagesCompanion(')
          ..write('id: $id, ')
          ..write('conversationId: $conversationId, ')
          ..write('clientMsgId: $clientMsgId, ')
          ..write('senderId: $senderId, ')
          ..write('senderName: $senderName, ')
          ..write('seqId: $seqId, ')
          ..write('kind: $kind, ')
          ..write('bodyJson: $bodyJson, ')
          ..write('searchText: $searchText, ')
          ..write('searchNormalized: $searchNormalized, ')
          ..write('status: $status, ')
          ..write('replyToId: $replyToId, ')
          ..write('isUrgent: $isUrgent, ')
          ..write('createdAt: $createdAt, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalOutboxQueueTable extends LocalOutboxQueue
    with TableInfo<$LocalOutboxQueueTable, LocalOutboxQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalOutboxQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _clientMsgIdMeta = const VerificationMeta(
    'clientMsgId',
  );
  @override
  late final GeneratedColumn<String> clientMsgId = GeneratedColumn<String>(
    'client_msg_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _conversationIdMeta = const VerificationMeta(
    'conversationId',
  );
  @override
  late final GeneratedColumn<String> conversationId = GeneratedColumn<String>(
    'conversation_id',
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
  static const VerificationMeta _retryCountMeta = const VerificationMeta(
    'retryCount',
  );
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
    'retry_count',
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
  @override
  List<GeneratedColumn> get $columns => [
    id,
    clientMsgId,
    conversationId,
    payloadJson,
    retryCount,
    createdAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_outbox_queue';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalOutboxQueueData> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('client_msg_id')) {
      context.handle(
        _clientMsgIdMeta,
        clientMsgId.isAcceptableOrUnknown(
          data['client_msg_id']!,
          _clientMsgIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_clientMsgIdMeta);
    }
    if (data.containsKey('conversation_id')) {
      context.handle(
        _conversationIdMeta,
        conversationId.isAcceptableOrUnknown(
          data['conversation_id']!,
          _conversationIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_conversationIdMeta);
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
    if (data.containsKey('retry_count')) {
      context.handle(
        _retryCountMeta,
        retryCount.isAcceptableOrUnknown(data['retry_count']!, _retryCountMeta),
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
  LocalOutboxQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalOutboxQueueData(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      clientMsgId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}client_msg_id'],
      )!,
      conversationId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conversation_id'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      retryCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}retry_count'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $LocalOutboxQueueTable createAlias(String alias) {
    return $LocalOutboxQueueTable(attachedDatabase, alias);
  }
}

class LocalOutboxQueueData extends DataClass
    implements Insertable<LocalOutboxQueueData> {
  final int id;
  final String clientMsgId;
  final String conversationId;
  final String payloadJson;
  final int retryCount;
  final DateTime createdAt;
  const LocalOutboxQueueData({
    required this.id,
    required this.clientMsgId,
    required this.conversationId,
    required this.payloadJson,
    required this.retryCount,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['client_msg_id'] = Variable<String>(clientMsgId);
    map['conversation_id'] = Variable<String>(conversationId);
    map['payload_json'] = Variable<String>(payloadJson);
    map['retry_count'] = Variable<int>(retryCount);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  LocalOutboxQueueCompanion toCompanion(bool nullToAbsent) {
    return LocalOutboxQueueCompanion(
      id: Value(id),
      clientMsgId: Value(clientMsgId),
      conversationId: Value(conversationId),
      payloadJson: Value(payloadJson),
      retryCount: Value(retryCount),
      createdAt: Value(createdAt),
    );
  }

  factory LocalOutboxQueueData.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalOutboxQueueData(
      id: serializer.fromJson<int>(json['id']),
      clientMsgId: serializer.fromJson<String>(json['clientMsgId']),
      conversationId: serializer.fromJson<String>(json['conversationId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'clientMsgId': serializer.toJson<String>(clientMsgId),
      'conversationId': serializer.toJson<String>(conversationId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'retryCount': serializer.toJson<int>(retryCount),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  LocalOutboxQueueData copyWith({
    int? id,
    String? clientMsgId,
    String? conversationId,
    String? payloadJson,
    int? retryCount,
    DateTime? createdAt,
  }) => LocalOutboxQueueData(
    id: id ?? this.id,
    clientMsgId: clientMsgId ?? this.clientMsgId,
    conversationId: conversationId ?? this.conversationId,
    payloadJson: payloadJson ?? this.payloadJson,
    retryCount: retryCount ?? this.retryCount,
    createdAt: createdAt ?? this.createdAt,
  );
  LocalOutboxQueueData copyWithCompanion(LocalOutboxQueueCompanion data) {
    return LocalOutboxQueueData(
      id: data.id.present ? data.id.value : this.id,
      clientMsgId: data.clientMsgId.present
          ? data.clientMsgId.value
          : this.clientMsgId,
      conversationId: data.conversationId.present
          ? data.conversationId.value
          : this.conversationId,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      retryCount: data.retryCount.present
          ? data.retryCount.value
          : this.retryCount,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalOutboxQueueData(')
          ..write('id: $id, ')
          ..write('clientMsgId: $clientMsgId, ')
          ..write('conversationId: $conversationId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('retryCount: $retryCount, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    clientMsgId,
    conversationId,
    payloadJson,
    retryCount,
    createdAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalOutboxQueueData &&
          other.id == this.id &&
          other.clientMsgId == this.clientMsgId &&
          other.conversationId == this.conversationId &&
          other.payloadJson == this.payloadJson &&
          other.retryCount == this.retryCount &&
          other.createdAt == this.createdAt);
}

class LocalOutboxQueueCompanion extends UpdateCompanion<LocalOutboxQueueData> {
  final Value<int> id;
  final Value<String> clientMsgId;
  final Value<String> conversationId;
  final Value<String> payloadJson;
  final Value<int> retryCount;
  final Value<DateTime> createdAt;
  const LocalOutboxQueueCompanion({
    this.id = const Value.absent(),
    this.clientMsgId = const Value.absent(),
    this.conversationId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  LocalOutboxQueueCompanion.insert({
    this.id = const Value.absent(),
    required String clientMsgId,
    required String conversationId,
    required String payloadJson,
    this.retryCount = const Value.absent(),
    required DateTime createdAt,
  }) : clientMsgId = Value(clientMsgId),
       conversationId = Value(conversationId),
       payloadJson = Value(payloadJson),
       createdAt = Value(createdAt);
  static Insertable<LocalOutboxQueueData> custom({
    Expression<int>? id,
    Expression<String>? clientMsgId,
    Expression<String>? conversationId,
    Expression<String>? payloadJson,
    Expression<int>? retryCount,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (clientMsgId != null) 'client_msg_id': clientMsgId,
      if (conversationId != null) 'conversation_id': conversationId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (retryCount != null) 'retry_count': retryCount,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  LocalOutboxQueueCompanion copyWith({
    Value<int>? id,
    Value<String>? clientMsgId,
    Value<String>? conversationId,
    Value<String>? payloadJson,
    Value<int>? retryCount,
    Value<DateTime>? createdAt,
  }) {
    return LocalOutboxQueueCompanion(
      id: id ?? this.id,
      clientMsgId: clientMsgId ?? this.clientMsgId,
      conversationId: conversationId ?? this.conversationId,
      payloadJson: payloadJson ?? this.payloadJson,
      retryCount: retryCount ?? this.retryCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (clientMsgId.present) {
      map['client_msg_id'] = Variable<String>(clientMsgId.value);
    }
    if (conversationId.present) {
      map['conversation_id'] = Variable<String>(conversationId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalOutboxQueueCompanion(')
          ..write('id: $id, ')
          ..write('clientMsgId: $clientMsgId, ')
          ..write('conversationId: $conversationId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('retryCount: $retryCount, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $LocalDepartmentsTable localDepartments = $LocalDepartmentsTable(
    this,
  );
  late final $LocalUsersTable localUsers = $LocalUsersTable(this);
  late final $LocalConversationsTable localConversations =
      $LocalConversationsTable(this);
  late final $LocalMessagesTable localMessages = $LocalMessagesTable(this);
  late final $LocalOutboxQueueTable localOutboxQueue = $LocalOutboxQueueTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localDepartments,
    localUsers,
    localConversations,
    localMessages,
    localOutboxQueue,
  ];
}

typedef $$LocalDepartmentsTableCreateCompanionBuilder =
    LocalDepartmentsCompanion Function({
      required String id,
      Value<String?> parentId,
      required String code,
      required String name,
      Value<int> sortOrder,
      Value<String> unitType,
      Value<String> description,
      Value<bool> isActive,
      Value<int> rowid,
    });
typedef $$LocalDepartmentsTableUpdateCompanionBuilder =
    LocalDepartmentsCompanion Function({
      Value<String> id,
      Value<String?> parentId,
      Value<String> code,
      Value<String> name,
      Value<int> sortOrder,
      Value<String> unitType,
      Value<String> description,
      Value<bool> isActive,
      Value<int> rowid,
    });

class $$LocalDepartmentsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalDepartmentsTable> {
  $$LocalDepartmentsTableFilterComposer({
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

  ColumnFilters<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unitType => $composableBuilder(
    column: $table.unitType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalDepartmentsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalDepartmentsTable> {
  $$LocalDepartmentsTableOrderingComposer({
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

  ColumnOrderings<String> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unitType => $composableBuilder(
    column: $table.unitType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalDepartmentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalDepartmentsTable> {
  $$LocalDepartmentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<String> get unitType =>
      $composableBuilder(column: $table.unitType, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);
}

class $$LocalDepartmentsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalDepartmentsTable,
          LocalDepartment,
          $$LocalDepartmentsTableFilterComposer,
          $$LocalDepartmentsTableOrderingComposer,
          $$LocalDepartmentsTableAnnotationComposer,
          $$LocalDepartmentsTableCreateCompanionBuilder,
          $$LocalDepartmentsTableUpdateCompanionBuilder,
          (
            LocalDepartment,
            BaseReferences<
              _$AppDatabase,
              $LocalDepartmentsTable,
              LocalDepartment
            >,
          ),
          LocalDepartment,
          PrefetchHooks Function()
        > {
  $$LocalDepartmentsTableTableManager(
    _$AppDatabase db,
    $LocalDepartmentsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalDepartmentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalDepartmentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalDepartmentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String?> parentId = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<String> unitType = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalDepartmentsCompanion(
                id: id,
                parentId: parentId,
                code: code,
                name: name,
                sortOrder: sortOrder,
                unitType: unitType,
                description: description,
                isActive: isActive,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                Value<String?> parentId = const Value.absent(),
                required String code,
                required String name,
                Value<int> sortOrder = const Value.absent(),
                Value<String> unitType = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalDepartmentsCompanion.insert(
                id: id,
                parentId: parentId,
                code: code,
                name: name,
                sortOrder: sortOrder,
                unitType: unitType,
                description: description,
                isActive: isActive,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalDepartmentsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalDepartmentsTable,
      LocalDepartment,
      $$LocalDepartmentsTableFilterComposer,
      $$LocalDepartmentsTableOrderingComposer,
      $$LocalDepartmentsTableAnnotationComposer,
      $$LocalDepartmentsTableCreateCompanionBuilder,
      $$LocalDepartmentsTableUpdateCompanionBuilder,
      (
        LocalDepartment,
        BaseReferences<_$AppDatabase, $LocalDepartmentsTable, LocalDepartment>,
      ),
      LocalDepartment,
      PrefetchHooks Function()
    >;
typedef $$LocalUsersTableCreateCompanionBuilder =
    LocalUsersCompanion Function({
      required String id,
      required String employeeCode,
      required String fullName,
      required String fullNameNormalized,
      Value<String> title,
      required String departmentId,
      required String role,
      Value<String> presence,
      Value<String?> positionId,
      Value<String> positionName,
      Value<int> avatarVersion,
      Value<int> rowid,
    });
typedef $$LocalUsersTableUpdateCompanionBuilder =
    LocalUsersCompanion Function({
      Value<String> id,
      Value<String> employeeCode,
      Value<String> fullName,
      Value<String> fullNameNormalized,
      Value<String> title,
      Value<String> departmentId,
      Value<String> role,
      Value<String> presence,
      Value<String?> positionId,
      Value<String> positionName,
      Value<int> avatarVersion,
      Value<int> rowid,
    });

class $$LocalUsersTableFilterComposer
    extends Composer<_$AppDatabase, $LocalUsersTable> {
  $$LocalUsersTableFilterComposer({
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

  ColumnFilters<String> get employeeCode => $composableBuilder(
    column: $table.employeeCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fullName => $composableBuilder(
    column: $table.fullName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fullNameNormalized => $composableBuilder(
    column: $table.fullNameNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get departmentId => $composableBuilder(
    column: $table.departmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get presence => $composableBuilder(
    column: $table.presence,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get positionId => $composableBuilder(
    column: $table.positionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get positionName => $composableBuilder(
    column: $table.positionName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get avatarVersion => $composableBuilder(
    column: $table.avatarVersion,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalUsersTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalUsersTable> {
  $$LocalUsersTableOrderingComposer({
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

  ColumnOrderings<String> get employeeCode => $composableBuilder(
    column: $table.employeeCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fullName => $composableBuilder(
    column: $table.fullName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fullNameNormalized => $composableBuilder(
    column: $table.fullNameNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get departmentId => $composableBuilder(
    column: $table.departmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get role => $composableBuilder(
    column: $table.role,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get presence => $composableBuilder(
    column: $table.presence,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get positionId => $composableBuilder(
    column: $table.positionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get positionName => $composableBuilder(
    column: $table.positionName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get avatarVersion => $composableBuilder(
    column: $table.avatarVersion,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalUsersTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalUsersTable> {
  $$LocalUsersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get employeeCode => $composableBuilder(
    column: $table.employeeCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fullName =>
      $composableBuilder(column: $table.fullName, builder: (column) => column);

  GeneratedColumn<String> get fullNameNormalized => $composableBuilder(
    column: $table.fullNameNormalized,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get departmentId => $composableBuilder(
    column: $table.departmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<String> get presence =>
      $composableBuilder(column: $table.presence, builder: (column) => column);

  GeneratedColumn<String> get positionId => $composableBuilder(
    column: $table.positionId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get positionName => $composableBuilder(
    column: $table.positionName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get avatarVersion => $composableBuilder(
    column: $table.avatarVersion,
    builder: (column) => column,
  );
}

class $$LocalUsersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalUsersTable,
          LocalUser,
          $$LocalUsersTableFilterComposer,
          $$LocalUsersTableOrderingComposer,
          $$LocalUsersTableAnnotationComposer,
          $$LocalUsersTableCreateCompanionBuilder,
          $$LocalUsersTableUpdateCompanionBuilder,
          (
            LocalUser,
            BaseReferences<_$AppDatabase, $LocalUsersTable, LocalUser>,
          ),
          LocalUser,
          PrefetchHooks Function()
        > {
  $$LocalUsersTableTableManager(_$AppDatabase db, $LocalUsersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalUsersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalUsersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalUsersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> employeeCode = const Value.absent(),
                Value<String> fullName = const Value.absent(),
                Value<String> fullNameNormalized = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> departmentId = const Value.absent(),
                Value<String> role = const Value.absent(),
                Value<String> presence = const Value.absent(),
                Value<String?> positionId = const Value.absent(),
                Value<String> positionName = const Value.absent(),
                Value<int> avatarVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalUsersCompanion(
                id: id,
                employeeCode: employeeCode,
                fullName: fullName,
                fullNameNormalized: fullNameNormalized,
                title: title,
                departmentId: departmentId,
                role: role,
                presence: presence,
                positionId: positionId,
                positionName: positionName,
                avatarVersion: avatarVersion,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String employeeCode,
                required String fullName,
                required String fullNameNormalized,
                Value<String> title = const Value.absent(),
                required String departmentId,
                required String role,
                Value<String> presence = const Value.absent(),
                Value<String?> positionId = const Value.absent(),
                Value<String> positionName = const Value.absent(),
                Value<int> avatarVersion = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalUsersCompanion.insert(
                id: id,
                employeeCode: employeeCode,
                fullName: fullName,
                fullNameNormalized: fullNameNormalized,
                title: title,
                departmentId: departmentId,
                role: role,
                presence: presence,
                positionId: positionId,
                positionName: positionName,
                avatarVersion: avatarVersion,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalUsersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalUsersTable,
      LocalUser,
      $$LocalUsersTableFilterComposer,
      $$LocalUsersTableOrderingComposer,
      $$LocalUsersTableAnnotationComposer,
      $$LocalUsersTableCreateCompanionBuilder,
      $$LocalUsersTableUpdateCompanionBuilder,
      (LocalUser, BaseReferences<_$AppDatabase, $LocalUsersTable, LocalUser>),
      LocalUser,
      PrefetchHooks Function()
    >;
typedef $$LocalConversationsTableCreateCompanionBuilder =
    LocalConversationsCompanion Function({
      required String id,
      required String type,
      required String title,
      Value<String?> departmentId,
      Value<String?> peerUserId,
      Value<bool> isE2ee,
      Value<int> lastSeqId,
      Value<int> unreadCount,
      Value<bool> pinned,
      Value<bool> hasUrgentUnread,
      Value<String?> lastMessagePreview,
      Value<DateTime?> lastMessageAt,
      Value<int> rowid,
    });
typedef $$LocalConversationsTableUpdateCompanionBuilder =
    LocalConversationsCompanion Function({
      Value<String> id,
      Value<String> type,
      Value<String> title,
      Value<String?> departmentId,
      Value<String?> peerUserId,
      Value<bool> isE2ee,
      Value<int> lastSeqId,
      Value<int> unreadCount,
      Value<bool> pinned,
      Value<bool> hasUrgentUnread,
      Value<String?> lastMessagePreview,
      Value<DateTime?> lastMessageAt,
      Value<int> rowid,
    });

class $$LocalConversationsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalConversationsTable> {
  $$LocalConversationsTableFilterComposer({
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

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get departmentId => $composableBuilder(
    column: $table.departmentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get peerUserId => $composableBuilder(
    column: $table.peerUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isE2ee => $composableBuilder(
    column: $table.isE2ee,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSeqId => $composableBuilder(
    column: $table.lastSeqId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hasUrgentUnread => $composableBuilder(
    column: $table.hasUrgentUnread,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastMessagePreview => $composableBuilder(
    column: $table.lastMessagePreview,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastMessageAt => $composableBuilder(
    column: $table.lastMessageAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalConversationsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalConversationsTable> {
  $$LocalConversationsTableOrderingComposer({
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

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get departmentId => $composableBuilder(
    column: $table.departmentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get peerUserId => $composableBuilder(
    column: $table.peerUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isE2ee => $composableBuilder(
    column: $table.isE2ee,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSeqId => $composableBuilder(
    column: $table.lastSeqId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get pinned => $composableBuilder(
    column: $table.pinned,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hasUrgentUnread => $composableBuilder(
    column: $table.hasUrgentUnread,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastMessagePreview => $composableBuilder(
    column: $table.lastMessagePreview,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastMessageAt => $composableBuilder(
    column: $table.lastMessageAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalConversationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalConversationsTable> {
  $$LocalConversationsTableAnnotationComposer({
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

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get departmentId => $composableBuilder(
    column: $table.departmentId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get peerUserId => $composableBuilder(
    column: $table.peerUserId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isE2ee =>
      $composableBuilder(column: $table.isE2ee, builder: (column) => column);

  GeneratedColumn<int> get lastSeqId =>
      $composableBuilder(column: $table.lastSeqId, builder: (column) => column);

  GeneratedColumn<int> get unreadCount => $composableBuilder(
    column: $table.unreadCount,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get pinned =>
      $composableBuilder(column: $table.pinned, builder: (column) => column);

  GeneratedColumn<bool> get hasUrgentUnread => $composableBuilder(
    column: $table.hasUrgentUnread,
    builder: (column) => column,
  );

  GeneratedColumn<String> get lastMessagePreview => $composableBuilder(
    column: $table.lastMessagePreview,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get lastMessageAt => $composableBuilder(
    column: $table.lastMessageAt,
    builder: (column) => column,
  );
}

class $$LocalConversationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalConversationsTable,
          LocalConversation,
          $$LocalConversationsTableFilterComposer,
          $$LocalConversationsTableOrderingComposer,
          $$LocalConversationsTableAnnotationComposer,
          $$LocalConversationsTableCreateCompanionBuilder,
          $$LocalConversationsTableUpdateCompanionBuilder,
          (
            LocalConversation,
            BaseReferences<
              _$AppDatabase,
              $LocalConversationsTable,
              LocalConversation
            >,
          ),
          LocalConversation,
          PrefetchHooks Function()
        > {
  $$LocalConversationsTableTableManager(
    _$AppDatabase db,
    $LocalConversationsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalConversationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalConversationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalConversationsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> type = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> departmentId = const Value.absent(),
                Value<String?> peerUserId = const Value.absent(),
                Value<bool> isE2ee = const Value.absent(),
                Value<int> lastSeqId = const Value.absent(),
                Value<int> unreadCount = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<bool> hasUrgentUnread = const Value.absent(),
                Value<String?> lastMessagePreview = const Value.absent(),
                Value<DateTime?> lastMessageAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalConversationsCompanion(
                id: id,
                type: type,
                title: title,
                departmentId: departmentId,
                peerUserId: peerUserId,
                isE2ee: isE2ee,
                lastSeqId: lastSeqId,
                unreadCount: unreadCount,
                pinned: pinned,
                hasUrgentUnread: hasUrgentUnread,
                lastMessagePreview: lastMessagePreview,
                lastMessageAt: lastMessageAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String type,
                required String title,
                Value<String?> departmentId = const Value.absent(),
                Value<String?> peerUserId = const Value.absent(),
                Value<bool> isE2ee = const Value.absent(),
                Value<int> lastSeqId = const Value.absent(),
                Value<int> unreadCount = const Value.absent(),
                Value<bool> pinned = const Value.absent(),
                Value<bool> hasUrgentUnread = const Value.absent(),
                Value<String?> lastMessagePreview = const Value.absent(),
                Value<DateTime?> lastMessageAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalConversationsCompanion.insert(
                id: id,
                type: type,
                title: title,
                departmentId: departmentId,
                peerUserId: peerUserId,
                isE2ee: isE2ee,
                lastSeqId: lastSeqId,
                unreadCount: unreadCount,
                pinned: pinned,
                hasUrgentUnread: hasUrgentUnread,
                lastMessagePreview: lastMessagePreview,
                lastMessageAt: lastMessageAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalConversationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalConversationsTable,
      LocalConversation,
      $$LocalConversationsTableFilterComposer,
      $$LocalConversationsTableOrderingComposer,
      $$LocalConversationsTableAnnotationComposer,
      $$LocalConversationsTableCreateCompanionBuilder,
      $$LocalConversationsTableUpdateCompanionBuilder,
      (
        LocalConversation,
        BaseReferences<
          _$AppDatabase,
          $LocalConversationsTable,
          LocalConversation
        >,
      ),
      LocalConversation,
      PrefetchHooks Function()
    >;
typedef $$LocalMessagesTableCreateCompanionBuilder =
    LocalMessagesCompanion Function({
      required String id,
      required String conversationId,
      required String clientMsgId,
      required String senderId,
      required String senderName,
      Value<int> seqId,
      required String kind,
      required String bodyJson,
      required String searchText,
      required String searchNormalized,
      required String status,
      Value<String?> replyToId,
      Value<bool> isUrgent,
      required DateTime createdAt,
      Value<int> createdAtMs,
      Value<int> rowid,
    });
typedef $$LocalMessagesTableUpdateCompanionBuilder =
    LocalMessagesCompanion Function({
      Value<String> id,
      Value<String> conversationId,
      Value<String> clientMsgId,
      Value<String> senderId,
      Value<String> senderName,
      Value<int> seqId,
      Value<String> kind,
      Value<String> bodyJson,
      Value<String> searchText,
      Value<String> searchNormalized,
      Value<String> status,
      Value<String?> replyToId,
      Value<bool> isUrgent,
      Value<DateTime> createdAt,
      Value<int> createdAtMs,
      Value<int> rowid,
    });

class $$LocalMessagesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableFilterComposer({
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

  ColumnFilters<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientMsgId => $composableBuilder(
    column: $table.clientMsgId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get senderId => $composableBuilder(
    column: $table.senderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get senderName => $composableBuilder(
    column: $table.senderName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seqId => $composableBuilder(
    column: $table.seqId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get bodyJson => $composableBuilder(
    column: $table.bodyJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get searchText => $composableBuilder(
    column: $table.searchText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get searchNormalized => $composableBuilder(
    column: $table.searchNormalized,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get replyToId => $composableBuilder(
    column: $table.replyToId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isUrgent => $composableBuilder(
    column: $table.isUrgent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalMessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableOrderingComposer({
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

  ColumnOrderings<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientMsgId => $composableBuilder(
    column: $table.clientMsgId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get senderId => $composableBuilder(
    column: $table.senderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get senderName => $composableBuilder(
    column: $table.senderName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seqId => $composableBuilder(
    column: $table.seqId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get bodyJson => $composableBuilder(
    column: $table.bodyJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get searchText => $composableBuilder(
    column: $table.searchText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get searchNormalized => $composableBuilder(
    column: $table.searchNormalized,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get replyToId => $composableBuilder(
    column: $table.replyToId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isUrgent => $composableBuilder(
    column: $table.isUrgent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalMessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalMessagesTable> {
  $$LocalMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get clientMsgId => $composableBuilder(
    column: $table.clientMsgId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get senderId =>
      $composableBuilder(column: $table.senderId, builder: (column) => column);

  GeneratedColumn<String> get senderName => $composableBuilder(
    column: $table.senderName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get seqId =>
      $composableBuilder(column: $table.seqId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get bodyJson =>
      $composableBuilder(column: $table.bodyJson, builder: (column) => column);

  GeneratedColumn<String> get searchText => $composableBuilder(
    column: $table.searchText,
    builder: (column) => column,
  );

  GeneratedColumn<String> get searchNormalized => $composableBuilder(
    column: $table.searchNormalized,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get replyToId =>
      $composableBuilder(column: $table.replyToId, builder: (column) => column);

  GeneratedColumn<bool> get isUrgent =>
      $composableBuilder(column: $table.isUrgent, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$LocalMessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalMessagesTable,
          LocalMessage,
          $$LocalMessagesTableFilterComposer,
          $$LocalMessagesTableOrderingComposer,
          $$LocalMessagesTableAnnotationComposer,
          $$LocalMessagesTableCreateCompanionBuilder,
          $$LocalMessagesTableUpdateCompanionBuilder,
          (
            LocalMessage,
            BaseReferences<_$AppDatabase, $LocalMessagesTable, LocalMessage>,
          ),
          LocalMessage,
          PrefetchHooks Function()
        > {
  $$LocalMessagesTableTableManager(_$AppDatabase db, $LocalMessagesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> conversationId = const Value.absent(),
                Value<String> clientMsgId = const Value.absent(),
                Value<String> senderId = const Value.absent(),
                Value<String> senderName = const Value.absent(),
                Value<int> seqId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> bodyJson = const Value.absent(),
                Value<String> searchText = const Value.absent(),
                Value<String> searchNormalized = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String?> replyToId = const Value.absent(),
                Value<bool> isUrgent = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalMessagesCompanion(
                id: id,
                conversationId: conversationId,
                clientMsgId: clientMsgId,
                senderId: senderId,
                senderName: senderName,
                seqId: seqId,
                kind: kind,
                bodyJson: bodyJson,
                searchText: searchText,
                searchNormalized: searchNormalized,
                status: status,
                replyToId: replyToId,
                isUrgent: isUrgent,
                createdAt: createdAt,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String conversationId,
                required String clientMsgId,
                required String senderId,
                required String senderName,
                Value<int> seqId = const Value.absent(),
                required String kind,
                required String bodyJson,
                required String searchText,
                required String searchNormalized,
                required String status,
                Value<String?> replyToId = const Value.absent(),
                Value<bool> isUrgent = const Value.absent(),
                required DateTime createdAt,
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalMessagesCompanion.insert(
                id: id,
                conversationId: conversationId,
                clientMsgId: clientMsgId,
                senderId: senderId,
                senderName: senderName,
                seqId: seqId,
                kind: kind,
                bodyJson: bodyJson,
                searchText: searchText,
                searchNormalized: searchNormalized,
                status: status,
                replyToId: replyToId,
                isUrgent: isUrgent,
                createdAt: createdAt,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalMessagesTable,
      LocalMessage,
      $$LocalMessagesTableFilterComposer,
      $$LocalMessagesTableOrderingComposer,
      $$LocalMessagesTableAnnotationComposer,
      $$LocalMessagesTableCreateCompanionBuilder,
      $$LocalMessagesTableUpdateCompanionBuilder,
      (
        LocalMessage,
        BaseReferences<_$AppDatabase, $LocalMessagesTable, LocalMessage>,
      ),
      LocalMessage,
      PrefetchHooks Function()
    >;
typedef $$LocalOutboxQueueTableCreateCompanionBuilder =
    LocalOutboxQueueCompanion Function({
      Value<int> id,
      required String clientMsgId,
      required String conversationId,
      required String payloadJson,
      Value<int> retryCount,
      required DateTime createdAt,
    });
typedef $$LocalOutboxQueueTableUpdateCompanionBuilder =
    LocalOutboxQueueCompanion Function({
      Value<int> id,
      Value<String> clientMsgId,
      Value<String> conversationId,
      Value<String> payloadJson,
      Value<int> retryCount,
      Value<DateTime> createdAt,
    });

class $$LocalOutboxQueueTableFilterComposer
    extends Composer<_$AppDatabase, $LocalOutboxQueueTable> {
  $$LocalOutboxQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get clientMsgId => $composableBuilder(
    column: $table.clientMsgId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalOutboxQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalOutboxQueueTable> {
  $$LocalOutboxQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get clientMsgId => $composableBuilder(
    column: $table.clientMsgId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalOutboxQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalOutboxQueueTable> {
  $$LocalOutboxQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get clientMsgId => $composableBuilder(
    column: $table.clientMsgId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get conversationId => $composableBuilder(
    column: $table.conversationId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get retryCount => $composableBuilder(
    column: $table.retryCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$LocalOutboxQueueTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalOutboxQueueTable,
          LocalOutboxQueueData,
          $$LocalOutboxQueueTableFilterComposer,
          $$LocalOutboxQueueTableOrderingComposer,
          $$LocalOutboxQueueTableAnnotationComposer,
          $$LocalOutboxQueueTableCreateCompanionBuilder,
          $$LocalOutboxQueueTableUpdateCompanionBuilder,
          (
            LocalOutboxQueueData,
            BaseReferences<
              _$AppDatabase,
              $LocalOutboxQueueTable,
              LocalOutboxQueueData
            >,
          ),
          LocalOutboxQueueData,
          PrefetchHooks Function()
        > {
  $$LocalOutboxQueueTableTableManager(
    _$AppDatabase db,
    $LocalOutboxQueueTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalOutboxQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalOutboxQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalOutboxQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> clientMsgId = const Value.absent(),
                Value<String> conversationId = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<int> retryCount = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
              }) => LocalOutboxQueueCompanion(
                id: id,
                clientMsgId: clientMsgId,
                conversationId: conversationId,
                payloadJson: payloadJson,
                retryCount: retryCount,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String clientMsgId,
                required String conversationId,
                required String payloadJson,
                Value<int> retryCount = const Value.absent(),
                required DateTime createdAt,
              }) => LocalOutboxQueueCompanion.insert(
                id: id,
                clientMsgId: clientMsgId,
                conversationId: conversationId,
                payloadJson: payloadJson,
                retryCount: retryCount,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalOutboxQueueTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalOutboxQueueTable,
      LocalOutboxQueueData,
      $$LocalOutboxQueueTableFilterComposer,
      $$LocalOutboxQueueTableOrderingComposer,
      $$LocalOutboxQueueTableAnnotationComposer,
      $$LocalOutboxQueueTableCreateCompanionBuilder,
      $$LocalOutboxQueueTableUpdateCompanionBuilder,
      (
        LocalOutboxQueueData,
        BaseReferences<
          _$AppDatabase,
          $LocalOutboxQueueTable,
          LocalOutboxQueueData
        >,
      ),
      LocalOutboxQueueData,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$LocalDepartmentsTableTableManager get localDepartments =>
      $$LocalDepartmentsTableTableManager(_db, _db.localDepartments);
  $$LocalUsersTableTableManager get localUsers =>
      $$LocalUsersTableTableManager(_db, _db.localUsers);
  $$LocalConversationsTableTableManager get localConversations =>
      $$LocalConversationsTableTableManager(_db, _db.localConversations);
  $$LocalMessagesTableTableManager get localMessages =>
      $$LocalMessagesTableTableManager(_db, _db.localMessages);
  $$LocalOutboxQueueTableTableManager get localOutboxQueue =>
      $$LocalOutboxQueueTableTableManager(_db, _db.localOutboxQueue);
}
