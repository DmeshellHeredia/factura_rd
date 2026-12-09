import '../../core/api/api_failure.dart';
import '../../core/api/private_api.dart';

String _string(Map data, String key) {
  final value = data[key];
  if (value is! String || value.trim().isEmpty) {
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
  return value;
}

String? _optional(Map data, String key) {
  final value = data[key];
  if (value == null) return null;
  if (value is! String) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return value;
}

List _list(Map<String, dynamic> body, String key) {
  final value = body[key];
  if (body['ok'] != true || value is! List) {
    throw const ApiFailure(ApiFailureKind.invalidResponse);
  }
  return value;
}

Map _object(Object? value) {
  if (value is! Map) throw const ApiFailure(ApiFailureKind.invalidResponse);
  return value;
}

class NewsItem {
  const NewsItem(this.id, this.title, this.description, this.image, this.date);
  final int id;
  final String title;
  final String? description, image, date;
  factory NewsItem.fromJson(Object? raw) {
    final map = _object(raw);
    final id = map['id'];
    if (id is! int || id < 1) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return NewsItem(
      id,
      _string(map, 'titulo'),
      _optional(map, 'descripcion'),
      _optional(map, 'imagen'),
      _optional(map, 'fecha'),
    );
  }
}

class NewsDetail {
  const NewsDetail(this.item, this.content);
  final NewsItem item;
  final String content;
  factory NewsDetail.fromJson(Object? raw) {
    final map = _object(raw);
    return NewsDetail(NewsItem.fromJson(map), _string(map, 'contenido'));
  }
}

class CourseVideo {
  const CourseVideo(this.id, this.name, this.url, this.thumbnail);
  final String id, name, url;
  final String? thumbnail;
  factory CourseVideo.fromJson(Object? raw) {
    final map = _object(raw);
    return CourseVideo(
      _string(map, 'id'),
      _string(map, 'nombre'),
      _string(map, 'url'),
      _optional(map, 'miniatura'),
    );
  }
}

class ForumReply {
  const ForumReply(this.id, this.content, this.author);
  final String id, content;
  final String? author;
  factory ForumReply.fromJson(Object? raw) {
    final map = _object(raw);
    return ForumReply(
      _string(map, 'id'),
      _string(map, 'contenido'),
      _optional(map, 'autor'),
    );
  }
}

class ForumQuestion {
  const ForumQuestion(
    this.id,
    this.title,
    this.content,
    this.author,
    this.replyCount,
    this.replies,
  );
  final String id, title;
  final String? content, author;
  final int? replyCount;
  final List<ForumReply> replies;
  factory ForumQuestion.fromJson(Object? raw) {
    final map = _object(raw);
    final count = map['total_respuestas'];
    final response = map['respuestas'];
    if (count != null && (count is! int || count < 0) ||
        response != null && response is! List) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return ForumQuestion(
      _string(map, 'id'),
      _string(map, 'titulo'),
      _optional(map, 'contenido'),
      _optional(map, 'autor'),
      count as int?,
      response is List ? response.map(ForumReply.fromJson).toList() : const [],
    );
  }
}

class ContentPageResult<T> {
  const ContentPageResult(this.items, this.total, this.page);
  final List<T> items;
  final int total, page;
}

class ContentRepository {
  const ContentRepository(this.reader, this.writer);
  final CourseContentApi reader;
  final PrivateApi writer;

  Future<ContentPageResult<NewsItem>> news(int page) async {
    if (page < 1) throw const ApiFailure(ApiFailureKind.invalidRequest);
    final body = await reader.readCourseContent(
      path: '/apix/noticias',
      query: {'pagina': page, 'por_pagina': 10},
    );
    final total = body['total'], returned = body['pagina'];
    if (total is! int || total < 0 || returned != page) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final items = _list(body, 'noticias').map(NewsItem.fromJson).toList();
    return ContentPageResult(items, total, page);
  }

  Future<NewsDetail> newsDetail(int id) async {
    if (id < 1) throw const ApiFailure(ApiFailureKind.invalidRequest);
    final body = await reader.readCourseContent(path: '/apix/noticias/$id');
    if (body['ok'] != true) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final detail = NewsDetail.fromJson(body['noticia']);
    if (detail.item.id != id) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return detail;
  }

  Future<List<CourseVideo>> videos() async {
    final body = await reader.readCourseContent(path: '/apix/videos');
    return _list(body, 'videos').map(CourseVideo.fromJson).toList();
  }

  Future<ContentPageResult<ForumQuestion>> questions(
    int page,
    String search,
  ) async {
    if (page < 1) throw const ApiFailure(ApiFailureKind.invalidRequest);
    final body = await reader.readCourseContent(
      path: '/apix/foro/preguntas',
      query: {
        'pagina': page,
        if (search.trim().isNotEmpty) 'buscar': search.trim(),
      },
    );
    final total = body['total'];
    if (total is! int || total < 0) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    return ContentPageResult(
      _list(body, 'preguntas').map(ForumQuestion.fromJson).toList(),
      total,
      page,
    );
  }

  Future<ForumQuestion> question(String id) async {
    if (id.isEmpty) throw const ApiFailure(ApiFailureKind.invalidRequest);
    final body = await reader.readCourseContent(
      path: '/apix/foro/preguntas/${Uri.encodeComponent(id)}',
    );
    if (body['ok'] != true) {
      throw const ApiFailure(ApiFailureKind.invalidResponse);
    }
    final value = ForumQuestion.fromJson(body['pregunta']);
    if (value.id != id) throw const ApiFailure(ApiFailureKind.invalidResponse);
    return value;
  }

  Future<void> ask(String title, String content) async {
    if (title.trim().isEmpty || content.trim().isEmpty) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    await writer.requestPrivate(
      method: 'POST',
      path: '/apix/foro/preguntas',
      data: {'titulo': title.trim(), 'contenido': content.trim()},
    );
  }

  Future<void> answer(String id, String content) async {
    if (id.isEmpty || content.trim().isEmpty) {
      throw const ApiFailure(ApiFailureKind.invalidRequest);
    }
    await writer.requestPrivate(
      method: 'POST',
      path: '/apix/foro/preguntas/${Uri.encodeComponent(id)}/respuestas',
      data: {'contenido': content.trim()},
    );
  }
}
