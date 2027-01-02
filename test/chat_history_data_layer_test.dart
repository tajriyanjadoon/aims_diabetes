import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/chat_conversation_model.dart';
import 'package:aims_diabetes/models/chat_message_model.dart';
import 'package:aims_diabetes/services/mock_chat_history_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ChatConversation model', () {
    test('ChatConversationCategory parses keys and defaults unknown values to general',
        () {
      expect(
        ChatConversationCategory.fromJson('meal_scan'),
        ChatConversationCategory.mealScan,
      );
      expect(
        ChatConversationCategory.fromJson('glucose'),
        ChatConversationCategory.glucose,
      );
      expect(
        ChatConversationCategory.fromJson('exercise'),
        ChatConversationCategory.exercise,
      );
      expect(
        ChatConversationCategory.fromJson('medication'),
        ChatConversationCategory.medication,
      );
      expect(
        ChatConversationCategory.fromJson('unknown'),
        ChatConversationCategory.general,
      );
      expect(
        ChatConversationCategory.fromJson(null),
        ChatConversationCategory.general,
      );
    });

    test('round-trips JSON cleanly and supports copyWith', () {
      final now = DateTime(2027, 6, 15, 14, 30);
      final conv = ChatConversation(
        id: 'c_1',
        title: 'Metformin & fasting',
        preview: 'Generally yes…',
        category: ChatConversationCategory.medication,
        updatedAt: now,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'm1',
            role: ChatRole.user,
            text: 'Can I fast with metformin?',
            timestamp: now.subtract(const Duration(minutes: 1)),
          ),
          ChatMessage(
            id: 'm2',
            role: ChatRole.assistant,
            text: 'Generally yes — check with your doctor.',
            timestamp: now,
          ),
        ],
      );

      final roundTrip = ChatConversation.fromJson(conv.toJson());
      expect(roundTrip.id, 'c_1');
      expect(roundTrip.title, 'Metformin & fasting');
      expect(roundTrip.preview, 'Generally yes…');
      expect(roundTrip.category, ChatConversationCategory.medication);
      expect(roundTrip.updatedAt.toUtc(), now.toUtc());
      expect(roundTrip.messages, hasLength(2));
      expect(roundTrip.messages.first.isUser, isTrue);
      expect(roundTrip.messages.last.isAssistant, isTrue);

      final copied = roundTrip.copyWith(
        title: 'Updated title',
        category: ChatConversationCategory.glucose,
      );
      expect(copied.title, 'Updated title');
      expect(copied.category, ChatConversationCategory.glucose);
      expect(copied.id, 'c_1');
      expect(copied.messages, hasLength(2));
    });
  });

  group('MockChatHistoryService', () {
    test(
      'returns the 6 Figma seed conversations newest-first with now-relative timestamps',
      () async {
        final clockA = DateTime(2027, 5, 14, 15, 0);
        final clockB = DateTime(2028, 3, 22, 16, 30);

        final serviceA = MockChatHistoryService(
          simulatedDelay: Duration.zero,
          clock: () => clockA,
        );
        final serviceB = MockChatHistoryService(
          simulatedDelay: Duration.zero,
          clock: () => clockB,
        );

        final listA = await serviceA.getConversations();
        final listB = await serviceB.getConversations();

        expect(listA, hasLength(6));
        expect(listA.map((c) => c.title).toList(), <String>[
          'Metformin & fasting',
          'Meal scan — chicken salad',
          'Morning highs explained',
          'Low-carb breakfast ideas',
          'Walking after meals',
          'Medication timing',
        ]);

        // Verify newest-first ordering and no future timestamps.
        for (var i = 0; i < listA.length; i++) {
          expect(listA[i].updatedAt.isAfter(clockA), isFalse);
          expect(listA[i].messages.length, greaterThanOrEqualTo(2));
          for (final msg in listA[i].messages) {
            expect(msg.timestamp.isAfter(clockA), isFalse);
          }
          if (i > 0) {
            expect(
              listA[i - 1].updatedAt.isBefore(listA[i].updatedAt),
              isFalse,
            );
          }
        }

        // Different injected clocks produce different timestamps (never fixed).
        expect(listB.first.updatedAt, isNot(listA.first.updatedAt));
      },
    );

    test('Metformin & fasting seed carries verified sources and externalRefs',
        () async {
      final service = MockChatHistoryService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2027, 5, 14, 15, 0),
      );

      final list = await service.getConversations();
      final metformin =
          list.firstWhere((c) => c.title == 'Metformin & fasting');
      final assistant =
          metformin.messages.firstWhere((m) => m.isAssistant);

      expect(metformin.category, ChatConversationCategory.general);
      expect(assistant.hasSources, isTrue);
      expect(assistant.sources, hasLength(2));
      expect(assistant.externalRefs, isNotNull);
      expect(assistant.externalRefs!.drugName, 'Metformin');
      expect(assistant.externalRefs!.trialId, 'NCT04829104');
    });

    test('saveConversation upserts (adds new id, updates existing id in place)',
        () async {
      final now = DateTime(2027, 5, 14, 15, 0);
      final service = MockChatHistoryService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );

      final added = ChatConversation(
        id: 'conv_new_1',
        title: 'Hydration target',
        preview: 'Aim for steady water intake…',
        category: ChatConversationCategory.general,
        updatedAt: now,
        messages: <ChatMessage>[
          ChatMessage(
            id: 'nm1',
            role: ChatRole.user,
            text: 'How much water should I drink?',
            timestamp: now,
          ),
        ],
      );

      await service.saveConversation(added);
      var all = await service.getConversations();
      expect(all, hasLength(7));
      expect(all.first.id, 'conv_new_1');

      // Update existing conversation in place (count must remain 7).
      final updated = added.copyWith(
        title: 'Hydration target updated',
        preview: 'Updated preview',
        updatedAt: now.add(const Duration(minutes: 5)),
      );
      await service.saveConversation(updated);
      all = await service.getConversations();
      expect(all, hasLength(7));
      expect(all.first.id, 'conv_new_1');
      expect(all.first.title, 'Hydration target updated');
      expect(all.first.preview, 'Updated preview');
    });

    test('deleteConversation removes the matching conversation', () async {
      final service = MockChatHistoryService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2027, 5, 14, 15, 0),
      );

      await service.deleteConversation('conv_medication_timing');
      final remaining = await service.getConversations();

      expect(remaining, hasLength(5));
      expect(
        remaining.any((c) => c.id == 'conv_medication_timing'),
        isFalse,
      );
    });

    test('simulateError throws ApiException on all operations', () async {
      final service = MockChatHistoryService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'History offline error',
      );

      await expectLater(
        service.getConversations(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'History offline error'),
        ),
      );
      await expectLater(
        service.saveConversation(
          ChatConversation(
            id: 'x',
            title: 'Test',
            preview: 'Test',
            category: ChatConversationCategory.general,
            updatedAt: DateTime.now(),
            messages: const <ChatMessage>[],
          ),
        ),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.deleteConversation('x'),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
