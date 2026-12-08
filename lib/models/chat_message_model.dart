/// Role of a participant in an AI Chat thread.
enum ChatRole {
  user,
  assistant;

  static ChatRole fromJson(String value) {
    return value.toLowerCase() == 'user' ? ChatRole.user : ChatRole.assistant;
  }

  String toJson() => name;
}

/// Content kind of a [ChatMessage].
enum ChatMessageKind {
  text,
  voice;

  static ChatMessageKind fromJson(String? value) {
    if (value != null && value.toLowerCase() == 'voice') {
      return ChatMessageKind.voice;
    }
    return ChatMessageKind.text;
  }

  String toJson() => name;
}

/// A mock verified clinical source citation shown under an assistant reply
/// (`VERIFIED SOURCES` card in Figma `02 · AI Chat`).
class ChatSource {
  const ChatSource({
    required this.title,
    required this.subtitle,
    required this.matchPercent,
  });

  final String title;
  final String subtitle;
  final int matchPercent;

  ChatSource copyWith({
    String? title,
    String? subtitle,
    int? matchPercent,
  }) {
    return ChatSource(
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      matchPercent: matchPercent ?? this.matchPercent,
    );
  }

  factory ChatSource.fromJson(Map<String, dynamic> json) {
    return ChatSource(
      title: json['title'] as String,
      subtitle: json['subtitle'] as String,
      matchPercent: (json['match_percent'] as num).toInt(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'title': title,
        'subtitle': subtitle,
        'match_percent': matchPercent,
      };
}

/// Lightweight biomedical metadata block matching Figma's
/// `FROM ChEMBL & CLINICALTRIALS.GOV` card (populated for medication replies).
class ChatExternalRefs {
  const ChatExternalRefs({
    required this.drugName,
    required this.drugClass,
    required this.trialTitle,
    required this.trialStatus,
    required this.trialId,
  });

  final String drugName;
  final String drugClass;
  final String trialTitle;
  final String trialStatus;
  final String trialId;

  ChatExternalRefs copyWith({
    String? drugName,
    String? drugClass,
    String? trialTitle,
    String? trialStatus,
    String? trialId,
  }) {
    return ChatExternalRefs(
      drugName: drugName ?? this.drugName,
      drugClass: drugClass ?? this.drugClass,
      trialTitle: trialTitle ?? this.trialTitle,
      trialStatus: trialStatus ?? this.trialStatus,
      trialId: trialId ?? this.trialId,
    );
  }

  factory ChatExternalRefs.fromJson(Map<String, dynamic> json) {
    return ChatExternalRefs(
      drugName: json['drug_name'] as String,
      drugClass: json['drug_class'] as String,
      trialTitle: json['trial_title'] as String,
      trialStatus: json['trial_status'] as String,
      trialId: json['trial_id'] as String,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'drug_name': drugName,
        'drug_class': drugClass,
        'trial_title': trialTitle,
        'trial_status': trialStatus,
        'trial_id': trialId,
      };
}

/// A single message in the AI Chat conversation thread.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.timestamp,
    this.kind = ChatMessageKind.text,
    this.audioPath,
    this.isAssetAudio = false,
    this.durationSeconds,
    this.transcript,
    this.sources,
    this.externalRefs,
  });

  final String id;
  final ChatRole role;
  final String text;
  final DateTime timestamp;
  final ChatMessageKind kind;
  final String? audioPath;
  final bool isAssetAudio;
  final int? durationSeconds;
  final String? transcript;
  final List<ChatSource>? sources;
  final ChatExternalRefs? externalRefs;

  bool get isUser => role == ChatRole.user;
  bool get isAssistant => role == ChatRole.assistant;
  bool get isVoice => kind == ChatMessageKind.voice;
  bool get hasSources => sources != null && sources!.isNotEmpty;

  ChatMessage copyWith({
    String? id,
    ChatRole? role,
    String? text,
    DateTime? timestamp,
    ChatMessageKind? kind,
    String? audioPath,
    bool? isAssetAudio,
    int? durationSeconds,
    String? transcript,
    List<ChatSource>? sources,
    ChatExternalRefs? externalRefs,
  }) {
    return ChatMessage(
      id: id ?? this.id,
      role: role ?? this.role,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
      kind: kind ?? this.kind,
      audioPath: audioPath ?? this.audioPath,
      isAssetAudio: isAssetAudio ?? this.isAssetAudio,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      transcript: transcript ?? this.transcript,
      sources: sources ?? this.sources,
      externalRefs: externalRefs ?? this.externalRefs,
    );
  }

  factory ChatMessage.fromJson(Map<String, dynamic> json) {
    final rawSources = json['sources'] as List<dynamic>?;
    final rawExternal = json['external_refs'] as Map<String, dynamic>?;
    return ChatMessage(
      id: json['id'] as String,
      role: ChatRole.fromJson(json['role'] as String),
      text: (json['text'] as String?) ?? '',
      timestamp: DateTime.parse(json['timestamp'] as String),
      kind: ChatMessageKind.fromJson(json['kind'] as String?),
      audioPath: json['audio_path'] as String?,
      isAssetAudio: (json['is_asset_audio'] as bool?) ?? false,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt(),
      transcript: json['transcript'] as String?,
      sources: rawSources
          ?.map((e) => ChatSource.fromJson(e as Map<String, dynamic>))
          .toList(),
      externalRefs:
          rawExternal != null ? ChatExternalRefs.fromJson(rawExternal) : null,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'role': role.toJson(),
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        if (kind != ChatMessageKind.text) 'kind': kind.toJson(),
        if (audioPath != null) 'audio_path': audioPath,
        if (isAssetAudio) 'is_asset_audio': isAssetAudio,
        if (durationSeconds != null) 'duration_seconds': durationSeconds,
        if (transcript != null) 'transcript': transcript,
        if (sources != null)
          'sources': sources!.map((s) => s.toJson()).toList(),
        if (externalRefs != null) 'external_refs': externalRefs!.toJson(),
      };
}
