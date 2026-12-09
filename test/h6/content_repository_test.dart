import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:factura_rd/core/api/api_failure.dart';
import 'package:factura_rd/core/api/private_api.dart';
import 'package:factura_rd/features/content/content_page.dart';
import 'package:factura_rd/features/content/content_repository.dart';

class FakeContent extends ChangeNotifier
    implements CourseContentApi, PrivateApi {
  Map<String, dynamic> response = {};
  ApiFailure? failure;
  String? path;
  Map<String, dynamic>? query, data;
  int posts = 0;
  @override
  bool get canAccessPrivateArea => true;
  @override
  int get sessionEpoch => 1;
  @override
  Future<Map<String, dynamic>> readCourseContent({
    required String path,
    Map<String, dynamic>? query,
  }) async {
    if (failure != null) throw failure!;
    this.path = path;
    this.query = query;
    return response;
  }

  @override
  Future<Map<String, dynamic>> requestPrivate({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Map<String, dynamic>? data,
  }) async {
    posts++;
    this.path = path;
    this.data = data;
    return {'ok': true};
  }
}

void main() {
  late FakeContent fake;
  late ContentRepository repo;
  setUp(() {
    fake = FakeContent();
    repo = ContentRepository(fake, fake);
  });

  test('Noticias: éxito, página, imagen null y vacío', () async {
    fake.response = {
      'ok': true,
      'total': 1,
      'pagina': 2,
      'noticias': [
        {
          'id': 3,
          'titulo': 'Aviso público',
          'descripcion': 'Texto',
          'imagen': null,
          'fecha': '2026-12-08',
        },
      ],
    };
    final result = await repo.news(2);
    expect(result.items.single.image, isNull);
    expect(fake.query, {'pagina': 2, 'por_pagina': 10});
    fake.response = {'ok': true, 'total': 0, 'pagina': 1, 'noticias': []};
    expect((await repo.news(1)).items, isEmpty);
  });

  test('Detalle noticia y video usan contrato de lectura', () async {
    fake.response = {
      'ok': true,
      'noticia': {'id': 2, 'titulo': 'Aviso', 'contenido': 'Detalle'},
    };
    expect((await repo.newsDetail(2)).content, 'Detalle');
    fake.response = {
      'ok': true,
      'videos': [
        {
          'id': 'a',
          'nombre': 'Guía',
          'url': 'https://www.youtube.com/watch?v=abc',
          'miniatura': null,
        },
      ],
    };
    expect((await repo.videos()).single.thumbnail, isNull);
    expect(safeVideoUrl((await repo.videos()).single.url), isTrue);
    expect(safeVideoUrl('http://youtube.com/watch?v=a'), isFalse);
    expect(safeVideoUrl('https://youtube.com.ejemplo.org/watch'), isFalse);
  });

  test('Foro: búsqueda, paginación, detalle y respuestas', () async {
    fake.response = {
      'ok': true,
      'total': 1,
      'preguntas': [
        {'id': 'q1', 'titulo': 'Consulta', 'total_respuestas': 1},
      ],
    };
    final page = await repo.questions(2, ' factura ');
    expect(page.items.single.replyCount, 1);
    expect(fake.query, {'pagina': 2, 'buscar': 'factura'});
    fake.response = {
      'ok': true,
      'pregunta': {
        'id': 'q1',
        'titulo': 'Consulta',
        'contenido': 'Texto',
        'respuestas': [
          {'id': 'r1', 'contenido': 'Respuesta'},
        ],
      },
    };
    expect((await repo.question('q1')).replies.single.content, 'Respuesta');
  });

  test('POST no depende de campos de respuesta y valida entradas', () async {
    await repo.ask(' Título ', ' Cuerpo ');
    expect(fake.data, {'titulo': 'Título', 'contenido': 'Cuerpo'});
    await repo.answer('q1', ' Respuesta ');
    expect(fake.posts, 2);
    expect(fake.data, {'contenido': 'Respuesta'});
    await expectLater(repo.ask(' ', 'Texto'), throwsA(isA<ApiFailure>()));
    expect(fake.posts, 2);
  });

  test('Errores 404 y contrato inválido', () async {
    fake.failure = const ApiFailure(ApiFailureKind.notFound, statusCode: 404);
    await expectLater(repo.newsDetail(2), throwsA(isA<ApiFailure>()));
    fake.failure = null;
    fake.response = {'ok': true, 'noticia': null};
    await expectLater(repo.newsDetail(2), throwsA(isA<ApiFailure>()));
    expect(
      contentError(const ApiFailure(ApiFailureKind.notFound)),
      contains('no está disponible'),
    );
    expect(
      contentError(const ApiFailure(ApiFailureKind.rateLimited)),
      contains('Demasiadas'),
    );
  });
}
