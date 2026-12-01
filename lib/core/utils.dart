import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _dayFmt = DateFormat.yMMMd();

String fmtDate(DateTime? d) => d == null ? '' : _dayFmt.format(d.toLocal());
String fmtDay(DateTime d) => DateFormat('EEE, MMM d').format(d.toLocal());

DateTime? parseDate(dynamic v) => v is String ? DateTime.tryParse(v) : null;

/// Calls an Edge Function and returns its JSON body. Errors carry the function's own `{ "error": "..." }` text.
Future<Map<String, dynamic>> invokeFunction(String name, [Map<String, dynamic> body = const {}]) async {
  try {
    final res = await Supabase.instance.client.functions.invoke(name, body: body);
    final data = res.data;
    return data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};
  } on FunctionException catch (e) {
    String message = e.reasonPhrase ?? 'Request failed (${e.status}).';
    final details = e.details;
    if (details is Map && details['error'] is String) message = details['error'] as String;
    throw Exception(message);
  }
}
