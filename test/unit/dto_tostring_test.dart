// Privacy regression: a DTO's `toString()` must never expose the pasted
// message, an OTP, an evidence quote, or a hostname lifted from the message.
//
// WHY THIS TEST EXISTS
// --------------------
// Freezed generates a `toString` that interpolates every field. Nothing in the
// app interpolates a DTO today, but `toString` is what a future log line,
// exception message, crash reporter or `print` debugging session reaches for —
// and the leak would be silent (NFR-07, Constitution VI). Every DTO in
// analysis_dtos.dart therefore carries `@Freezed(toStringOverride: false)`, so
// no `toString` is generated and the types fall back to `Object.toString()`.
//
// THIS TEST SURVIVES REGENERATION. Remove the annotation and `build_runner`
// puts the field-interpolating `toString` straight back, and these assertions
// fail. That is the point: the protection is asserted behaviourally, not by
// inspecting generated source.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:phishguard/data/analysis/analysis_dtos.dart';

void main() {
  // Content that must never reach a `toString`.
  const pastedMessage = 'דחוף! קוד האימות שלך הוא 998877. אמת כאן מיד.';
  const otp = '998877';
  const evidence = 'כרטיס 4580123412341234 בתוקף';
  const card = '4580123412341234';
  const host = 'isr-post-delivery.co';
  const serverMessage = 'echoed back: $pastedMessage';
  const requestId = '9f4a1e02-3c14-4b9b-8a7a-9d7c0b2d3e1f';
  const reasonText = 'ההודעה מבקשת פרטי תשלום בדחיפות';

  AnalyzeRequest request() => const AnalyzeRequest(
        requestId: requestId,
        text: pastedMessage,
        clientVersion: '1.0.0+1',
      );

  RiskReasonDto reason() => const RiskReasonDto(
        category: 'payment_request',
        text: reasonText,
        evidenceSnippet: evidence,
      );

  UrlFindingDto finding() => const UrlFindingDto(
        host: host,
        flags: <String>['look_alike_domain'],
      );

  AnalyzeResponse response() => AnalyzeResponse(
        requestId: requestId,
        riskLevel: 'high',
        reasons: <RiskReasonDto>[reason()],
        recommendedActions: const <String>[pastedMessage],
        limitations: const <String>[pastedMessage],
        urlFindings: <UrlFindingDto>[finding()],
        modelVersion: 'claude-haiku-5-5',
        policyVersion: '1.0.0',
        analyzedAt: DateTime.utc(2026, 11, 20, 10, 30),
      );

  ErrorBodyDto errorBody() => const ErrorBodyDto(
        code: 'BAD_REQUEST',
        message: serverMessage,
        requestId: requestId,
      );

  /// Every value that must never be printed.
  const secrets = <String>[
    pastedMessage,
    otp,
    evidence,
    card,
    host,
    serverMessage,
    reasonText,
  ];

  /// Asserts [rendered] leaks none of [secrets].
  void expectNoLeak(String rendered, String context) {
    for (final secret in secrets) {
      expect(
        rendered.contains(secret),
        isFalse,
        reason: '$context leaked "$secret" via: $rendered',
      );
    }
  }

  group('toString leaks nothing', () {
    final cases = <String, String>{
      'AnalyzeRequest': request().toString(),
      'RiskReasonDto': reason().toString(),
      'UrlFindingDto': finding().toString(),
      'AnalyzeResponse': response().toString(),
      'ErrorBodyDto': errorBody().toString(),
      'ErrorEnvelopeDto': ErrorEnvelopeDto(error: errorBody()).toString(),
    };

    for (final entry in cases.entries) {
      test('${entry.key}.toString()', () {
        expectNoLeak(entry.value, entry.key);
      });
    }

    test('and nothing leaks through string interpolation either', () {
      // The realistic shape of an accidental leak: log('$request').
      expectNoLeak('${request()}', 'interpolated AnalyzeRequest');
      expectNoLeak('${response()}', 'interpolated AnalyzeResponse');
      expectNoLeak('${errorBody()}', 'interpolated ErrorBodyDto');
    });

    test('nor through a collection of DTOs', () {
      // Lists interpolate each element's toString.
      expectNoLeak('${response().reasons}', 'reasons list');
      expectNoLeak('${response().urlFindings}', 'urlFindings list');
      expectNoLeak(
        '${<String, Object>{'req': request(), 'res': response()}}',
        'map of DTOs',
      );
    });
  });

  group('no field value is printed at all', () {
    // Stronger than redaction: because nothing is interpolated, a sensitive
    // field added later cannot reintroduce the leak. These assertions are what
    // fail if someone drops `toStringOverride: false`.
    test('AnalyzeRequest prints only its runtime type', () {
      final rendered = request().toString();
      expect(rendered, contains('AnalyzeRequest'));
      expect(rendered, isNot(contains('requestId')));
      expect(rendered, isNot(contains('clientVersion')));
      expect(rendered, isNot(contains(requestId)));
    });

    test('RiskReasonDto does not print even its category', () {
      final rendered = reason().toString();
      expect(rendered, contains('RiskReasonDto'));
      expect(rendered, isNot(contains('payment_request')));
    });

    test('AnalyzeResponse does not print the risk level', () {
      final rendered = response().toString();
      expect(rendered, contains('AnalyzeResponse'));
      expect(rendered, isNot(contains('high')));
      expect(rendered, isNot(contains('claude-haiku-5-5')));
    });

    test('UrlFindingDto does not print its flags', () {
      expect(finding().toString(), isNot(contains('look_alike_domain')));
    });
  });

  // Suppressing `toString` must not have disturbed anything else Freezed
  // generates. `toStringOverride` is documented to affect only `toString`;
  // these assertions hold us to that.
  group('the rest of the contract is unchanged', () {
    test('JSON round-trips losslessly, with the real text', () {
      final json = request().toJson();
      expect(json['text'], pastedMessage, reason: 'the wire still carries it');
      expect(AnalyzeRequest.fromJson(json), request());
    });

    test('a full response round-trips including nested DTOs', () {
      // Through real JSON, not `fromJson(toJson())`: json_serializable's
      // `explicitToJson` is off (its default), so `toJson()` leaves nested
      // DTOs as objects and relies on the encoder to call their `toJson`.
      // That is the path the app uses — it only ever DECODES a response —
      // and it is unaffected by the toString change.
      final decoded = AnalyzeResponse.fromJson(
        jsonDecode(jsonEncode(response())) as Map<String, dynamic>,
      );
      expect(decoded, response());
      expect(decoded.reasons.single.evidenceSnippet, evidence);
      expect(decoded.urlFindings.single.host, host);
      expect(decoded.riskLevel, 'high');
    });

    test('the error envelope still decodes', () {
      final envelope = ErrorEnvelopeDto(error: errorBody());
      final decoded = ErrorEnvelopeDto.fromJson(
        jsonDecode(jsonEncode(envelope)) as Map<String, dynamic>,
      );
      expect(decoded, envelope);
      expect(decoded.error.code, 'BAD_REQUEST');
    });

    test('equality and hashCode still compare by value', () {
      expect(request(), request());
      expect(request().hashCode, request().hashCode);
      expect(reason(), reason());
      expect(finding(), finding());
      expect(request(), isNot(request().copyWith(text: 'something else')));
    });

    test('copyWith still works and the copy is still opaque', () {
      final copy = request().copyWith(text: 'טקסט אחר לגמרי');
      expect(copy.requestId, requestId);
      expect(copy.text, 'טקסט אחר לגמרי');
      expect(copy.toString(), isNot(contains('טקסט אחר לגמרי')));
    });

    test('the wire format is unchanged for every DTO', () {
      expect(request().toJson().keys.toSet(), <String>{
        'requestId',
        'text',
        'clientVersion',
        'localeHint',
      });
      expect(finding().toJson(), <String, dynamic>{
        'host': host,
        'flags': <String>['look_alike_domain'],
        'limits': <String>[],
      });
      expect(reason().toJson(), <String, dynamic>{
        'category': 'payment_request',
        'text': reasonText,
        'evidenceSnippet': evidence,
      });
    });

    test('the fields themselves are still readable in code', () {
      // Redaction is about accidental printing, not about hiding data from
      // the code that legitimately needs it (the request body, the report UI).
      expect(request().text, pastedMessage);
      expect(reason().evidenceSnippet, evidence);
      expect(finding().host, host);
    });
  });
}
