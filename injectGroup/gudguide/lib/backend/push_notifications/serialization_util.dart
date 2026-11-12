import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:from_css_color/from_css_color.dart';

import '/backend/backend.dart';
import '/backend/schema/structs/index.dart';

import '../../flutter_flow/lat_lng.dart';
import '../../flutter_flow/place.dart';
import '../../flutter_flow/uploaded_file.dart';

/// SERIALIZATION HELPERS

String dateTimeRangeToString(DateTimeRange dateTimeRange) {
  final startStr = dateTimeRange.start.millisecondsSinceEpoch.toString();
  final endStr = dateTimeRange.end.millisecondsSinceEpoch.toString();
  return '$startStr|$endStr';
}

String placeToString(FFPlace place) => jsonEncode({
      'latLng': place.latLng.serialize(),
      'name': place.name,
      'address': place.address,
      'city': place.city,
      'state': place.state,
      'country': place.country,
      'zipCode': place.zipCode,
    });

String uploadedFileToString(FFUploadedFile uploadedFile) =>
    uploadedFile.serialize();

/// Converts the input value into a value that can be JSON encoded.
dynamic serializeParameter(dynamic value) {
  switch (value.runtimeType) {
    case DateTime:
      return (value as DateTime).millisecondsSinceEpoch;
    case DateTimeRange:
      return dateTimeRangeToString(value as DateTimeRange);
    case LatLng:
      return (value as LatLng).serialize();
    case Color:
      return (value as Color).toCssString();
    case FFPlace:
      return placeToString(value as FFPlace);
    case FFUploadedFile:
      return uploadedFileToString(value as FFUploadedFile);
  }

  if (value is DocumentReference) {
    return value.path;
  }

  if (value is FirestoreRecord) {
    return (value as dynamic).reference.path;
  }

  return value;
}

String serializeParameterData(Map<String, dynamic> parameterData) => jsonEncode(
      parameterData.map(
        (key, value) => MapEntry(
          key,
          serializeParameter(value),
        ),
      )..removeWhere((k, v) => v == null),
    );

/// END SERIALIZATION HELPERS

/// DESERIALIZATION HELPERS

DateTimeRange? dateTimeRangeFromString(String dateTimeRangeStr) {
  final pieces = dateTimeRangeStr.split('|');
  if (pieces.length != 2) {
    return null;
  }
  final startMillis = int.tryParse(pieces.first);
  final endMillis = int.tryParse(pieces.last);
  if (startMillis == null || endMillis == null) {
    return null;
  }
  return DateTimeRange(
    start: DateTime.fromMillisecondsSinceEpoch(startMillis),
    end: DateTime.fromMillisecondsSinceEpoch(endMillis),
  );
}

LatLng? latLngFromString(String? latLngStr) {
  final pieces = latLngStr?.split(',');
  if (pieces == null || pieces.length != 2) {
    return null;
  }
  final latitude = double.tryParse(pieces.first.trim());
  final longitude = double.tryParse(pieces.last.trim());
  if (latitude == null || longitude == null) {
    return null;
  }
  return LatLng(
    latitude,
    longitude,
  );
}

FFPlace placeFromString(String placeStr) {
  final serializedData = jsonDecode(placeStr) as Map<String, dynamic>;
  final latLngValue = serializedData['latLng'];
  final data = {
    'latLng': latLngValue is String
        ? latLngFromString(latLngValue)
        : const LatLng(0.0, 0.0),
    'name': serializedData['name'] ?? '',
    'address': serializedData['address'] ?? '',
    'city': serializedData['city'] ?? '',
    'state': serializedData['state'] ?? '',
    'country': serializedData['country'] ?? '',
    'zipCode': serializedData['zipCode'] ?? '',
  };
  return FFPlace(
    latLng: data['latLng'] as LatLng,
    name: data['name'] as String,
    address: data['address'] as String,
    city: data['city'] as String,
    state: data['state'] as String,
    country: data['country'] as String,
    zipCode: data['zipCode'] as String,
  );
}

FFUploadedFile uploadedFileFromString(String uploadedFileStr) =>
    FFUploadedFile.deserialize(uploadedFileStr);

T? getParameter<T>(Map<String, dynamic> data, String paramName) {
  try {
    if (!data.containsKey(paramName)) {
      return null;
    }
    final param = data[paramName];
    switch (T) {
      case String:
        return param?.toString() as T?;
      case double:
        if (param is num) {
          return param.toDouble() as T;
        }
        if (param is String) {
          return double.tryParse(param) as T?;
        }
        return null;
      case DateTime:
        if (param is num) {
          return DateTime.fromMillisecondsSinceEpoch(param.toInt()) as T;
        }
        if (param is String) {
          final millis = int.tryParse(param);
          return (millis != null
              ? DateTime.fromMillisecondsSinceEpoch(millis)
              : null) as T?;
        }
        return null;
      case DateTimeRange:
        return (param is String ? dateTimeRangeFromString(param) : null) as T?;
      case LatLng:
        return (param is String ? latLngFromString(param) : null) as T?;
      case Color:
        return (param is String ? fromCssColor(param) : null) as T?;
      case FFPlace:
        return (param is String ? placeFromString(param) : null) as T?;
      case FFUploadedFile:
        return (param is String ? uploadedFileFromString(param) : null) as T?;
    }
    if (param is String) {
      return FirebaseFirestore.instance.doc(param) as T;
    }
    return param;
  } catch (e) {
    debugPrint('Error parsing parameter "$paramName": $e');
    return null;
  }
}

Future<T?> getDocumentParameter<T>(
  Map<String, dynamic> data,
  String paramName,
  RecordBuilder<T> recordBuilder,
) {
  if (!data.containsKey(paramName)) {
    return Future.value(null);
  }
  final docPath = data[paramName];
  if (docPath is! String || docPath.isEmpty) {
    return Future.value(null);
  }
  return FirebaseFirestore.instance
      .doc(docPath)
      .get()
      .then((s) => recordBuilder(s));
}

/// END DESERIALIZATION HELPERS
