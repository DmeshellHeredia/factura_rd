import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_failure.dart';
import '../auth/session_controller.dart';
import 'content_repository.dart';

String contentError(Object error) {
  if (error is! ApiFailure) return 'No se pudo completar la operación.';
  return switch (error.kind) {
    ApiFailureKind.notFound => 'El contenido ya no está disponible.',
    ApiFailureKind.rateLimited =>
      'Demasiadas solicitudes. Inténtalo más tarde.',
    ApiFailureKind.validation =>
      error.message ?? 'Revisa los datos ingresados.',
    ApiFailureKind.unauthorized ||
    ApiFailureKind.cancelled => 'La sesión ya no está disponible.',
    ApiFailureKind.uncertain => 'La publicación pudo haberse creado. Comprueba el foro antes de volver a enviar.',
    _ => 'No se pudo completar la operación. Inténtalo más tarde.',
  };
}

bool safeVideoUrl(String value) {
  final uri = Uri.tryParse(value);
  return !value.contains(RegExp(r'[\x00-\x20\\]')) &&
      uri != null &&
      uri.scheme == 'https' &&
      uri.userInfo.isEmpty &&
      !uri.hasPort &&
      const {
        'youtube.com',
        'www.youtube.com',
        'youtu.be',
        'www.youtube-nocookie.com',
      }.contains(uri.host);
}

class ContentPage extends StatefulWidget {
  const ContentPage({super.key, required this.repository});
  final ContentRepository repository;
  @override
  State<ContentPage> createState() => _ContentPageState();
}

class _ContentPageState extends State<ContentPage> {
  int section = 0, page = 1, generation = 0, forumPageSize = 0;
  String search = '';
  bool loading = false;
  Object? error;
  int total = 0;
  List<NewsItem> news = [];
  List<CourseVideo> videos = [];
  List<ForumQuestion> questions = [];
  final searchInput = TextEditingController();
  late final SessionController? session = context.read<SessionController>();
  late final int epoch = session?.sessionEpoch ?? 0;

  @override
  void initState() {
    super.initState();
    session?.addListener(_onSessionChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) => load());
  }

  void _onSessionChanged() {
    if (!valid && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      });
    }
  }

  @override
  void dispose() {
    generation++;
    session?.removeListener(_onSessionChanged);
    searchInput.dispose();
    super.dispose();
  }

  bool get valid =>
      mounted &&
      session?.canAccessPrivateArea == true &&
      session?.sessionEpoch == epoch;

  Future<void> load() async {
    if (!valid || loading) return;
    final request = ++generation;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (section == 0) {
        final result = await widget.repository.news(page);
        if (valid && request == generation) {
          setState(() {
            news = result.items;
            total = result.total;
          });
        }
      } else if (section == 1) {
        final result = await widget.repository.videos();
        if (valid && request == generation) setState(() => videos = result);
      } else {
        final result = await widget.repository.questions(page, search);
        if (valid && request == generation) {
          setState(() {
            questions = result.items;
            total = result.total;
            if (page == 1) forumPageSize = result.items.length;
          });
        }
      }
    } catch (e) {
      if (valid && request == generation) setState(() => error = e);
    } finally {
      if (valid && request == generation) setState(() => loading = false);
    }
  }

  void select(int value) {
    generation++;
    setState(() {
      section = value;
      page = 1;
      loading = false;
      error = null;
    });
    load();
  }

  void changePage(int value) {
    if (loading || value < 1) return;
    generation++;
    setState(() {
      page = value;
      loading = false;
      error = null;
    });
    load();
  }

  @override
  Widget build(BuildContext context) {
    if (!valid) {
      return const Scaffold(
        body: Center(child: Text('La sesión ya no está disponible.')),
      );
    }
    final items = section == 0 ? news.length : questions.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Contenido')),
      body: SafeArea(
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(12),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 0, label: Text('Noticias')),
                  ButtonSegment(value: 1, label: Text('Videos')),
                  ButtonSegment(value: 2, label: Text('Foro')),
                ],
                selected: {section},
                onSelectionChanged: (s) => select(s.first),
              ),
            ),
            if (section == 2)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: searchInput,
                        decoration: const InputDecoration(
                          labelText: 'Buscar preguntas',
                        ),
                        onSubmitted: (_) => applySearch(),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Buscar',
                      onPressed: applySearch,
                      icon: const Icon(Icons.search),
                    ),
                    IconButton(
                      tooltip: 'Nueva pregunta',
                      onPressed: () => compose(null),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: loading
                  ? const Center(child: CircularProgressIndicator())
                  : error != null
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(contentError(error!)),
                          TextButton(
                            onPressed: load,
                            child: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: load,
                      child: ListView(
                        padding: const EdgeInsets.only(bottom: 32),
                        children: [
                          if (section == 0 && news.isEmpty ||
                              section == 1 && videos.isEmpty ||
                              section == 2 && questions.isEmpty)
                            const ListTile(
                              title: Text('No hay contenido disponible.'),
                            ),
                          if (section == 0)
                            for (final item in news)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                minVerticalPadding: 8,
                                leading: _Thumbnail(item.image),
                                title: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  item.description ?? '',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () => openNews(item.id),
                              ),
                          if (section == 1)
                            for (final item in videos)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                minVerticalPadding: 8,
                                leading: _Thumbnail(item.thumbnail),
                                title: Text(
                                  item.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: const Icon(Icons.play_circle_outline),
                                onTap: () => play(item),
                              ),
                          if (section == 2)
                            for (final item in questions)
                              ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                minVerticalPadding: 8,
                                title: Text(
                                  item.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${item.replyCount ?? 0} respuestas',
                                ),
                                onTap: () => openQuestion(item.id),
                              ),
                        ],
                      ),
                    ),
            ),
            if (section != 1 && !loading && error == null)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Página anterior',
                    onPressed: page > 1 ? () => changePage(page - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Página $page'),
                  IconButton(
                    tooltip: 'Página siguiente',
                    onPressed:
                        items > 0 &&
                            (section == 0
                                ? page * 10 < total
                                : forumPageSize > 0 &&
                                      (page - 1) * forumPageSize + items <
                                          total)
                        ? () => changePage(page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  void applySearch() {
    generation++;
    setState(() {
      search = searchInput.text.trim();
      page = 1;
      loading = false;
    });
    load();
  }

  Future<void> openNews(int id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DetailPage<NewsDetail>(
          title: 'Noticia',
          load: () => widget.repository.newsDetail(id),
          buildContent: (d) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Thumbnail(d.item.image, large: true),
              const SizedBox(height: 12),
              Text(
                d.item.title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(d.content),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> openQuestion(String id) async {
    final detailKey = GlobalKey<_DetailPageState<ForumQuestion>>();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DetailPage<ForumQuestion>(
          key: detailKey,
          title: 'Pregunta',
          load: () => widget.repository.question(id),
          buildContent: (q) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(q.title, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 12),
              Text(q.content ?? ''),
              const Divider(),
              Text('Respuestas', style: Theme.of(context).textTheme.titleLarge),
              for (final reply in q.replies)
                ListTile(
                  title: Text(reply.content),
                  subtitle: Text(reply.author ?? 'Participante'),
                ),
              TextButton.icon(
                onPressed: () async {
                  final posted = await compose(id);
                  final detail = detailKey.currentState;
                  if (posted && detail != null && detail.mounted) {
                    ScaffoldMessenger.of(detail.context).showSnackBar(
                      const SnackBar(content: Text('Respuesta publicada')),
                    );
                    detail.reload();
                  }
                },
                icon: const Icon(Icons.reply),
                label: const Text('Responder'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> compose(String? questionId) async {
    final posted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => _Composer(
          repository: widget.repository,
          questionId: questionId,
          session: session!,
          epoch: epoch,
        ),
      ),
    );
    if (posted == true && valid) {
      if (questionId == null) load();
      return true;
    }
    return false;
  }

  Future<void> play(CourseVideo item) async {
    if (!safeVideoUrl(item.url)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('La URL del video no es válida.')),
      );
      return;
    }
    try {
      if (!await launchUrl(
            Uri.parse(item.url),
            mode: LaunchMode.externalApplication,
          ) &&
          mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el video.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el video.')),
        );
      }
    }
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.url, {this.large = false});
  final String? url;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final size = large ? 180.0 : 56.0;
    final uri = Uri.tryParse(url ?? '');
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.host.isEmpty) {
      return Container(
        width: large ? double.infinity : size,
        height: size,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.image_not_supported_outlined),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url!,
        width: large ? double.infinity : size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          child: const Icon(Icons.image_not_supported_outlined),
        ),
      ),
    );
  }
}

class _DetailPage<T> extends StatefulWidget {
  const _DetailPage({
    super.key,
    required this.title,
    required this.load,
    required this.buildContent,
  });
  final String title;
  final Future<T> Function() load;
  final Widget Function(T) buildContent;
  @override
  State<_DetailPage<T>> createState() => _DetailPageState<T>();
}

class _DetailPageState<T> extends State<_DetailPage<T>> {
  late Future<T> future = widget.load();
  void reload() => setState(() {
    future = widget.load();
  });
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title)),
    body: FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(contentError(snapshot.error!)),
                TextButton(
                  onPressed: () => setState(() {
                    future = widget.load();
                  }),
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          );
        }
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          child: widget.buildContent(snapshot.data as T),
        );
      },
    ),
  );
}

class _Composer extends StatefulWidget {
  const _Composer({
    required this.repository,
    required this.questionId,
    required this.session,
    required this.epoch,
  });
  final ContentRepository repository;
  final String? questionId;
  final SessionController session;
  final int epoch;
  @override
  State<_Composer> createState() => _ComposerState();
}

class _ComposerState extends State<_Composer> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(), body = TextEditingController();
  bool busy = false, uncertain = false;
  String? message;
  @override
  void dispose() {
    title.dispose();
    body.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || uncertain || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (widget.questionId == null) {
        await widget.repository.ask(title.text, body.text);
      } else {
        await widget.repository.answer(widget.questionId!, body.text);
      }
      if (mounted &&
          widget.session.sessionEpoch == widget.epoch &&
          widget.session.canAccessPrivateArea) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted && widget.session.sessionEpoch == widget.epoch) {
        setState(() {
          uncertain = e is ApiFailure && e.kind == ApiFailureKind.uncertain;
          message = contentError(e);
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.questionId == null ? 'Nueva pregunta' : 'Responder'),
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: form,
        child: Column(
          children: [
            if (widget.questionId == null)
              TextFormField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Título'),
                validator: (v) =>
                    v == null || v.trim().isEmpty ? 'Escribe un título.' : null,
              ),
            TextFormField(
              controller: body,
              minLines: 4,
              maxLines: 8,
              decoration: const InputDecoration(labelText: 'Contenido'),
              validator: (v) => v == null || v.trim().isEmpty
                  ? 'Escribe el contenido.'
                  : null,
            ),
            if (message != null)
              Padding(padding: const EdgeInsets.all(12), child: Text(message!)),
            if (busy) const CircularProgressIndicator(),
            FilledButton(
              onPressed: busy || uncertain ? null : submit,
              child: const Text('Publicar'),
            ),
          ],
        ),
      ),
    ),
  );
}
