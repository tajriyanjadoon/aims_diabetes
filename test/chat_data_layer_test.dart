import 'package:flutter_test/flutter_test.dart';

import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/services/mock_chat_service.dart';

void main() {
  group('ChatMessage model', () {
    test('serializes and deserializes with sources, externalRefs, and copyWith', () {
      final now = DateTime.now();
      final original = ChatMessage(
        id: 'm1',
        role: ChatRole.assistant,
        text: 'Sample reply',
        timestamp: now,
        sources: const [
          ChatSource(
            title: 'Standards of Care in Diabetes — 2026',
            subtitle: 'ADA · Diabetes Care · p.14',
            matchPercent: 89,
          ),
        ],
        externalRefs: const ChatExternalRefs(
          drugName: 'Metformin',
          drugClass: 'Biguanide',
          trialTitle: 'Metformin & Time-Restricted Eating',
          trialStatus: 'Recruiting',
          trialId: 'NCT04829104',
        ),
      );

      final roundTrip = ChatMessage.fromJson(original.toJson());
      expect(roundTrip.id, original.id);
      expect(roundTrip.role, ChatRole.assistant);
      expect(roundTrip.text, original.text);
      expect(roundTrip.timestamp.toIso8601String(), now.toIso8601String());
      expect(roundTrip.hasSources, isTrue);
      expect(roundTrip.sources!.first.matchPercent, 89);
      expect(roundTrip.externalRefs?.drugName, 'Metformin');
      expect(roundTrip.externalRefs?.trialStatus, 'Recruiting');

      final copied = original.copyWith(text: 'Updated reply');
      expect(copied.text, 'Updated reply');
      expect(copied.id, original.id);
    });
  });

  group('MockChatService', () {
    test('initialMessages personalizes greeting and uses injectable now-relative clock', () {
      final anchor = DateTime.now().subtract(const Duration(minutes: 2));
      final service = MockChatService(
        simulatedDelay: Duration.zero,
        clock: () => anchor,
      );

      final initial = service.initialMessages(userName: 'Sara Ahmed');
      expect(initial, hasLength(1));
      expect(initial.first.role, ChatRole.assistant);
      expect(initial.first.text, contains('Hi Sara'));
      expect(initial.first.timestamp, anchor);
      expect(initial.first.sources, isNull);
      expect(initial.first.externalRefs, isNull);
    });

    test('medication/metformin keyword attaches both canned sources and externalRefs', () async {
      final now = DateTime.now();
      final service = MockChatService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );

      final reply = await service.sendMessage(
        'Is it safe to take metformin while doing intermittent fasting?',
      );

      expect(reply.role, ChatRole.assistant);
      expect(reply.text, MockChatService.cannedTopics['medication']!.text);
      expect(reply.timestamp, now);
      expect(reply.sources, isNotNull);
      expect(reply.sources!.length, greaterThanOrEqualTo(2));
      expect(reply.externalRefs, isNotNull);
      expect(reply.externalRefs!.drugName, 'Metformin');
      expect(reply.externalRefs!.drugClass, 'Biguanide');
    });

    test('other matched topics attach canned sources without externalRefs', () async {
      final service = MockChatService(simulatedDelay: Duration.zero);

      final cases = <String, String>{
        'glucose': 'Why is my morning blood sugar high?',
        'meal': 'What is a good low-carb breakfast?',
        'exercise': 'Should I walk after dinner?',
        'water': 'How much water should I drink today?',
        'risk': 'How does the CDC prediabetes risk test work?',
      };

      for (final entry in cases.entries) {
        final reply = await service.sendMessage(entry.value);
        expect(
          reply.text,
          MockChatService.cannedTopics[entry.key]!.text,
          reason: 'Expected topic ${entry.key} for "${entry.value}"',
        );
        expect(reply.hasSources, isTrue, reason: 'Topic ${entry.key} should carry sources');
        expect(
          reply.externalRefs,
          isNull,
          reason: 'Topic ${entry.key} should not carry externalRefs',
        );
      }
    });

    test('unmatched prompts rotate through general fallbacks with no sources or externalRefs', () async {
      final service = MockChatService(simulatedDelay: Duration.zero);

      final r1 = await service.sendMessage('Tell me a fun fact about penguins');
      final r2 = await service.sendMessage('What is the weather on Mars?');
      final r3 = await service.sendMessage('Random unmatched question');
      final r4 = await service.sendMessage('Another unmatched question');

      expect(r1.text, MockChatService.fallbackReplies[0]);
      expect(r2.text, MockChatService.fallbackReplies[1]);
      expect(r3.text, MockChatService.fallbackReplies[2]);
      expect(r4.text, MockChatService.fallbackReplies[0]);

      for (final r in [r1, r2, r3, r4]) {
        expect(r.sources, isNull);
        expect(r.externalRefs, isNull);
      }
    });

    test('simulateError throws ApiException', () async {
      final service = MockChatService(
        simulatedDelay: Duration.zero,
        simulateError: true,
      );

      expect(
        () => service.sendMessage('metformin'),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
