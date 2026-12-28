import 'user_profile.dart';

class InsightArticle {
  final String id;
  final String categoryId;
  final String categoryEn;
  final String titleId;
  final String titleEn;
  final String summaryId;
  final String summaryEn;
  final String bodyId;
  final String bodyEn;
  final String sourceName;

  const InsightArticle({
    required this.id,
    required this.categoryId,
    required this.categoryEn,
    required this.titleId,
    required this.titleEn,
    required this.summaryId,
    required this.summaryEn,
    required this.bodyId,
    required this.bodyEn,
    required this.sourceName,
  });

  String category(AppLanguage lang) =>
      lang == AppLanguage.id ? categoryId : categoryEn;
  String title(AppLanguage lang) => lang == AppLanguage.id ? titleId : titleEn;
  String summary(AppLanguage lang) =>
      lang == AppLanguage.id ? summaryId : summaryEn;
  String body(AppLanguage lang) => lang == AppLanguage.id ? bodyId : bodyEn;

  Map<String, dynamic> toMap() => {
    'id': id,
    'category_id': categoryId,
    'category_en': categoryEn,
    'title_id': titleId,
    'title_en': titleEn,
    'summary_id': summaryId,
    'summary_en': summaryEn,
    'body_id': bodyId,
    'body_en': bodyEn,
    'source_name': sourceName,
  };

  factory InsightArticle.fromMap(Map<String, dynamic> map) {
    return InsightArticle(
      id: (map['id'] ?? '') as String,
      categoryId: (map['category_id'] ?? '') as String,
      categoryEn: (map['category_en'] ?? '') as String,
      titleId: (map['title_id'] ?? '') as String,
      titleEn: (map['title_en'] ?? '') as String,
      summaryId: (map['summary_id'] ?? '') as String,
      summaryEn: (map['summary_en'] ?? '') as String,
      bodyId: (map['body_id'] ?? '') as String,
      bodyEn: (map['body_en'] ?? '') as String,
      sourceName: (map['source_name'] ?? '') as String,
    );
  }
}
