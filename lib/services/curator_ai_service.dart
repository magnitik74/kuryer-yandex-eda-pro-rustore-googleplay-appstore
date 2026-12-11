import 'curator_dialogue_engine.dart';
import 'locale_service.dart';

export 'curator_dialogue_engine.dart';

class CuratorMessage {
  final String text;
  final bool isUser;
  final bool isActionCard;
  final String? actionType;
  final String? actionLabel;
  final DateTime timestamp;

  CuratorMessage({
    required this.text,
    required this.isUser,
    this.isActionCard = false,
    this.actionType,
    this.actionLabel,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'text': text,
        'isUser': isUser,
        'isActionCard': isActionCard,
        'actionType': actionType,
        'actionLabel': actionLabel,
        'ts': timestamp.millisecondsSinceEpoch,
      };

  factory CuratorMessage.fromJson(Map<String, dynamic> json) => CuratorMessage(
        text: json['text']?.toString() ?? '',
        isUser: json['isUser'] == true,
        isActionCard: json['isActionCard'] == true,
        actionType: json['actionType']?.toString(),
        actionLabel: json['actionLabel']?.toString(),
        timestamp: DateTime.fromMillisecondsSinceEpoch(
          (json['ts'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

/// Facade passing history + stepContext into CuratorDialogueEngine.
class CuratorAiService {
  static final CuratorAiService _instance = CuratorAiService._internal();
  factory CuratorAiService() => _instance;
  CuratorAiService._internal();

  final CuratorDialogueEngine _engine = CuratorDialogueEngine();

  Future<CuratorResponse> ask(
    String userQuestion, {
    List<Map<String, String>> history = const [],
    String? stepContext,
    required String lang,
    required String country,
  }) async {
    final ctx = CuratorContext.fromLocale(LocaleService());
    return _engine.processQuery(
      userQuestion,
      ctx,
      history: history,
      stepContext: stepContext,
    );
  }
}
