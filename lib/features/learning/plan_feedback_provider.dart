import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

abstract interface class PlanFeedbackProvider {
  Future<List<String>> check(Map<String, Object> input);
}

List<String> parseFeedback(Object? json) {
  if (json case {'prompts': final List<Object?> prompts}
      when prompts.isNotEmpty &&
          prompts.length <= 4 &&
          prompts.every(
            (value) =>
                value is String &&
                value.trim().isNotEmpty &&
                value.length <= 600 &&
                !value.contains('```'),
          )) {
    return prompts.cast<String>();
  }
  throw const FormatException('Invalid feedback');
}

class ProxyPlanFeedback implements PlanFeedbackProvider {
  const ProxyPlanFeedback(this.endpoint, {this.client});
  final Uri endpoint;
  final http.Client? client;

  @override
  Future<List<String>> check(Map<String, Object> input) async {
    final transport = client ?? http.Client();
    try {
      final response = await transport
          .post(
            endpoint,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(input),
          )
          .timeout(const Duration(seconds: 22));
      if (response.statusCode != 200 || response.bodyBytes.length > 12000) {
        throw const FormatException('Feedback unavailable');
      }
      return parseFeedback(jsonDecode(utf8.decode(response.bodyBytes)));
    } finally {
      if (client == null) transport.close();
    }
  }
}
