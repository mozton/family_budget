import 'package:cloud_firestore/cloud_firestore.dart';

/// Normaliza los valores de fecha que llegan desde Firestore.
///
/// Los documentos escriben ISO-8601 en UTC, pero versiones anteriores o
/// escrituras hechas desde la consola pueden traer `Timestamp`, `DateTime` o
/// incluso segundos desde epoch. Se aceptan todos para no romper la lectura.
DateTime? parseRemoteDate(Object? value) {
  if (value == null) {
    return null;
  }
  if (value is Timestamp) {
    return value.toDate().toUtc();
  }
  if (value is DateTime) {
    return value.toUtc();
  }
  if (value is String) {
    return DateTime.tryParse(value)?.toUtc();
  }
  if (value is int) {
    return DateTime.fromMillisecondsSinceEpoch(value, isUtc: true);
  }
  return null;
}

/// Serializa una fecha para Firestore en ISO-8601 UTC.
///
/// Se mantiene el formato de los documentos existentes para que los
/// dispositivos que todavía no se actualizaron puedan leerlos.
String? serializeRemoteDate(DateTime? value) =>
    value?.toUtc().toIso8601String();
