// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $CarModelRowsTable extends CarModelRows
    with TableInfo<$CarModelRowsTable, CarModelRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CarModelRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _uniqueKeyMeta =
      const VerificationMeta('uniqueKey');
  @override
  late final GeneratedColumn<String> uniqueKey = GeneratedColumn<String>(
      'unique_key', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'));
  static const VerificationMeta _brandMeta = const VerificationMeta('brand');
  @override
  late final GeneratedColumn<String> brand = GeneratedColumn<String>(
      'brand', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [id, uniqueKey, brand, model];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'car_model_rows';
  @override
  VerificationContext validateIntegrity(Insertable<CarModelRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('unique_key')) {
      context.handle(_uniqueKeyMeta,
          uniqueKey.isAcceptableOrUnknown(data['unique_key']!, _uniqueKeyMeta));
    } else if (isInserting) {
      context.missing(_uniqueKeyMeta);
    }
    if (data.containsKey('brand')) {
      context.handle(
          _brandMeta, brand.isAcceptableOrUnknown(data['brand']!, _brandMeta));
    } else if (isInserting) {
      context.missing(_brandMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CarModelRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CarModelRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      uniqueKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}unique_key'])!,
      brand: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}brand'])!,
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model'])!,
    );
  }

  @override
  $CarModelRowsTable createAlias(String alias) {
    return $CarModelRowsTable(attachedDatabase, alias);
  }
}

class CarModelRow extends DataClass implements Insertable<CarModelRow> {
  final int id;

  /// `marque_modele` en minuscules : identifie un modèle de façon stable.
  final String uniqueKey;
  final String brand;
  final String model;
  const CarModelRow(
      {required this.id,
      required this.uniqueKey,
      required this.brand,
      required this.model});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['unique_key'] = Variable<String>(uniqueKey);
    map['brand'] = Variable<String>(brand);
    map['model'] = Variable<String>(model);
    return map;
  }

  CarModelRowsCompanion toCompanion(bool nullToAbsent) {
    return CarModelRowsCompanion(
      id: Value(id),
      uniqueKey: Value(uniqueKey),
      brand: Value(brand),
      model: Value(model),
    );
  }

  factory CarModelRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CarModelRow(
      id: serializer.fromJson<int>(json['id']),
      uniqueKey: serializer.fromJson<String>(json['uniqueKey']),
      brand: serializer.fromJson<String>(json['brand']),
      model: serializer.fromJson<String>(json['model']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'uniqueKey': serializer.toJson<String>(uniqueKey),
      'brand': serializer.toJson<String>(brand),
      'model': serializer.toJson<String>(model),
    };
  }

  CarModelRow copyWith(
          {int? id, String? uniqueKey, String? brand, String? model}) =>
      CarModelRow(
        id: id ?? this.id,
        uniqueKey: uniqueKey ?? this.uniqueKey,
        brand: brand ?? this.brand,
        model: model ?? this.model,
      );
  CarModelRow copyWithCompanion(CarModelRowsCompanion data) {
    return CarModelRow(
      id: data.id.present ? data.id.value : this.id,
      uniqueKey: data.uniqueKey.present ? data.uniqueKey.value : this.uniqueKey,
      brand: data.brand.present ? data.brand.value : this.brand,
      model: data.model.present ? data.model.value : this.model,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CarModelRow(')
          ..write('id: $id, ')
          ..write('uniqueKey: $uniqueKey, ')
          ..write('brand: $brand, ')
          ..write('model: $model')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, uniqueKey, brand, model);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CarModelRow &&
          other.id == this.id &&
          other.uniqueKey == this.uniqueKey &&
          other.brand == this.brand &&
          other.model == this.model);
}

class CarModelRowsCompanion extends UpdateCompanion<CarModelRow> {
  final Value<int> id;
  final Value<String> uniqueKey;
  final Value<String> brand;
  final Value<String> model;
  const CarModelRowsCompanion({
    this.id = const Value.absent(),
    this.uniqueKey = const Value.absent(),
    this.brand = const Value.absent(),
    this.model = const Value.absent(),
  });
  CarModelRowsCompanion.insert({
    this.id = const Value.absent(),
    required String uniqueKey,
    required String brand,
    required String model,
  })  : uniqueKey = Value(uniqueKey),
        brand = Value(brand),
        model = Value(model);
  static Insertable<CarModelRow> custom({
    Expression<int>? id,
    Expression<String>? uniqueKey,
    Expression<String>? brand,
    Expression<String>? model,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (uniqueKey != null) 'unique_key': uniqueKey,
      if (brand != null) 'brand': brand,
      if (model != null) 'model': model,
    });
  }

  CarModelRowsCompanion copyWith(
      {Value<int>? id,
      Value<String>? uniqueKey,
      Value<String>? brand,
      Value<String>? model}) {
    return CarModelRowsCompanion(
      id: id ?? this.id,
      uniqueKey: uniqueKey ?? this.uniqueKey,
      brand: brand ?? this.brand,
      model: model ?? this.model,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (uniqueKey.present) {
      map['unique_key'] = Variable<String>(uniqueKey.value);
    }
    if (brand.present) {
      map['brand'] = Variable<String>(brand.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CarModelRowsCompanion(')
          ..write('id: $id, ')
          ..write('uniqueKey: $uniqueKey, ')
          ..write('brand: $brand, ')
          ..write('model: $model')
          ..write(')'))
        .toString();
  }
}

class $CarCaptureRowsTable extends CarCaptureRows
    with TableInfo<$CarCaptureRowsTable, CarCaptureRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CarCaptureRowsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _carModelIdMeta =
      const VerificationMeta('carModelId');
  @override
  late final GeneratedColumn<int> carModelId = GeneratedColumn<int>(
      'car_model_id', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES car_model_rows (id) ON DELETE CASCADE'));
  static const VerificationMeta _imagePathMeta =
      const VerificationMeta('imagePath');
  @override
  late final GeneratedColumn<String> imagePath = GeneratedColumn<String>(
      'image_path', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _dateMeta = const VerificationMeta('date');
  @override
  late final GeneratedColumn<DateTime> date = GeneratedColumn<DateTime>(
      'date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _latitudeMeta =
      const VerificationMeta('latitude');
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
      'latitude', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _longitudeMeta =
      const VerificationMeta('longitude');
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
      'longitude', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _locationNameMeta =
      const VerificationMeta('locationName');
  @override
  late final GeneratedColumn<String> locationName = GeneratedColumn<String>(
      'location_name', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _confidenceMeta =
      const VerificationMeta('confidence');
  @override
  late final GeneratedColumn<double> confidence = GeneratedColumn<double>(
      'confidence', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _recognitionProviderMeta =
      const VerificationMeta('recognitionProvider');
  @override
  late final GeneratedColumn<String> recognitionProvider =
      GeneratedColumn<String>('recognition_provider', aliasedName, false,
          type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _manuallyVerifiedMeta =
      const VerificationMeta('manuallyVerified');
  @override
  late final GeneratedColumn<bool> manuallyVerified = GeneratedColumn<bool>(
      'manually_verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("manually_verified" IN (0, 1))'));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        carModelId,
        imagePath,
        date,
        latitude,
        longitude,
        locationName,
        confidence,
        recognitionProvider,
        manuallyVerified
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'car_capture_rows';
  @override
  VerificationContext validateIntegrity(Insertable<CarCaptureRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('car_model_id')) {
      context.handle(
          _carModelIdMeta,
          carModelId.isAcceptableOrUnknown(
              data['car_model_id']!, _carModelIdMeta));
    } else if (isInserting) {
      context.missing(_carModelIdMeta);
    }
    if (data.containsKey('image_path')) {
      context.handle(_imagePathMeta,
          imagePath.isAcceptableOrUnknown(data['image_path']!, _imagePathMeta));
    } else if (isInserting) {
      context.missing(_imagePathMeta);
    }
    if (data.containsKey('date')) {
      context.handle(
          _dateMeta, date.isAcceptableOrUnknown(data['date']!, _dateMeta));
    } else if (isInserting) {
      context.missing(_dateMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(_latitudeMeta,
          latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta));
    }
    if (data.containsKey('longitude')) {
      context.handle(_longitudeMeta,
          longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta));
    }
    if (data.containsKey('location_name')) {
      context.handle(
          _locationNameMeta,
          locationName.isAcceptableOrUnknown(
              data['location_name']!, _locationNameMeta));
    }
    if (data.containsKey('confidence')) {
      context.handle(
          _confidenceMeta,
          confidence.isAcceptableOrUnknown(
              data['confidence']!, _confidenceMeta));
    } else if (isInserting) {
      context.missing(_confidenceMeta);
    }
    if (data.containsKey('recognition_provider')) {
      context.handle(
          _recognitionProviderMeta,
          recognitionProvider.isAcceptableOrUnknown(
              data['recognition_provider']!, _recognitionProviderMeta));
    } else if (isInserting) {
      context.missing(_recognitionProviderMeta);
    }
    if (data.containsKey('manually_verified')) {
      context.handle(
          _manuallyVerifiedMeta,
          manuallyVerified.isAcceptableOrUnknown(
              data['manually_verified']!, _manuallyVerifiedMeta));
    } else if (isInserting) {
      context.missing(_manuallyVerifiedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CarCaptureRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CarCaptureRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      carModelId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}car_model_id'])!,
      imagePath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}image_path'])!,
      date: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}date'])!,
      latitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}latitude']),
      longitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}longitude']),
      locationName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}location_name']),
      confidence: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}confidence'])!,
      recognitionProvider: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}recognition_provider'])!,
      manuallyVerified: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}manually_verified'])!,
    );
  }

  @override
  $CarCaptureRowsTable createAlias(String alias) {
    return $CarCaptureRowsTable(attachedDatabase, alias);
  }
}

class CarCaptureRow extends DataClass implements Insertable<CarCaptureRow> {
  final int id;

  /// Suppression en cascade : une capture sans modèle n'a pas de sens.
  final int carModelId;
  final String imagePath;
  final DateTime date;
  final double? latitude;
  final double? longitude;
  final String? locationName;
  final double confidence;
  final String recognitionProvider;
  final bool manuallyVerified;
  const CarCaptureRow(
      {required this.id,
      required this.carModelId,
      required this.imagePath,
      required this.date,
      this.latitude,
      this.longitude,
      this.locationName,
      required this.confidence,
      required this.recognitionProvider,
      required this.manuallyVerified});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['car_model_id'] = Variable<int>(carModelId);
    map['image_path'] = Variable<String>(imagePath);
    map['date'] = Variable<DateTime>(date);
    if (!nullToAbsent || latitude != null) {
      map['latitude'] = Variable<double>(latitude);
    }
    if (!nullToAbsent || longitude != null) {
      map['longitude'] = Variable<double>(longitude);
    }
    if (!nullToAbsent || locationName != null) {
      map['location_name'] = Variable<String>(locationName);
    }
    map['confidence'] = Variable<double>(confidence);
    map['recognition_provider'] = Variable<String>(recognitionProvider);
    map['manually_verified'] = Variable<bool>(manuallyVerified);
    return map;
  }

  CarCaptureRowsCompanion toCompanion(bool nullToAbsent) {
    return CarCaptureRowsCompanion(
      id: Value(id),
      carModelId: Value(carModelId),
      imagePath: Value(imagePath),
      date: Value(date),
      latitude: latitude == null && nullToAbsent
          ? const Value.absent()
          : Value(latitude),
      longitude: longitude == null && nullToAbsent
          ? const Value.absent()
          : Value(longitude),
      locationName: locationName == null && nullToAbsent
          ? const Value.absent()
          : Value(locationName),
      confidence: Value(confidence),
      recognitionProvider: Value(recognitionProvider),
      manuallyVerified: Value(manuallyVerified),
    );
  }

  factory CarCaptureRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CarCaptureRow(
      id: serializer.fromJson<int>(json['id']),
      carModelId: serializer.fromJson<int>(json['carModelId']),
      imagePath: serializer.fromJson<String>(json['imagePath']),
      date: serializer.fromJson<DateTime>(json['date']),
      latitude: serializer.fromJson<double?>(json['latitude']),
      longitude: serializer.fromJson<double?>(json['longitude']),
      locationName: serializer.fromJson<String?>(json['locationName']),
      confidence: serializer.fromJson<double>(json['confidence']),
      recognitionProvider:
          serializer.fromJson<String>(json['recognitionProvider']),
      manuallyVerified: serializer.fromJson<bool>(json['manuallyVerified']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'carModelId': serializer.toJson<int>(carModelId),
      'imagePath': serializer.toJson<String>(imagePath),
      'date': serializer.toJson<DateTime>(date),
      'latitude': serializer.toJson<double?>(latitude),
      'longitude': serializer.toJson<double?>(longitude),
      'locationName': serializer.toJson<String?>(locationName),
      'confidence': serializer.toJson<double>(confidence),
      'recognitionProvider': serializer.toJson<String>(recognitionProvider),
      'manuallyVerified': serializer.toJson<bool>(manuallyVerified),
    };
  }

  CarCaptureRow copyWith(
          {int? id,
          int? carModelId,
          String? imagePath,
          DateTime? date,
          Value<double?> latitude = const Value.absent(),
          Value<double?> longitude = const Value.absent(),
          Value<String?> locationName = const Value.absent(),
          double? confidence,
          String? recognitionProvider,
          bool? manuallyVerified}) =>
      CarCaptureRow(
        id: id ?? this.id,
        carModelId: carModelId ?? this.carModelId,
        imagePath: imagePath ?? this.imagePath,
        date: date ?? this.date,
        latitude: latitude.present ? latitude.value : this.latitude,
        longitude: longitude.present ? longitude.value : this.longitude,
        locationName:
            locationName.present ? locationName.value : this.locationName,
        confidence: confidence ?? this.confidence,
        recognitionProvider: recognitionProvider ?? this.recognitionProvider,
        manuallyVerified: manuallyVerified ?? this.manuallyVerified,
      );
  CarCaptureRow copyWithCompanion(CarCaptureRowsCompanion data) {
    return CarCaptureRow(
      id: data.id.present ? data.id.value : this.id,
      carModelId:
          data.carModelId.present ? data.carModelId.value : this.carModelId,
      imagePath: data.imagePath.present ? data.imagePath.value : this.imagePath,
      date: data.date.present ? data.date.value : this.date,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      locationName: data.locationName.present
          ? data.locationName.value
          : this.locationName,
      confidence:
          data.confidence.present ? data.confidence.value : this.confidence,
      recognitionProvider: data.recognitionProvider.present
          ? data.recognitionProvider.value
          : this.recognitionProvider,
      manuallyVerified: data.manuallyVerified.present
          ? data.manuallyVerified.value
          : this.manuallyVerified,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CarCaptureRow(')
          ..write('id: $id, ')
          ..write('carModelId: $carModelId, ')
          ..write('imagePath: $imagePath, ')
          ..write('date: $date, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('locationName: $locationName, ')
          ..write('confidence: $confidence, ')
          ..write('recognitionProvider: $recognitionProvider, ')
          ..write('manuallyVerified: $manuallyVerified')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      carModelId,
      imagePath,
      date,
      latitude,
      longitude,
      locationName,
      confidence,
      recognitionProvider,
      manuallyVerified);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CarCaptureRow &&
          other.id == this.id &&
          other.carModelId == this.carModelId &&
          other.imagePath == this.imagePath &&
          other.date == this.date &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.locationName == this.locationName &&
          other.confidence == this.confidence &&
          other.recognitionProvider == this.recognitionProvider &&
          other.manuallyVerified == this.manuallyVerified);
}

class CarCaptureRowsCompanion extends UpdateCompanion<CarCaptureRow> {
  final Value<int> id;
  final Value<int> carModelId;
  final Value<String> imagePath;
  final Value<DateTime> date;
  final Value<double?> latitude;
  final Value<double?> longitude;
  final Value<String?> locationName;
  final Value<double> confidence;
  final Value<String> recognitionProvider;
  final Value<bool> manuallyVerified;
  const CarCaptureRowsCompanion({
    this.id = const Value.absent(),
    this.carModelId = const Value.absent(),
    this.imagePath = const Value.absent(),
    this.date = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.locationName = const Value.absent(),
    this.confidence = const Value.absent(),
    this.recognitionProvider = const Value.absent(),
    this.manuallyVerified = const Value.absent(),
  });
  CarCaptureRowsCompanion.insert({
    this.id = const Value.absent(),
    required int carModelId,
    required String imagePath,
    required DateTime date,
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.locationName = const Value.absent(),
    required double confidence,
    required String recognitionProvider,
    required bool manuallyVerified,
  })  : carModelId = Value(carModelId),
        imagePath = Value(imagePath),
        date = Value(date),
        confidence = Value(confidence),
        recognitionProvider = Value(recognitionProvider),
        manuallyVerified = Value(manuallyVerified);
  static Insertable<CarCaptureRow> custom({
    Expression<int>? id,
    Expression<int>? carModelId,
    Expression<String>? imagePath,
    Expression<DateTime>? date,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<String>? locationName,
    Expression<double>? confidence,
    Expression<String>? recognitionProvider,
    Expression<bool>? manuallyVerified,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (carModelId != null) 'car_model_id': carModelId,
      if (imagePath != null) 'image_path': imagePath,
      if (date != null) 'date': date,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (locationName != null) 'location_name': locationName,
      if (confidence != null) 'confidence': confidence,
      if (recognitionProvider != null)
        'recognition_provider': recognitionProvider,
      if (manuallyVerified != null) 'manually_verified': manuallyVerified,
    });
  }

  CarCaptureRowsCompanion copyWith(
      {Value<int>? id,
      Value<int>? carModelId,
      Value<String>? imagePath,
      Value<DateTime>? date,
      Value<double?>? latitude,
      Value<double?>? longitude,
      Value<String?>? locationName,
      Value<double>? confidence,
      Value<String>? recognitionProvider,
      Value<bool>? manuallyVerified}) {
    return CarCaptureRowsCompanion(
      id: id ?? this.id,
      carModelId: carModelId ?? this.carModelId,
      imagePath: imagePath ?? this.imagePath,
      date: date ?? this.date,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName,
      confidence: confidence ?? this.confidence,
      recognitionProvider: recognitionProvider ?? this.recognitionProvider,
      manuallyVerified: manuallyVerified ?? this.manuallyVerified,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (carModelId.present) {
      map['car_model_id'] = Variable<int>(carModelId.value);
    }
    if (imagePath.present) {
      map['image_path'] = Variable<String>(imagePath.value);
    }
    if (date.present) {
      map['date'] = Variable<DateTime>(date.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (locationName.present) {
      map['location_name'] = Variable<String>(locationName.value);
    }
    if (confidence.present) {
      map['confidence'] = Variable<double>(confidence.value);
    }
    if (recognitionProvider.present) {
      map['recognition_provider'] = Variable<String>(recognitionProvider.value);
    }
    if (manuallyVerified.present) {
      map['manually_verified'] = Variable<bool>(manuallyVerified.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CarCaptureRowsCompanion(')
          ..write('id: $id, ')
          ..write('carModelId: $carModelId, ')
          ..write('imagePath: $imagePath, ')
          ..write('date: $date, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('locationName: $locationName, ')
          ..write('confidence: $confidence, ')
          ..write('recognitionProvider: $recognitionProvider, ')
          ..write('manuallyVerified: $manuallyVerified')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CarModelRowsTable carModelRows = $CarModelRowsTable(this);
  late final $CarCaptureRowsTable carCaptureRows = $CarCaptureRowsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [carModelRows, carCaptureRows];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules(
        [
          WritePropagation(
            on: TableUpdateQuery.onTableName('car_model_rows',
                limitUpdateKind: UpdateKind.delete),
            result: [
              TableUpdate('car_capture_rows', kind: UpdateKind.delete),
            ],
          ),
        ],
      );
}

typedef $$CarModelRowsTableCreateCompanionBuilder = CarModelRowsCompanion
    Function({
  Value<int> id,
  required String uniqueKey,
  required String brand,
  required String model,
});
typedef $$CarModelRowsTableUpdateCompanionBuilder = CarModelRowsCompanion
    Function({
  Value<int> id,
  Value<String> uniqueKey,
  Value<String> brand,
  Value<String> model,
});

final class $$CarModelRowsTableReferences
    extends BaseReferences<_$AppDatabase, $CarModelRowsTable, CarModelRow> {
  $$CarModelRowsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CarCaptureRowsTable, List<CarCaptureRow>>
      _carCaptureRowsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.carCaptureRows,
              aliasName: 'car_model_rows__id__car_capture_rows__car_model_id');

  $$CarCaptureRowsTableProcessedTableManager get carCaptureRowsRefs {
    final manager = $$CarCaptureRowsTableTableManager($_db, $_db.carCaptureRows)
        .filter((f) => f.carModelId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_carCaptureRowsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$CarModelRowsTableFilterComposer
    extends Composer<_$AppDatabase, $CarModelRowsTable> {
  $$CarModelRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get uniqueKey => $composableBuilder(
      column: $table.uniqueKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get brand => $composableBuilder(
      column: $table.brand, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  Expression<bool> carCaptureRowsRefs(
      Expression<bool> Function($$CarCaptureRowsTableFilterComposer f) f) {
    final $$CarCaptureRowsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.carCaptureRows,
        getReferencedColumn: (t) => t.carModelId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CarCaptureRowsTableFilterComposer(
              $db: $db,
              $table: $db.carCaptureRows,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$CarModelRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $CarModelRowsTable> {
  $$CarModelRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get uniqueKey => $composableBuilder(
      column: $table.uniqueKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get brand => $composableBuilder(
      column: $table.brand, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));
}

class $$CarModelRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CarModelRowsTable> {
  $$CarModelRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get uniqueKey =>
      $composableBuilder(column: $table.uniqueKey, builder: (column) => column);

  GeneratedColumn<String> get brand =>
      $composableBuilder(column: $table.brand, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  Expression<T> carCaptureRowsRefs<T extends Object>(
      Expression<T> Function($$CarCaptureRowsTableAnnotationComposer a) f) {
    final $$CarCaptureRowsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.carCaptureRows,
        getReferencedColumn: (t) => t.carModelId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CarCaptureRowsTableAnnotationComposer(
              $db: $db,
              $table: $db.carCaptureRows,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$CarModelRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CarModelRowsTable,
    CarModelRow,
    $$CarModelRowsTableFilterComposer,
    $$CarModelRowsTableOrderingComposer,
    $$CarModelRowsTableAnnotationComposer,
    $$CarModelRowsTableCreateCompanionBuilder,
    $$CarModelRowsTableUpdateCompanionBuilder,
    (CarModelRow, $$CarModelRowsTableReferences),
    CarModelRow,
    PrefetchHooks Function({bool carCaptureRowsRefs})> {
  $$CarModelRowsTableTableManager(_$AppDatabase db, $CarModelRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CarModelRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CarModelRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CarModelRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> uniqueKey = const Value.absent(),
            Value<String> brand = const Value.absent(),
            Value<String> model = const Value.absent(),
          }) =>
              CarModelRowsCompanion(
            id: id,
            uniqueKey: uniqueKey,
            brand: brand,
            model: model,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String uniqueKey,
            required String brand,
            required String model,
          }) =>
              CarModelRowsCompanion.insert(
            id: id,
            uniqueKey: uniqueKey,
            brand: brand,
            model: model,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CarModelRowsTable, CarModelRow>(table),
                    $$CarModelRowsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({carCaptureRowsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (carCaptureRowsRefs) db.carCaptureRows
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (carCaptureRowsRefs)
                    await $_getPrefetchedData<CarModelRow, $CarModelRowsTable,
                            CarCaptureRow>(
                        currentTable: table,
                        referencedTable: $$CarModelRowsTableReferences
                            ._carCaptureRowsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$CarModelRowsTableReferences(db, table, p0)
                                .carCaptureRowsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.carModelId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$CarModelRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CarModelRowsTable,
    CarModelRow,
    $$CarModelRowsTableFilterComposer,
    $$CarModelRowsTableOrderingComposer,
    $$CarModelRowsTableAnnotationComposer,
    $$CarModelRowsTableCreateCompanionBuilder,
    $$CarModelRowsTableUpdateCompanionBuilder,
    (CarModelRow, $$CarModelRowsTableReferences),
    CarModelRow,
    PrefetchHooks Function({bool carCaptureRowsRefs})>;
typedef $$CarCaptureRowsTableCreateCompanionBuilder = CarCaptureRowsCompanion
    Function({
  Value<int> id,
  required int carModelId,
  required String imagePath,
  required DateTime date,
  Value<double?> latitude,
  Value<double?> longitude,
  Value<String?> locationName,
  required double confidence,
  required String recognitionProvider,
  required bool manuallyVerified,
});
typedef $$CarCaptureRowsTableUpdateCompanionBuilder = CarCaptureRowsCompanion
    Function({
  Value<int> id,
  Value<int> carModelId,
  Value<String> imagePath,
  Value<DateTime> date,
  Value<double?> latitude,
  Value<double?> longitude,
  Value<String?> locationName,
  Value<double> confidence,
  Value<String> recognitionProvider,
  Value<bool> manuallyVerified,
});

final class $$CarCaptureRowsTableReferences
    extends BaseReferences<_$AppDatabase, $CarCaptureRowsTable, CarCaptureRow> {
  $$CarCaptureRowsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $CarModelRowsTable _carModelIdTable(_$AppDatabase db) =>
      db.carModelRows
          .createAlias('car_capture_rows__car_model_id__car_model_rows__id');

  $$CarModelRowsTableProcessedTableManager get carModelId {
    final $_column = $_itemColumn<int>('car_model_id')!;

    final manager = $$CarModelRowsTableTableManager($_db, $_db.carModelRows)
        .filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_carModelIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$CarCaptureRowsTableFilterComposer
    extends Composer<_$AppDatabase, $CarCaptureRowsTable> {
  $$CarCaptureRowsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get imagePath => $composableBuilder(
      column: $table.imagePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get locationName => $composableBuilder(
      column: $table.locationName, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recognitionProvider => $composableBuilder(
      column: $table.recognitionProvider,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get manuallyVerified => $composableBuilder(
      column: $table.manuallyVerified,
      builder: (column) => ColumnFilters(column));

  $$CarModelRowsTableFilterComposer get carModelId {
    final $$CarModelRowsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.carModelId,
        referencedTable: $db.carModelRows,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CarModelRowsTableFilterComposer(
              $db: $db,
              $table: $db.carModelRows,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CarCaptureRowsTableOrderingComposer
    extends Composer<_$AppDatabase, $CarCaptureRowsTable> {
  $$CarCaptureRowsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get imagePath => $composableBuilder(
      column: $table.imagePath, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get date => $composableBuilder(
      column: $table.date, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get locationName => $composableBuilder(
      column: $table.locationName,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recognitionProvider => $composableBuilder(
      column: $table.recognitionProvider,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get manuallyVerified => $composableBuilder(
      column: $table.manuallyVerified,
      builder: (column) => ColumnOrderings(column));

  $$CarModelRowsTableOrderingComposer get carModelId {
    final $$CarModelRowsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.carModelId,
        referencedTable: $db.carModelRows,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CarModelRowsTableOrderingComposer(
              $db: $db,
              $table: $db.carModelRows,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CarCaptureRowsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CarCaptureRowsTable> {
  $$CarCaptureRowsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get imagePath =>
      $composableBuilder(column: $table.imagePath, builder: (column) => column);

  GeneratedColumn<DateTime> get date =>
      $composableBuilder(column: $table.date, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<String> get locationName => $composableBuilder(
      column: $table.locationName, builder: (column) => column);

  GeneratedColumn<double> get confidence => $composableBuilder(
      column: $table.confidence, builder: (column) => column);

  GeneratedColumn<String> get recognitionProvider => $composableBuilder(
      column: $table.recognitionProvider, builder: (column) => column);

  GeneratedColumn<bool> get manuallyVerified => $composableBuilder(
      column: $table.manuallyVerified, builder: (column) => column);

  $$CarModelRowsTableAnnotationComposer get carModelId {
    final $$CarModelRowsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.carModelId,
        referencedTable: $db.carModelRows,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$CarModelRowsTableAnnotationComposer(
              $db: $db,
              $table: $db.carModelRows,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$CarCaptureRowsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CarCaptureRowsTable,
    CarCaptureRow,
    $$CarCaptureRowsTableFilterComposer,
    $$CarCaptureRowsTableOrderingComposer,
    $$CarCaptureRowsTableAnnotationComposer,
    $$CarCaptureRowsTableCreateCompanionBuilder,
    $$CarCaptureRowsTableUpdateCompanionBuilder,
    (CarCaptureRow, $$CarCaptureRowsTableReferences),
    CarCaptureRow,
    PrefetchHooks Function({bool carModelId})> {
  $$CarCaptureRowsTableTableManager(
      _$AppDatabase db, $CarCaptureRowsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CarCaptureRowsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CarCaptureRowsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CarCaptureRowsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<int> carModelId = const Value.absent(),
            Value<String> imagePath = const Value.absent(),
            Value<DateTime> date = const Value.absent(),
            Value<double?> latitude = const Value.absent(),
            Value<double?> longitude = const Value.absent(),
            Value<String?> locationName = const Value.absent(),
            Value<double> confidence = const Value.absent(),
            Value<String> recognitionProvider = const Value.absent(),
            Value<bool> manuallyVerified = const Value.absent(),
          }) =>
              CarCaptureRowsCompanion(
            id: id,
            carModelId: carModelId,
            imagePath: imagePath,
            date: date,
            latitude: latitude,
            longitude: longitude,
            locationName: locationName,
            confidence: confidence,
            recognitionProvider: recognitionProvider,
            manuallyVerified: manuallyVerified,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required int carModelId,
            required String imagePath,
            required DateTime date,
            Value<double?> latitude = const Value.absent(),
            Value<double?> longitude = const Value.absent(),
            Value<String?> locationName = const Value.absent(),
            required double confidence,
            required String recognitionProvider,
            required bool manuallyVerified,
          }) =>
              CarCaptureRowsCompanion.insert(
            id: id,
            carModelId: carModelId,
            imagePath: imagePath,
            date: date,
            latitude: latitude,
            longitude: longitude,
            locationName: locationName,
            confidence: confidence,
            recognitionProvider: recognitionProvider,
            manuallyVerified: manuallyVerified,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$CarCaptureRowsTable, CarCaptureRow>(table),
                    $$CarCaptureRowsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({carModelId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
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
                      dynamic>>(state) {
                if (carModelId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.carModelId,
                    referencedTable:
                        $$CarCaptureRowsTableReferences._carModelIdTable(db),
                    referencedColumn:
                        $$CarCaptureRowsTableReferences._carModelIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$CarCaptureRowsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CarCaptureRowsTable,
    CarCaptureRow,
    $$CarCaptureRowsTableFilterComposer,
    $$CarCaptureRowsTableOrderingComposer,
    $$CarCaptureRowsTableAnnotationComposer,
    $$CarCaptureRowsTableCreateCompanionBuilder,
    $$CarCaptureRowsTableUpdateCompanionBuilder,
    (CarCaptureRow, $$CarCaptureRowsTableReferences),
    CarCaptureRow,
    PrefetchHooks Function({bool carModelId})>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CarModelRowsTableTableManager get carModelRows =>
      $$CarModelRowsTableTableManager(_db, _db.carModelRows);
  $$CarCaptureRowsTableTableManager get carCaptureRows =>
      $$CarCaptureRowsTableTableManager(_db, _db.carCaptureRows);
}
